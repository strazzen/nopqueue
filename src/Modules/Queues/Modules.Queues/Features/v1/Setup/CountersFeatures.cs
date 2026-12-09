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

public sealed class ListCountersQueryHandler(QueuesDbContext db, QueuesAccess access) : IQueryHandler<ListCountersQuery, IReadOnlyList<CounterDto>>
{
    public async ValueTask<IReadOnlyList<CounterDto>> Handle(ListCountersQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        string company = access.RequireCompanyId();
        List<Counter> counters = await db.Counters.AsNoTracking()
            .Where(c => c.TenantId == company && c.SiteId == query.SiteId)
            .OrderBy(c => c.SortOrder).ThenBy(c => c.Name)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        return counters.Select(c => c.ToDto()).ToList();
    }
}

public sealed class CreateCounterCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<CreateCounterCommand, Guid>
{
    public async ValueTask<Guid> Handle(CreateCounterCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Site site = await engine.RequireSiteAsync(access.RequireCompanyId(), command.SiteId, cancellationToken).ConfigureAwait(false);
        await CounterRules.EnsureValidAsync(db, site.Id, command.Name, command.ServiceIds, null, cancellationToken).ConfigureAwait(false);
        var counter = Counter.Create(site.TenantId, site.Id, command.Name.Trim(), command.Kind, command.SortOrder, command.ServiceIds);
        db.Counters.Add(counter);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return counter.Id;
    }
}

public sealed class UpdateCounterCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<UpdateCounterCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateCounterCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Counter counter = await engine.RequireCounterAsync(access.RequireCompanyId(), command.CounterId, cancellationToken).ConfigureAwait(false);
        await CounterRules.EnsureValidAsync(db, counter.SiteId, command.Name, command.ServiceIds, counter.Id, cancellationToken).ConfigureAwait(false);
        counter.Update(command.Name.Trim(), command.Kind, command.SortOrder, command.IsActive, command.ServiceIds);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

internal static class CounterRules
{
    public static async Task EnsureValidAsync(QueuesDbContext db, Guid siteId, string name, IReadOnlyList<Guid> serviceIds, Guid? exceptId, CancellationToken ct)
    {
        string trimmed = name.Trim();
        if (await db.Counters.AnyAsync(c => c.SiteId == siteId && c.Name == trimmed && c.Id != exceptId, ct).ConfigureAwait(false))
        {
            throw new QueueRuleException($"The site already has a counter called {trimmed}.");
        }
        List<Guid> distinct = serviceIds.Distinct().ToList();
        int found = await db.Services.CountAsync(s => s.SiteId == siteId && distinct.Contains(s.Id), ct).ConfigureAwait(false);
        if (found != distinct.Count)
        {
            throw new QueueRuleException("A counter serves only services of its own site.");
        }
    }
}

public sealed class CreateCounterCommandValidator : AbstractValidator<CreateCounterCommand>
{
    public CreateCounterCommandValidator()
    {
        RuleFor(x => x.SiteId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(Counter.MaxNameLength);
        RuleFor(x => x.Kind).IsInEnum();
        RuleFor(x => x.SortOrder).GreaterThanOrEqualTo(0);
        RuleFor(x => x.ServiceIds).NotEmpty().WithMessage("A counter serves at least one service.");
    }
}

public sealed class UpdateCounterCommandValidator : AbstractValidator<UpdateCounterCommand>
{
    public UpdateCounterCommandValidator()
    {
        RuleFor(x => x.CounterId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(Counter.MaxNameLength);
        RuleFor(x => x.Kind).IsInEnum();
        RuleFor(x => x.SortOrder).GreaterThanOrEqualTo(0);
        RuleFor(x => x.ServiceIds).NotEmpty().WithMessage("A counter serves at least one service.");
    }
}

public static class ListCountersEndpoint
{
    internal static RouteHandlerBuilder MapListCountersEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/sites/{siteId:guid}/counters", async (Guid siteId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListCountersQuery(siteId), ct)))
            .WithName("ListQueueCounters")
            .WithSummary("Company: desks and rooms of a site")
            .RequirePermission(QueuesPermissions.Desk.View);
}

public static class CreateCounterEndpoint
{
    internal static RouteHandlerBuilder MapCreateCounterEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/sites/{siteId:guid}/counters", async (Guid siteId, CreateCounterCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    return TypedResults.Ok(await mediator.Send(command with { SiteId = siteId }, ct));
                })
            .WithName("CreateQueueCounter")
            .WithSummary("Company: add a desk or room and the services it serves")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class UpdateCounterEndpoint
{
    internal static RouteHandlerBuilder MapUpdateCounterEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/counters/{counterId:guid}", async (Guid counterId, UpdateCounterCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    await mediator.Send(command with { CounterId = counterId }, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateQueueCounter")
            .WithSummary("Company: change a desk or room")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}
