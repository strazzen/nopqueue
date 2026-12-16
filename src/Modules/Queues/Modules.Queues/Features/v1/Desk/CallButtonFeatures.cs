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

namespace FSH.Modules.Queues.Features.v1.Desk;

// ─── The doctor's call: one gesture closes the current visitor and calls the next ───────────

public sealed class CallNextAtCounterCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<CallNextAtCounterCommand, CounterCallDto>
{
    public async ValueTask<CounterCallDto> Handle(CallNextAtCounterCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        (Ticket? completed, Ticket? called) = await engine
            .CallNextAtCounterAsync(access.RequireCompanyId(), command.CounterId, access.UserId, cancellationToken).ConfigureAwait(false);
        return new CounterCallDto(
            completed is null ? null : await engine.ToStaffAsync(completed, cancellationToken).ConfigureAwait(false),
            called is null ? null : await engine.ToStaffAsync(called, cancellationToken).ConfigureAwait(false));
    }
}

public sealed class CallAgainAtCounterCommandHandler(QueueEngine engine, QueuesAccess access) : ICommandHandler<CallAgainAtCounterCommand, StaffTicketDto?>
{
    public async ValueTask<StaffTicketDto?> Handle(CallAgainAtCounterCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Ticket? ticket = await engine.RecallAtCounterAsync(access.RequireCompanyId(), command.CounterId, cancellationToken).ConfigureAwait(false);
        return ticket is null ? null : await engine.ToStaffAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

// ─── Physical buttons: managed by the staff, pressed anonymously with the secret in the URL ───

public sealed class ListCounterButtonsQueryHandler(QueuesDbContext db, QueuesAccess access) : IQueryHandler<ListCounterButtonsQuery, IReadOnlyList<CounterButtonDto>>
{
    public async ValueTask<IReadOnlyList<CounterButtonDto>> Handle(ListCounterButtonsQuery query, CancellationToken cancellationToken)
    {
        string company = access.RequireCompanyId();
        List<CounterButton> buttons = await db.CounterButtons.AsNoTracking()
            .Where(b => b.TenantId == company)
            .OrderBy(b => b.Name)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        return await CounterButtons.ToDtosAsync(db, company, buttons, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class CreateCounterButtonCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<CreateCounterButtonCommand, CounterButtonSecretDto>
{
    public async ValueTask<CounterButtonSecretDto> Handle(CreateCounterButtonCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        Counter counter = await engine.RequireCounterAsync(company, command.CounterId, cancellationToken).ConfigureAwait(false);
        (CounterButton button, string token) = CounterButton.Create(counter, command.Name, engine.UtcNow);
        db.CounterButtons.Add(button);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        IReadOnlyList<CounterButtonDto> dto = await CounterButtons.ToDtosAsync(db, company, [button], cancellationToken).ConfigureAwait(false);
        return new CounterButtonSecretDto(dto[0], token);
    }
}

public sealed class RenewCounterButtonTokenCommandHandler(QueuesDbContext db, QueuesAccess access) : ICommandHandler<RenewCounterButtonTokenCommand, CounterButtonSecretDto>
{
    public async ValueTask<CounterButtonSecretDto> Handle(RenewCounterButtonTokenCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        CounterButton button = await CounterButtons.RequireAsync(db, company, command.ButtonId, cancellationToken).ConfigureAwait(false);
        string token = button.RenewToken();
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        IReadOnlyList<CounterButtonDto> dto = await CounterButtons.ToDtosAsync(db, company, [button], cancellationToken).ConfigureAwait(false);
        return new CounterButtonSecretDto(dto[0], token);
    }
}

public sealed class DeleteCounterButtonCommandHandler(QueuesDbContext db, QueuesAccess access) : ICommandHandler<DeleteCounterButtonCommand, Unit>
{
    public async ValueTask<Unit> Handle(DeleteCounterButtonCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        CounterButton button = await CounterButtons.RequireAsync(db, access.RequireCompanyId(), command.ButtonId, cancellationToken).ConfigureAwait(false);
        db.CounterButtons.Remove(button);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

/// <summary>
/// A press: the secret identifies the button (and through it the company and the counter). A press
/// within <see cref="CounterButton.DebounceWindow"/> of the previous one is ignored; the check and the
/// update are one statement, so two requests arriving together cannot both pass.
/// </summary>
public sealed class PressCounterButtonCommandHandler(QueueEngine engine, QueuesDbContext db) : ICommandHandler<PressCounterButtonCommand, ButtonPressDto>
{
    public async ValueTask<ButtonPressDto> Handle(PressCounterButtonCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string hash = Device.HashToken(command.Token.Trim());
        CounterButton button = await db.CounterButtons.AsNoTracking().FirstOrDefaultAsync(b => b.TokenHash == hash, cancellationToken).ConfigureAwait(false)
            ?? throw new NotFoundException("Unknown button.");
        string counterName = await db.Counters.AsNoTracking().Where(c => c.Id == button.CounterId)
            .Select(c => c.Name).FirstAsync(cancellationToken).ConfigureAwait(false);

        DateTime now = engine.UtcNow;
        DateTime cutoff = now - CounterButton.DebounceWindow;
        int accepted = await db.CounterButtons
            .Where(b => b.Id == button.Id && (b.LastPressedAtUtc == null || b.LastPressedAtUtc <= cutoff || b.LastPressedAtUtc > now))
            .ExecuteUpdateAsync(u => u.SetProperty(b => b.LastPressedAtUtc, now), cancellationToken).ConfigureAwait(false);
        if (accepted == 0) return new ButtonPressDto("Ignored", null, counterName);

        if (command.Gesture == ButtonGesture.Recall)
        {
            Ticket? recalled = await engine.RecallAtCounterAsync(button.TenantId, button.CounterId, cancellationToken).ConfigureAwait(false);
            return recalled is null
                ? new ButtonPressDto("Nothing", null, counterName)
                : new ButtonPressDto("Recalled", recalled.Number, counterName);
        }

        (_, Ticket? called) = await engine.CallNextAtCounterAsync(button.TenantId, button.CounterId, null, cancellationToken).ConfigureAwait(false);
        return called is null
            ? new ButtonPressDto("Empty", null, counterName)
            : new ButtonPressDto("Called", called.Number, counterName);
    }
}

internal static class CounterButtons
{
    public static async Task<CounterButton> RequireAsync(QueuesDbContext db, string company, Guid buttonId, CancellationToken ct) =>
        await db.CounterButtons.FirstOrDefaultAsync(b => b.Id == buttonId && b.TenantId == company, ct).ConfigureAwait(false)
            ?? throw new NotFoundException("Button not found.");

    public static async Task<IReadOnlyList<CounterButtonDto>> ToDtosAsync(QueuesDbContext db, string company, IReadOnlyCollection<CounterButton> buttons, CancellationToken ct)
    {
        Dictionary<Guid, string> sites = await db.Sites.AsNoTracking().Where(s => s.TenantId == company)
            .ToDictionaryAsync(s => s.Id, s => s.Name, ct).ConfigureAwait(false);
        Dictionary<Guid, string> counters = await db.Counters.AsNoTracking().Where(c => c.TenantId == company)
            .ToDictionaryAsync(c => c.Id, c => c.Name, ct).ConfigureAwait(false);
        return buttons.Select(b => new CounterButtonDto(
            b.Id, b.Name, b.SiteId, sites.GetValueOrDefault(b.SiteId, string.Empty),
            b.CounterId, counters.GetValueOrDefault(b.CounterId, string.Empty), b.CreatedAtUtc, b.LastPressedAtUtc)).ToList();
    }
}

// ─── Validators ──────────────────────────────────────────────────────

public sealed class CallNextAtCounterCommandValidator : AbstractValidator<CallNextAtCounterCommand>
{
    public CallNextAtCounterCommandValidator() => RuleFor(x => x.CounterId).NotEmpty();
}

public sealed class CallAgainAtCounterCommandValidator : AbstractValidator<CallAgainAtCounterCommand>
{
    public CallAgainAtCounterCommandValidator() => RuleFor(x => x.CounterId).NotEmpty();
}

public sealed class CreateCounterButtonCommandValidator : AbstractValidator<CreateCounterButtonCommand>
{
    public CreateCounterButtonCommandValidator()
    {
        RuleFor(x => x.CounterId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(CounterButton.MaxNameLength);
    }
}

public sealed class RenewCounterButtonTokenCommandValidator : AbstractValidator<RenewCounterButtonTokenCommand>
{
    public RenewCounterButtonTokenCommandValidator() => RuleFor(x => x.ButtonId).NotEmpty();
}

public sealed class DeleteCounterButtonCommandValidator : AbstractValidator<DeleteCounterButtonCommand>
{
    public DeleteCounterButtonCommandValidator() => RuleFor(x => x.ButtonId).NotEmpty();
}

public sealed class PressCounterButtonCommandValidator : AbstractValidator<PressCounterButtonCommand>
{
    public PressCounterButtonCommandValidator()
    {
        RuleFor(x => x.Token).NotEmpty().MaximumLength(64);
        RuleFor(x => x.Gesture).IsInEnum();
    }
}

// ─── Endpoints ────────────────────────────────────────────────────────

public static class CallNextAtCounterEndpoint
{
    internal static RouteHandlerBuilder MapCallNextAtCounterEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/counters/{counterId:guid}/next", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new CallNextAtCounterCommand(counterId), ct)))
            .WithName("CallNextAtQueueCounter")
            .WithSummary("Doctor's call: open the counter if closed, close the current visitor as served, call the next")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public static class CallAgainAtCounterEndpoint
{
    internal static RouteHandlerBuilder MapCallAgainAtCounterEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/counters/{counterId:guid}/recall", async (Guid counterId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new CallAgainAtCounterCommand(counterId), ct)))
            .WithName("CallAgainAtQueueCounter")
            .WithSummary("Call again the visitor called at the counter (null when there is none)")
            .RequirePermission(QueuesPermissions.Desk.Operate);
}

public static class ListCounterButtonsEndpoint
{
    internal static RouteHandlerBuilder MapListCounterButtonsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/buttons", async (IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListCounterButtonsQuery(), ct)))
            .WithName("ListQueueCounterButtons")
            .WithSummary("The company's call buttons")
            .RequirePermission(QueuesPermissions.Devices.View);
}

public static class CreateCounterButtonEndpoint
{
    internal static RouteHandlerBuilder MapCreateCounterButtonEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/buttons", async (CreateCounterButtonCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("CreateQueueCounterButton")
            .WithSummary("Add a call button to a counter: the secret is returned once")
            .RequirePermission(QueuesPermissions.Devices.Manage);
}

public static class RenewCounterButtonTokenEndpoint
{
    internal static RouteHandlerBuilder MapRenewCounterButtonTokenEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/buttons/{buttonId:guid}/new-link", async (Guid buttonId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new RenewCounterButtonTokenCommand(buttonId), ct)))
            .WithName("RenewQueueCounterButtonToken")
            .WithSummary("New secret for a call button: the old URLs stop working")
            .RequirePermission(QueuesPermissions.Devices.Manage);
}

public static class DeleteCounterButtonEndpoint
{
    internal static RouteHandlerBuilder MapDeleteCounterButtonEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapDelete("/buttons/{buttonId:guid}", async (Guid buttonId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new DeleteCounterButtonCommand(buttonId), ct);
                    return TypedResults.NoContent();
                })
            .WithName("DeleteQueueCounterButton")
            .WithSummary("Remove a call button")
            .RequirePermission(QueuesPermissions.Devices.Manage);
}

/// <summary>
/// The URLs the button calls. GET and POST both work: commercial buttons (Shelly and similar) send a
/// plain GET per gesture. Anonymous: the secret in the path is the credential.
/// </summary>
public static class CallFromButtonEndpoint
{
    private static readonly string[] Methods = ["GET", "POST"];

    internal static RouteHandlerBuilder MapCallFromButtonEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapMethods("/buttons/{token}/{gesture}", Methods, async (string token, string gesture, IMediator mediator, CancellationToken ct) =>
                {
                    ButtonGesture? parsed = gesture.ToUpperInvariant() switch
                    {
                        "NEXT" => ButtonGesture.Next,
                        "RECALL" => ButtonGesture.Recall,
                        _ => null,
                    };
                    if (parsed is null) throw new NotFoundException("Unknown gesture: use next or recall.");
                    return TypedResults.Ok(await mediator.Send(new PressCounterButtonCommand(token, parsed.Value), ct));
                })
            .WithName("CallFromQueueCounterButton")
            .WithSummary("Call button: next = close the current visitor and call the next, recall = call again")
            .AllowAnonymous();
}
