using FluentValidation;
using FSH.Framework.Shared.Identity.Authorization;
using FSH.Modules.Queues.Contracts.Authorization;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Contracts.v1;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace FSH.Modules.Queues.Features.v1.Desk;

// ─── Counter open / close / board ──────────────────────────────────────

public sealed class OpenCounterCommandHandler(QueueEngine engine, QueuesNotifier notifier, QueuesAccess access) : ICommandHandler<OpenCounterCommand, Unit>
{
    public async ValueTask<Unit> Handle(OpenCounterCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Counter counter = await engine.RequireCounterAsync(access.RequireCompanyId(), command.CounterId, cancellationToken).ConfigureAwait(false);
        counter.Open();
        await engine.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        await notifier.ChangedAsync(counter.TenantId, counter.SiteId, null, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

/// <summary>Closing a counter does not touch its current ticket: the operator finishes it first or it stays called.</summary>
public sealed class CloseCounterCommandHandler(QueueEngine engine, QueuesNotifier notifier, QueuesAccess access) : ICommandHandler<CloseCounterCommand, Unit>
{
    public async ValueTask<Unit> Handle(CloseCounterCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Counter counter = await engine.RequireCounterAsync(access.RequireCompanyId(), command.CounterId, cancellationToken).ConfigureAwait(false);
        Ticket? current = await engine.CurrentAtCounterAsync(counter.Id, cancellationToken).ConfigureAwait(false);
        if (current is not null)
        {
            throw new QueueRuleException($"Close ticket {current.Number} before closing {counter.Name}.", QueueErrorCodes.CounterBusy);
        }
        counter.Close();
        await engine.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        await notifier.ChangedAsync(counter.TenantId, counter.SiteId, null, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class GetCounterBoardQueryHandler(QueueEngine engine, QueuesAccess access) : IQueryHandler<GetCounterBoardQuery, CounterBoardDto>
{
    public async ValueTask<CounterBoardDto> Handle(GetCounterBoardQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        string company = access.RequireCompanyId();
        Counter counter = await engine.RequireCounterAsync(company, query.CounterId, cancellationToken).ConfigureAwait(false);
        QueueSettings settings = await engine.GetSettingsAsync(company, cancellationToken).ConfigureAwait(false);
        Ticket? current = await engine.CurrentAtCounterAsync(counter.Id, cancellationToken).ConfigureAwait(false);
        List<Ticket> waiting = await engine.WaitingAsync(counter.SiteId, counter.ServiceIds, settings.PriorityBoostMinutes, cancellationToken, counter.Id).ConfigureAwait(false);
        Dictionary<Guid, string> codes = await engine.ServiceCodesAsync(counter.SiteId, cancellationToken).ConfigureAwait(false);
        var visitors = await engine.VisitorCardsAsync(company, current is null ? waiting : [current, .. waiting], cancellationToken).ConfigureAwait(false);
        return new CounterBoardDto(
            counter.ToDto(),
            current?.ToStaffDto(codes.GetValueOrDefault(current.ServiceId, "?"), visitors),
            waiting.Select(t => t.ToStaffDto(codes.GetValueOrDefault(t.ServiceId, "?"), visitors)).ToList());
    }
}

// ─── Calls ─────────────────────────────────────────────────────────────

public sealed class CallNextTicketCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<CallNextTicketCommand, StaffTicketDto?>
{
    public async ValueTask<StaffTicketDto?> Handle(CallNextTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Ticket? ticket = await engine.CallNextAsync(access.RequireCompanyId(), command.CounterId, access.UserId, cancellationToken).ConfigureAwait(false);
        return ticket is null ? null : await engine.ToStaffAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class CallTicketCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<CallTicketCommand, StaffTicketDto>
{
    public async ValueTask<StaffTicketDto> Handle(CallTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Ticket ticket = await engine.CallSpecificAsync(access.RequireCompanyId(), command.TicketId, command.CounterId, access.UserId, cancellationToken).ConfigureAwait(false);
        return await engine.ToStaffAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class ApplyTicketActionCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<ApplyTicketActionCommand, StaffTicketDto>
{
    public async ValueTask<StaffTicketDto> Handle(ApplyTicketActionCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Ticket ticket = await engine.RequireTicketAsync(access.RequireCompanyId(), command.TicketId, cancellationToken).ConfigureAwait(false);
        DateTime now = engine.UtcNow;
        switch (command.Action)
        {
            case TicketAction.Recall:
                await engine.RecallAsync(ticket, cancellationToken).ConfigureAwait(false);
                break;
            case TicketAction.Start:
                ticket.Start(now);
                break;
            case TicketAction.Complete:
                ticket.Complete(now);
                break;
            case TicketAction.NoShow:
                ticket.MarkNoShow(now);
                break;
            case TicketAction.Cancel:
                ticket.Cancel(now);
                break;
            case TicketAction.Requeue:
                ticket.Requeue();
                break;
            default:
                throw new QueueRuleException("Unknown action.");
        }
        if (command.Action != TicketAction.Recall)
        {
            await engine.SaveAsync(ticket, cancellationToken).ConfigureAwait(false);
        }
        return await engine.ToStaffAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class TransferTicketCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<TransferTicketCommand, StaffTicketDto>
{
    public async ValueTask<StaffTicketDto> Handle(TransferTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        Ticket ticket = await engine.RequireTicketAsync(company, command.TicketId, cancellationToken).ConfigureAwait(false);
        QueueService target = await engine.RequireServiceAsync(company, command.ServiceId, cancellationToken).ConfigureAwait(false);
        if (target.SiteId != ticket.SiteId) throw new QueueRuleException("A ticket moves only to a service of the same site.");
        if (!target.IsActive) throw new QueueRuleException($"{target.Name} is not active.", QueueErrorCodes.ServiceClosed);
        ticket.Transfer(target.Id);
        await engine.SaveAsync(ticket, cancellationToken).ConfigureAwait(false);
        return await engine.ToStaffAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class SetTicketPriorityCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<SetTicketPriorityCommand, StaffTicketDto>
{
    public async ValueTask<StaffTicketDto> Handle(SetTicketPriorityCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Ticket ticket = await engine.RequireTicketAsync(access.RequireCompanyId(), command.TicketId, cancellationToken).ConfigureAwait(false);
        ticket.SetPriority(command.Priority);
        await engine.SaveAsync(ticket, cancellationToken).ConfigureAwait(false);
        return await engine.ToStaffAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

/// <summary>Desk tickets ignore the opening windows: the person is already in front of the operator.</summary>
public sealed class IssueDeskTicketCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<IssueDeskTicketCommand, PublicTicketDto>
{
    public async ValueTask<PublicTicketDto> Handle(IssueDeskTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        QueueService service = await engine.RequireServiceAsync(company, command.ServiceId, cancellationToken).ConfigureAwait(false);
        Site site = await engine.RequireSiteAsync(company, service.SiteId, cancellationToken).ConfigureAwait(false);
        Ticket ticket = await engine.IssueAsync(site, service, command.Priority, TicketSource.Desk, null, cancellationToken).ConfigureAwait(false);
        return await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

// ─── Validators ────────────────────────────────────────────────────────

public sealed class OpenCounterCommandValidator : AbstractValidator<OpenCounterCommand>
{
    public OpenCounterCommandValidator() => RuleFor(x => x.CounterId).NotEmpty();
}

public sealed class CloseCounterCommandValidator : AbstractValidator<CloseCounterCommand>
{
    public CloseCounterCommandValidator() => RuleFor(x => x.CounterId).NotEmpty();
}

public sealed class CallNextTicketCommandValidator : AbstractValidator<CallNextTicketCommand>
{
    public CallNextTicketCommandValidator() => RuleFor(x => x.CounterId).NotEmpty();
}

public sealed class CallTicketCommandValidator : AbstractValidator<CallTicketCommand>
{
    public CallTicketCommandValidator()
    {
        RuleFor(x => x.TicketId).NotEmpty();
        RuleFor(x => x.CounterId).NotEmpty();
    }
}

public sealed class ApplyTicketActionCommandValidator : AbstractValidator<ApplyTicketActionCommand>
{
    public ApplyTicketActionCommandValidator()
    {
        RuleFor(x => x.TicketId).NotEmpty();
        RuleFor(x => x.Action).IsInEnum();
    }
}

public sealed class TransferTicketCommandValidator : AbstractValidator<TransferTicketCommand>
{
    public TransferTicketCommandValidator()
    {
        RuleFor(x => x.TicketId).NotEmpty();
        RuleFor(x => x.ServiceId).NotEmpty();
    }
}

public sealed class SetTicketPriorityCommandValidator : AbstractValidator<SetTicketPriorityCommand>
{
    public SetTicketPriorityCommandValidator()
    {
        RuleFor(x => x.TicketId).NotEmpty();
        RuleFor(x => x.Priority).IsInEnum();
    }
}

public sealed class IssueDeskTicketCommandValidator : AbstractValidator<IssueDeskTicketCommand>
{
    public IssueDeskTicketCommandValidator()
    {
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Priority).IsInEnum();
    }
}

// ─── Endpoints ─────────────────────────────────────────────────────────

public static class OpenCounterEndpoint
{
    internal static RouteHandlerBuilder MapOpenCounterEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/counters/{counterId:guid}/open", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new OpenCounterCommand(counterId), ct);
                    return Results.NoContent();
                })
            .WithName("OpenQueueCounter")
            .WithSummary("Desk: open the counter (it starts taking tickets)")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public static class CloseCounterEndpoint
{
    internal static RouteHandlerBuilder MapCloseCounterEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/counters/{counterId:guid}/close", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new CloseCounterCommand(counterId), ct);
                    return Results.NoContent();
                })
            .WithName("CloseQueueCounter")
            .WithSummary("Desk: close the counter")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public static class GetCounterBoardEndpoint
{
    internal static RouteHandlerBuilder MapGetCounterBoardEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/counters/{counterId:guid}/board", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetCounterBoardQuery(counterId), ct)))
            .WithName("GetQueueCounterBoard")
            .WithSummary("Desk: the counter, its current ticket and its queue in calling order")
            .RequirePermission(QueuesPermissions.Desk.View);
}

public static class CallNextTicketEndpoint
{
    internal static RouteHandlerBuilder MapCallNextTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/counters/{counterId:guid}/call-next", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                {
                    StaffTicketDto? ticket = await mediator.Send(new CallNextTicketCommand(counterId), ct);
                    return ticket is null ? Results.NoContent() : Results.Ok(ticket);
                })
            .WithName("CallNextQueueTicket")
            .WithSummary("Desk: call the next ticket (204 when nobody waits); the boards show and announce it")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public static class CallTicketEndpoint
{
    internal static RouteHandlerBuilder MapCallTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/tickets/{ticketId:guid}/call", async (Guid ticketId, CallTicketBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new CallTicketCommand(ticketId, body.CounterId), ct));
                })
            .WithName("CallQueueTicket")
            .WithSummary("Desk: call a specific waiting ticket to a counter")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public sealed record CallTicketBody(Guid CounterId);

public static class ApplyTicketActionEndpoint
{
    internal static RouteHandlerBuilder MapApplyTicketActionEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/tickets/{ticketId:guid}/actions/{action}", async (Guid ticketId, TicketAction action, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ApplyTicketActionCommand(ticketId, action), ct)))
            .WithName("ApplyQueueTicketAction")
            .WithSummary("Desk: recall, start, complete, no-show, cancel or requeue a ticket")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public static class TransferTicketEndpoint
{
    internal static RouteHandlerBuilder MapTransferTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/tickets/{ticketId:guid}/transfer", async (Guid ticketId, TransferTicketBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new TransferTicketCommand(ticketId, body.ServiceId), ct));
                })
            .WithName("TransferQueueTicket")
            .WithSummary("Desk: move a ticket to another service of the site, keeping its number and place")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public sealed record TransferTicketBody(Guid ServiceId);

public static class SetTicketPriorityEndpoint
{
    internal static RouteHandlerBuilder MapSetTicketPriorityEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/tickets/{ticketId:guid}/priority", async (Guid ticketId, TicketPriorityBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new SetTicketPriorityCommand(ticketId, body.Priority), ct));
                })
            .WithName("SetQueueTicketPriority")
            .WithSummary("Desk: change the priority of a waiting ticket (urgent goes first)")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public sealed record TicketPriorityBody(TicketPriority Priority);

public static class IssueDeskTicketEndpoint
{
    internal static RouteHandlerBuilder MapIssueDeskTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/services/{serviceId:guid}/tickets", async (Guid serviceId, TicketPriorityBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new IssueDeskTicketCommand(serviceId, body.Priority), ct));
                })
            .WithName("IssueQueueDeskTicket")
            .WithSummary("Desk: issue a ticket for a walk-in (any priority, any time)")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}
