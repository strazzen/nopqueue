using FluentValidation;
using FSH.Framework.Core.Exceptions;
using FSH.Framework.Shared.Identity.Authorization;
using FSH.Modules.Queues.Contracts.Authorization;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Contracts.v1;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Devices;

// ─── Device side (token) ───────────────────────────────────────────────

/// <summary>A TV or kiosk starts here: it shows the pairing code and keeps the token for good.</summary>
public sealed class RegisterDeviceCommandHandler(QueuesDbContext db, TimeProvider clock) : ICommandHandler<RegisterDeviceCommand, DeviceRegistrationDto>
{
    private const int MaxAttempts = 5;

    public async ValueTask<DeviceRegistrationDto> Handle(RegisterDeviceCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        int attempt = 0;
        while (true)
        {
            attempt++;
            (Device device, string token) = Device.Register(command.Kind, clock.GetUtcNow().UtcDateTime);
            db.Devices.Add(device);
            try
            {
                await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
                return new DeviceRegistrationDto(device.Id, device.PairingCode!, token);
            }
            catch (DbUpdateException ex) when (QueueEngine.IsUniqueViolation(ex) && attempt < MaxAttempts)
            {
                db.Entry(device).State = EntityState.Detached; // pairing code already in use
            }
        }
    }
}

public sealed class GetDeviceStatusQueryHandler(DeviceAuth auth, QueuesDbContext db) : IQueryHandler<GetDeviceStatusQuery, DeviceStatusDto>
{
    public async ValueTask<DeviceStatusDto> Handle(GetDeviceStatusQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Device device = await auth.RequireDeviceAsync(query.Token, cancellationToken).ConfigureAwait(false);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false); // last seen
        return device.IsPaired
            ? new DeviceStatusDto(true, null, device.Kind, device.SiteId, device.Name)
            : new DeviceStatusDto(false, device.PairingCode, device.Kind, null, null);
    }
}

