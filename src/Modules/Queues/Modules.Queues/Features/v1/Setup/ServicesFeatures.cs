using FluentValidation;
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
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Setup;

public sealed class ListServicesQueryHandler(QueuesDbContext db, QueuesAccess access) : IQueryHandler<ListServicesQuery, IReadOnlyList<QueueServiceDto>>
{
    public async ValueTask<IReadOnlyList<QueueServiceDto>> Handle(ListServicesQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        string company = access.RequireCompanyId();
        List<QueueService> services = await db.Services.AsNoTracking()
            .Where(s => s.TenantId == company && s.SiteId == query.SiteId)
            .OrderBy(s => s.SortOrder).ThenBy(s => s.Code)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        return services.Select(s => s.ToDto()).ToList();
    }
}

public sealed class CreateServiceCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<CreateServiceCommand, Guid>
{
    public async ValueTask<Guid> Handle(CreateServiceCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Site site = await engine.RequireSiteAsync(access.RequireCompanyId(), command.SiteId, cancellationToken).ConfigureAwait(false);
        string code = command.Code.Trim().ToUpperInvariant();
        await ServiceCodes.EnsureFreeAsync(db, site.Id, code, null, cancellationToken).ConfigureAwait(false);
        var service = QueueService.Create(site.TenantId, site.Id, code, command.Name, command.Description,
            command.AverageMinutes, command.AllowRemote, command.SortOrder, command.AllowQr);
        db.Services.Add(service);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return service.Id;
    }
}

public sealed class UpdateServiceCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<UpdateServiceCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateServiceCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        QueueService service = await engine.RequireServiceAsync(access.RequireCompanyId(), command.ServiceId, cancellationToken).ConfigureAwait(false);
        string code = command.Code.Trim().ToUpperInvariant();
        await ServiceCodes.EnsureFreeAsync(db, service.SiteId, code, service.Id, cancellationToken).ConfigureAwait(false);
        service.Update(code, command.Name, command.Description, command.AverageMinutes, command.AllowRemote, command.SortOrder, command.IsActive, command.AllowQr);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class SetServiceHoursCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<SetServiceHoursCommand, Unit>
{
    public async ValueTask<Unit> Handle(SetServiceHoursCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        QueueService service = await engine.RequireServiceAsync(access.RequireCompanyId(), command.ServiceId, cancellationToken).ConfigureAwait(false);
        service.SetHours(command.Hours.Select(h => (h.Day, h.Start, h.End)));
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

internal static class ServiceCodes
{
    /// <summary>The letter is printed on the ticket: two services of a site never share it.</summary>
    public static async Task EnsureFreeAsync(QueuesDbContext db, Guid siteId, string code, Guid? exceptId, CancellationToken ct)
    {
        bool taken = await db.Services.AnyAsync(s => s.SiteId == siteId && s.Code == code && s.Id != exceptId, ct).ConfigureAwait(false);
        if (taken) throw new QueueRuleException($"Another service of the site already uses the letter {code}.");
    }
}

public sealed class CreateServiceCommandValidator : AbstractValidator<CreateServiceCommand>
{
    public CreateServiceCommandValidator()
    {
        RuleFor(x => x.SiteId).NotEmpty();
        RuleFor(x => x.Code).MustBeServiceCode();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(QueueService.MaxNameLength);
        RuleFor(x => x.Description).MaximumLength(QueueService.MaxDescriptionLength);
        RuleFor(x => x.AverageMinutes).InclusiveBetween(1, QueueService.MaxAverageMinutes);
        RuleFor(x => x.SortOrder).GreaterThanOrEqualTo(0);
    }
}

public sealed class UpdateServiceCommandValidator : AbstractValidator<UpdateServiceCommand>
{
    public UpdateServiceCommandValidator()
    {
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Code).MustBeServiceCode();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(QueueService.MaxNameLength);
        RuleFor(x => x.Description).MaximumLength(QueueService.MaxDescriptionLength);
        RuleFor(x => x.AverageMinutes).InclusiveBetween(1, QueueService.MaxAverageMinutes);
        RuleFor(x => x.SortOrder).GreaterThanOrEqualTo(0);
    }
}

public sealed class SetServiceHoursCommandValidator : AbstractValidator<SetServiceHoursCommand>
{
    public SetServiceHoursCommandValidator()
    {
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Hours).NotNull();
        RuleForEach(x => x.Hours).Must(h => h.Start < h.End)
            .WithMessage("Each window must end after it starts, within the day.");
    }
}

public static class ListServicesEndpoint
{
    internal static RouteHandlerBuilder MapListServicesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/sites/{siteId:guid}/services", async (Guid siteId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListServicesQuery(siteId), ct)))
            .WithName("ListQueueServices")
            .WithSummary("Company: the services of a site, with their ticket windows")
            .RequirePermission(QueuesPermissions.Setup.View);
}

public static class CreateServiceEndpoint
{
    internal static RouteHandlerBuilder MapCreateServiceEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/sites/{siteId:guid}/services", async (Guid siteId, CreateServiceCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    return TypedResults.Ok(await mediator.Send(command with { SiteId = siteId }, ct));
                })
            .WithName("CreateQueueService")
            .WithSummary("Company: add a service (a queue) to a site")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class UpdateServiceEndpoint
{
    internal static RouteHandlerBuilder MapUpdateServiceEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/services/{serviceId:guid}", async (Guid serviceId, UpdateServiceCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    await mediator.Send(command with { ServiceId = serviceId }, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateQueueService")
            .WithSummary("Company: change a service")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class SetServiceHoursEndpoint
{
    internal static RouteHandlerBuilder MapSetServiceHoursEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/services/{serviceId:guid}/hours", async (Guid serviceId, ServiceHoursBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    await mediator.Send(new SetServiceHoursCommand(serviceId, body.Hours ?? []), ct);
                    return Results.NoContent();
                })
            .WithName("SetQueueServiceHours")
            .WithSummary("Company: weekly windows in which the service issues tickets (site local time)")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public sealed record ServiceHoursBody(IReadOnlyList<ServiceHoursDto>? Hours);
