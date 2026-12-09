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
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Appointments;

// ─── Appointment types ─────────────────────────────────────────────────

public sealed class ListAppointmentTypesQueryHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access)
    : IQueryHandler<ListAppointmentTypesQuery, IReadOnlyList<AppointmentTypeDto>>
{
    public async ValueTask<IReadOnlyList<AppointmentTypeDto>> Handle(ListAppointmentTypesQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        QueueService service = await engine.RequireServiceAsync(access.RequireCompanyId(), query.ServiceId, cancellationToken).ConfigureAwait(false);
        List<AppointmentType> types = await db.AppointmentTypes.AsNoTracking().Where(t => t.ServiceId == service.Id)
            .OrderBy(t => t.SortOrder).ThenBy(t => t.Name).ToListAsync(cancellationToken).ConfigureAwait(false);
        return types.Select(t => t.ToDto()).ToList();
    }
}

public sealed class CreateAppointmentTypeCommandHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<CreateAppointmentTypeCommand, Guid>
{
    public async ValueTask<Guid> Handle(CreateAppointmentTypeCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        QueueService service = await engine.RequireServiceAsync(access.RequireCompanyId(), command.ServiceId, cancellationToken).ConfigureAwait(false);
        await AgendaRules.EnsureTypeNameFreeAsync(db, service.Id, command.Name, null, cancellationToken).ConfigureAwait(false);
        var type = AppointmentType.Create(service, command.Name, command.Description, command.DurationMinutes, command.BookableByVisitors, command.SortOrder);
        db.AppointmentTypes.Add(type);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return type.Id;
    }
}

public sealed class UpdateAppointmentTypeCommandHandler(QueuesDbContext db, AppointmentBook book, QueuesAccess access)
    : ICommandHandler<UpdateAppointmentTypeCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateAppointmentTypeCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        AppointmentType type = await book.RequireTypeAsync(access.RequireCompanyId(), command.TypeId, cancellationToken).ConfigureAwait(false);
        await AgendaRules.EnsureTypeNameFreeAsync(db, type.ServiceId, command.Name, type.Id, cancellationToken).ConfigureAwait(false);
        // A new duration applies to new bookings: appointments already booked keep their length.
        type.Update(command.Name, command.Description, command.DurationMinutes, command.BookableByVisitors, command.SortOrder, command.IsActive);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

// ─── Agenda ────────────────────────────────────────────────────────────

public sealed class GetCounterAgendaQueryHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access)
    : IQueryHandler<GetCounterAgendaQuery, CounterAgendaDto>
{
    public async ValueTask<CounterAgendaDto> Handle(GetCounterAgendaQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Counter counter = await engine.RequireCounterAsync(access.RequireCompanyId(), query.CounterId, cancellationToken).ConfigureAwait(false);
        List<AgendaWindow> windows = await db.AgendaWindows.AsNoTracking().Where(w => w.CounterId == counter.Id)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        DateTime now = engine.UtcNow;
        List<AgendaBlock> blocks = await db.AgendaBlocks.AsNoTracking().Where(b => b.CounterId == counter.Id && b.EndUtc > now)
            .OrderBy(b => b.StartUtc).ToListAsync(cancellationToken).ConfigureAwait(false);
        return new CounterAgendaDto(counter.Id,
            windows.OrderBy(w => w.Day == DayOfWeek.Sunday ? 7 : (int)w.Day).ThenBy(w => w.Start)
                .Select(w => new AgendaWindowDto(w.Day, w.Start, w.End, w.TypeIds)).ToList(),
            blocks.Select(b => new AgendaBlockDto(b.Id, b.StartUtc, b.EndUtc, b.Reason)).ToList());
    }
}

public sealed class SetCounterAgendaCommandHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<SetCounterAgendaCommand, Unit>
{
    public async ValueTask<Unit> Handle(SetCounterAgendaCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Counter counter = await engine.RequireCounterAsync(access.RequireCompanyId(), command.CounterId, cancellationToken).ConfigureAwait(false);
        List<Guid> typeIds = command.Windows.SelectMany(w => w.TypeIds).Distinct().ToList();
        List<AppointmentType> types = await db.AppointmentTypes.AsNoTracking().Where(t => typeIds.Contains(t.Id))
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        // Only types of services this room serves.
        if (types.Count != typeIds.Count || types.Any(t => t.TenantId != counter.TenantId || !counter.ServiceIds.Contains(t.ServiceId)))
        {
            throw new QueueRuleException($"Every appointment type must belong to a service of {counter.Name}.");
        }
        List<AgendaWindow> windows = command.Windows
            .Select(w => AgendaWindow.Create(counter.TenantId, counter.Id, w.Day, w.Start, w.End, w.TypeIds)).ToList();
        AgendaWindow.EnsureNoOverlap(windows);

        await db.AgendaWindows.Where(w => w.CounterId == counter.Id).ExecuteDeleteAsync(cancellationToken).ConfigureAwait(false);
        db.AgendaWindows.AddRange(windows);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class CreateAgendaBlockCommandHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<CreateAgendaBlockCommand, Guid>
{
    public async ValueTask<Guid> Handle(CreateAgendaBlockCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        Counter counter = await engine.RequireCounterAsync(company, command.CounterId, cancellationToken).ConfigureAwait(false);
        Site site = await engine.RequireSiteAsync(company, counter.SiteId, cancellationToken).ConfigureAwait(false);
        var zone = TimeZoneInfo.FindSystemTimeZoneById(site.TimeZoneId);
        DateTime start = TimeZoneInfo.ConvertTimeToUtc(DateTime.SpecifyKind(command.StartLocal, DateTimeKind.Unspecified), zone);
        DateTime end = TimeZoneInfo.ConvertTimeToUtc(DateTime.SpecifyKind(command.EndLocal, DateTimeKind.Unspecified), zone);
        var block = AgendaBlock.Create(company, counter.Id, start, end, command.Reason);
        db.AgendaBlocks.Add(block);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return block.Id;
    }
}

public sealed class DeleteAgendaBlockCommandHandler(QueuesDbContext db, QueuesAccess access) : ICommandHandler<DeleteAgendaBlockCommand, Unit>
{
    public async ValueTask<Unit> Handle(DeleteAgendaBlockCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        int deleted = await db.AgendaBlocks.Where(b => b.Id == command.BlockId && b.TenantId == company)
            .ExecuteDeleteAsync(cancellationToken).ConfigureAwait(false);
        return deleted == 0 ? throw new NotFoundException("Block not found.") : Unit.Value;
    }
}

internal static class AgendaRules
{
    public static async Task EnsureTypeNameFreeAsync(QueuesDbContext db, Guid serviceId, string name, Guid? exceptId, CancellationToken ct)
    {
        string trimmed = name.Trim();
        if (await db.AppointmentTypes.AnyAsync(t => t.ServiceId == serviceId && t.Name == trimmed && t.Id != exceptId, ct).ConfigureAwait(false))
        {
            throw new QueueRuleException($"The service already has an appointment type named {trimmed}.");
        }
    }

    public static AppointmentTypeDto ToDto(this AppointmentType t) =>
        new(t.Id, t.SiteId, t.ServiceId, t.Name, t.Description, t.DurationMinutes, t.BookableByVisitors, t.IsActive, t.SortOrder);
}

// ─── Validators ────────────────────────────────────────────────────────

public sealed class CreateAppointmentTypeCommandValidator : AbstractValidator<CreateAppointmentTypeCommand>
{
    public CreateAppointmentTypeCommandValidator()
    {
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(AppointmentType.MaxNameLength);
        RuleFor(x => x.Description).MaximumLength(AppointmentType.MaxDescriptionLength);
        RuleFor(x => x.DurationMinutes).InclusiveBetween(AppointmentType.MinDuration, AppointmentType.MaxDuration);
    }
}

public sealed class UpdateAppointmentTypeCommandValidator : AbstractValidator<UpdateAppointmentTypeCommand>
{
    public UpdateAppointmentTypeCommandValidator()
    {
        RuleFor(x => x.TypeId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(AppointmentType.MaxNameLength);
        RuleFor(x => x.Description).MaximumLength(AppointmentType.MaxDescriptionLength);
        RuleFor(x => x.DurationMinutes).InclusiveBetween(AppointmentType.MinDuration, AppointmentType.MaxDuration);
    }
}

public sealed class SetCounterAgendaCommandValidator : AbstractValidator<SetCounterAgendaCommand>
{
    public SetCounterAgendaCommandValidator()
    {
        RuleFor(x => x.CounterId).NotEmpty();
        RuleFor(x => x.Windows).NotNull().Must(w => w.Count <= 50).WithMessage("At most 50 agenda windows.");
        RuleForEach(x => x.Windows).ChildRules(w =>
        {
            w.RuleFor(x => x.Day).IsInEnum();
            w.RuleFor(x => x.End).GreaterThan(x => x.Start).WithMessage("A window must end after it starts.");
            w.RuleFor(x => x.TypeIds).NotEmpty().WithMessage("Choose at least one appointment type.");
        });
    }
}

public sealed class CreateAgendaBlockCommandValidator : AbstractValidator<CreateAgendaBlockCommand>
{
    public CreateAgendaBlockCommandValidator()
    {
        RuleFor(x => x.CounterId).NotEmpty();
        RuleFor(x => x.EndLocal).GreaterThan(x => x.StartLocal).WithMessage("A block must end after it starts.");
        RuleFor(x => x).Must(x => (x.EndLocal - x.StartLocal).TotalDays <= 366).WithMessage("A block lasts at most one year.");
        RuleFor(x => x.Reason).MaximumLength(AgendaBlock.MaxReasonLength);
    }
}

public sealed class DeleteAgendaBlockCommandValidator : AbstractValidator<DeleteAgendaBlockCommand>
{
    public DeleteAgendaBlockCommandValidator() => RuleFor(x => x.BlockId).NotEmpty();
}

// ─── Endpoints ─────────────────────────────────────────────────────────

public static class ListAppointmentTypesEndpoint
{
    internal static RouteHandlerBuilder MapListAppointmentTypesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/services/{serviceId:guid}/appointment-types", async (Guid serviceId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListAppointmentTypesQuery(serviceId), ct)))
            .WithName("ListAppointmentTypes")
            .WithSummary("Company: appointment types of a service (name, duration, bookable from the app)")
            .RequirePermission(QueuesPermissions.Setup.View);
}

public static class CreateAppointmentTypeEndpoint
{
    internal static RouteHandlerBuilder MapCreateAppointmentTypeEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/services/{serviceId:guid}/appointment-types", async (Guid serviceId, CreateAppointmentTypeCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command with { ServiceId = serviceId }, ct)))
            .WithName("CreateAppointmentType")
            .WithSummary("Company: add an appointment type to a service")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class UpdateAppointmentTypeEndpoint
{
    internal static RouteHandlerBuilder MapUpdateAppointmentTypeEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/appointment-types/{typeId:guid}", async (Guid typeId, UpdateAppointmentTypeCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command with { TypeId = typeId }, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateAppointmentType")
            .WithSummary("Company: change an appointment type (a new duration applies to new bookings)")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class GetCounterAgendaEndpoint
{
    internal static RouteHandlerBuilder MapGetCounterAgendaEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/counters/{counterId:guid}/agenda", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetCounterAgendaQuery(counterId), ct)))
            .WithName("GetCounterAgenda")
            .WithSummary("Company: weekly agenda of a room and its blocks from today on")
            .RequirePermission(QueuesPermissions.Setup.View);
}

public static class SetCounterAgendaEndpoint
{
    internal static RouteHandlerBuilder MapSetCounterAgendaEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/counters/{counterId:guid}/agenda", async (Guid counterId, SetCounterAgendaCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command with { CounterId = counterId }, ct);
                    return Results.NoContent();
                })
            .WithName("SetCounterAgenda")
            .WithSummary("Company: replace the weekly agenda of a room (booked appointments stay)")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class CreateAgendaBlockEndpoint
{
    internal static RouteHandlerBuilder MapCreateAgendaBlockEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/counters/{counterId:guid}/agenda/blocks", async (Guid counterId, CreateAgendaBlockCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command with { CounterId = counterId }, ct)))
            .WithName("CreateAgendaBlock")
            .WithSummary("Company: no appointments in a room in this interval (site local time)")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class DeleteAgendaBlockEndpoint
{
    internal static RouteHandlerBuilder MapDeleteAgendaBlockEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapDelete("/agenda/blocks/{blockId:guid}", async (Guid blockId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new DeleteAgendaBlockCommand(blockId), ct);
                    return Results.NoContent();
                })
            .WithName("DeleteAgendaBlock")
            .WithSummary("Company: remove a block")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}