public sealed class GetBoardStateQueryHandler(DeviceAuth auth, QueueEngine engine) : IQueryHandler<GetBoardStateQuery, BoardStateDto>
{
    public async ValueTask<BoardStateDto> Handle(GetBoardStateQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Device device = await auth.RequirePairedAsync(query.Token, DeviceKind.Board, cancellationToken).ConfigureAwait(false);
        return await engine.BoardStateAsync(device, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class GetKioskServicesQueryHandler(DeviceAuth auth, QueuesDbContext db, QueueEngine engine) : IQueryHandler<GetKioskServicesQuery, IReadOnlyList<VisitorServiceDto>>
{
    public async ValueTask<IReadOnlyList<VisitorServiceDto>> Handle(GetKioskServicesQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Device device = await auth.RequirePairedAsync(query.Token, DeviceKind.Kiosk, cancellationToken).ConfigureAwait(false);
        Site site = await db.Sites.AsNoTracking().FirstAsync(s => s.Id == device.SiteId, cancellationToken).ConfigureAwait(false);
        return await engine.VisitorServicesAsync(site, device.ServiceIds, cancellationToken).ConfigureAwait(false);
    }
}

/// <summary>Kiosk tickets: only while the service issues, never urgent (urgency is decided at the desk).</summary>
public sealed class IssueKioskTicketCommandHandler(DeviceAuth auth, QueueEngine engine) : ICommandHandler<IssueKioskTicketCommand, PublicTicketDto>
{
    public async ValueTask<PublicTicketDto> Handle(IssueKioskTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Device device = await auth.RequirePairedAsync(command.Token, DeviceKind.Kiosk, cancellationToken).ConfigureAwait(false);
        QueueService service = await engine.RequireServiceAsync(device.TenantId!, command.ServiceId, cancellationToken).ConfigureAwait(false);
        if (service.SiteId != device.SiteId || (device.ServiceIds.Count > 0 && !device.ServiceIds.Contains(service.Id)))
        {
            throw new NotFoundException("Service not found.");
        }
        Site site = await engine.RequireSiteAsync(device.TenantId!, service.SiteId, cancellationToken).ConfigureAwait(false);
        engine.EnsureOpenNow(site, service);
        Ticket ticket = await engine.IssueAsync(site, service, command.Priority, TicketSource.Kiosk, null, cancellationToken).ConfigureAwait(false);
        return await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

// ─── Staff side ────────────────────────────────────────────────────────

public sealed class PairDeviceCommandHandler(QueuesDbContext db, QueueEngine engine, QueuesNotifier notifier, QueuesAccess access)
    : ICommandHandler<PairDeviceCommand, Guid>
{
    public async ValueTask<Guid> Handle(PairDeviceCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        Site site = await engine.RequireSiteAsync(company, command.SiteId, cancellationToken).ConfigureAwait(false);
        string code = Device.NormalizeCode(command.PairingCode);
        Device? device = await db.Devices.FirstOrDefaultAsync(d => d.PairingCode == code, cancellationToken).ConfigureAwait(false);
        if (device is null || !device.CanBePaired(engine.UtcNow))
        {
            throw new QueueRuleException("Code not found or expired: check the code on the screen.");
        }
        await DeviceRules.EnsureSettingsAsync(db, site.Id, command.Settings, cancellationToken).ConfigureAwait(false);
        device.Pair(company, site.Id, command.Name.Trim(), command.Settings, engine.UtcNow);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        await notifier.DeviceChangedAsync(device.Id, cancellationToken).ConfigureAwait(false);
        return device.Id;
    }
}

public sealed class ListDevicesQueryHandler(QueuesDbContext db, QueuesAccess access) : IQueryHandler<ListDevicesQuery, IReadOnlyList<DeviceDto>>
{
    public async ValueTask<IReadOnlyList<DeviceDto>> Handle(ListDevicesQuery query, CancellationToken cancellationToken)
    {
        string company = access.RequireCompanyId();
        List<Device> devices = await db.Devices.AsNoTracking()
            .Where(d => d.TenantId == company && d.PairedAtUtc != null && d.RevokedAtUtc == null)
            .OrderBy(d => d.Name)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        Dictionary<Guid, string> sites = await db.Sites.AsNoTracking().Where(s => s.TenantId == company)
            .ToDictionaryAsync(s => s.Id, s => s.Name, cancellationToken).ConfigureAwait(false);
        return devices.Select(d => d.ToDto(sites.GetValueOrDefault(d.SiteId ?? Guid.Empty, string.Empty))).ToList();
    }
}

public sealed class UpdateDeviceCommandHandler(QueuesDbContext db, QueuesNotifier notifier, QueuesAccess access) : ICommandHandler<UpdateDeviceCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateDeviceCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Device device = await DeviceRules.RequireCompanyDeviceAsync(db, access.RequireCompanyId(), command.DeviceId, cancellationToken).ConfigureAwait(false);
        await DeviceRules.EnsureSettingsAsync(db, device.SiteId!.Value, command.Settings, cancellationToken).ConfigureAwait(false);
        device.Configure(command.Name.Trim(), command.Settings);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        await notifier.DeviceChangedAsync(device.Id, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class RevokeDeviceCommandHandler(QueuesDbContext db, QueuesNotifier notifier, QueuesAccess access, TimeProvider clock) : ICommandHandler<RevokeDeviceCommand, Unit>
{
    public async ValueTask<Unit> Handle(RevokeDeviceCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Device device = await DeviceRules.RequireCompanyDeviceAsync(db, access.RequireCompanyId(), command.DeviceId, cancellationToken).ConfigureAwait(false);
        device.Revoke(clock.GetUtcNow().UtcDateTime);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        // The device reloads, gets 401 and goes back to the pairing screen with a new code.
        await notifier.DeviceChangedAsync(device.Id, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

internal static class DeviceRules
{
    public static async Task<Device> RequireCompanyDeviceAsync(QueuesDbContext db, string company, Guid deviceId, CancellationToken ct)
    {
        Device? device = await db.Devices
            .FirstOrDefaultAsync(d => d.Id == deviceId && d.TenantId == company && d.RevokedAtUtc == null, ct).ConfigureAwait(false);
        return device ?? throw new NotFoundException("Device not found.");
    }

    public static async Task EnsureSettingsAsync(QueuesDbContext db, Guid siteId, DeviceSettingsDto settings, CancellationToken ct)
    {
        List<Guid> counters = settings.CounterIds.Distinct().ToList();
        List<Guid> services = settings.ServiceIds.Distinct().ToList();
        int c = await db.Counters.CountAsync(x => x.SiteId == siteId && counters.Contains(x.Id), ct).ConfigureAwait(false);
        int s = await db.Services.CountAsync(x => x.SiteId == siteId && services.Contains(x.Id), ct).ConfigureAwait(false);
        if (c != counters.Count || s != services.Count)
        {
            throw new QueueRuleException("A device shows only counters and services of its own site.");
        }
    }
}

// ─── Validators ────────────────────────────────────────────────────────

public sealed class RegisterDeviceCommandValidator : AbstractValidator<RegisterDeviceCommand>
{
    public RegisterDeviceCommandValidator() => RuleFor(x => x.Kind).IsInEnum();
}

public sealed class IssueKioskTicketCommandValidator : AbstractValidator<IssueKioskTicketCommand>
{
    public IssueKioskTicketCommandValidator()
    {
        RuleFor(x => x.Token).NotEmpty();
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Priority).IsInEnum().NotEqual(TicketPriority.Urgent).WithMessage("Urgent tickets are issued at the desk.");
    }
}

public sealed class PairDeviceCommandValidator : AbstractValidator<PairDeviceCommand>
{
    public PairDeviceCommandValidator()
    {
        RuleFor(x => x.PairingCode).NotEmpty().MaximumLength(Device.PairingCodeLength + 2);
        RuleFor(x => x.SiteId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(Device.MaxNameLength);
        RuleFor(x => x.Settings).MustBeDeviceSettings();
    }
}

public sealed class UpdateDeviceCommandValidator : AbstractValidator<UpdateDeviceCommand>
{
    public UpdateDeviceCommandValidator()
    {
        RuleFor(x => x.DeviceId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(Device.MaxNameLength);
        RuleFor(x => x.Settings).MustBeDeviceSettings();
    }
}

public sealed class RevokeDeviceCommandValidator : AbstractValidator<RevokeDeviceCommand>
{
    public RevokeDeviceCommandValidator() => RuleFor(x => x.DeviceId).NotEmpty();
}

// ─── Endpoints ─────────────────────────────────────────────────────────

public static class RegisterDeviceEndpoint
{
    internal static RouteHandlerBuilder MapRegisterDeviceEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/devices/register", async (RegisterDeviceCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("RegisterQueueDevice")
            .WithSummary("Device: a TV or kiosk asks for a pairing code and its secret token")
            .AllowAnonymous()
            .RequireRateLimiting("auth");
}

public static class GetDeviceStatusEndpoint
{
    internal static RouteHandlerBuilder MapGetDeviceStatusEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/devices/status", async ([FromHeader(Name = DeviceAuth.HeaderName)] string? token, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetDeviceStatusQuery(token ?? string.Empty), ct)))
            .WithName("GetQueueDeviceStatus")
            .WithSummary("Device: paired yet? (polled by the pairing screen)")
            .AllowAnonymous();
}

public static class GetBoardStateEndpoint
{
    internal static RouteHandlerBuilder MapGetBoardStateEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/devices/board", async ([FromHeader(Name = DeviceAuth.HeaderName)] string? token, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetBoardStateQuery(token ?? string.Empty), ct)))
            .WithName("GetQueueBoardState")
            .WithSummary("Board: current calls per counter, last calls, waiting per service, voice settings")
            .AllowAnonymous();
}

public static class GetKioskServicesEndpoint
{
    internal static RouteHandlerBuilder MapGetKioskServicesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/devices/kiosk/services", async ([FromHeader(Name = DeviceAuth.HeaderName)] string? token, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetKioskServicesQuery(token ?? string.Empty), ct)))
            .WithName("GetQueueKioskServices")
            .WithSummary("Kiosk: the services it issues and whether they are open now")
            .AllowAnonymous();
}

public static class IssueKioskTicketEndpoint
{
    internal static RouteHandlerBuilder MapIssueKioskTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/devices/kiosk/tickets", async ([FromHeader(Name = DeviceAuth.HeaderName)] string? token, KioskTicketBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new IssueKioskTicketCommand(token ?? string.Empty, body.ServiceId, body.Priority), ct));
                })
            .WithName("IssueQueueKioskTicket")
            .WithSummary("Kiosk: print a ticket (normal or priority)")
            .AllowAnonymous();
}

public sealed record KioskTicketBody(Guid ServiceId, TicketPriority Priority);

public static class PairDeviceEndpoint
{
    internal static RouteHandlerBuilder MapPairDeviceEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/devices/pair", async (PairDeviceCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("PairQueueDevice")
            .WithSummary("Company: pair the TV or kiosk showing this code to a site")
            .RequirePermission(QueuesPermissions.Devices.Manage);
}

public static class ListDevicesEndpoint
{
    internal static RouteHandlerBuilder MapListDevicesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/devices", async (IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListDevicesQuery(), ct)))
            .WithName("ListQueueDevices")
            .WithSummary("Company: paired boards and kiosks")
            .RequirePermission(QueuesPermissions.Devices.View);
}

public static class UpdateDeviceEndpoint
{
    internal static RouteHandlerBuilder MapUpdateDeviceEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/devices/{deviceId:guid}", async (Guid deviceId, UpdateDeviceCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    await mediator.Send(command with { DeviceId = deviceId }, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateQueueDevice")
            .WithSummary("Company: rename a device, choose counters/services and voice settings")
            .RequirePermission(QueuesPermissions.Devices.Manage);
}

public static class RevokeDeviceEndpoint
{
    internal static RouteHandlerBuilder MapRevokeDeviceEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/devices/{deviceId:guid}/revoke", async (Guid deviceId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new RevokeDeviceCommand(deviceId), ct);
                    return Results.NoContent();
                })
            .WithName("RevokeQueueDevice")
            .WithSummary("Company: unpair a device (it goes back to the pairing screen)")
            .RequirePermission(QueuesPermissions.Devices.Manage);
}
