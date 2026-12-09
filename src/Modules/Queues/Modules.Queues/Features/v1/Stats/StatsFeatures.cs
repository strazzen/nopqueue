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

namespace FSH.Modules.Queues.Features.v1.Stats;

/// <summary>
/// Wait = issue (or appointment) → first call; service time = start → close. Hourly load in site
/// local time. Computed in memory over the period's tickets (one site, at most 92 days).
/// </summary>
public sealed class GetQueueStatsQueryHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access) : IQueryHandler<GetQueueStatsQuery, QueueStatsDto>
{
    public async ValueTask<QueueStatsDto> Handle(GetQueueStatsQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Site site = await engine.RequireSiteAsync(access.RequireCompanyId(), query.SiteId, cancellationToken).ConfigureAwait(false);
        List<QueueService> services = await db.Services.AsNoTracking().Where(s => s.SiteId == site.Id)
            .OrderBy(s => s.SortOrder).ThenBy(s => s.Code).ToListAsync(cancellationToken).ConfigureAwait(false);
        var tickets = await db.Tickets.AsNoTracking()
            .Where(t => t.SiteId == site.Id && t.Day >= query.From && t.Day <= query.To)
            .Select(t => new { t.ServiceId, t.Status, t.IssuedAtUtc, t.ReferenceAtUtc, t.CalledAtUtc, t.ServingAtUtc, t.ClosedAtUtc })
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        var waitingNow = await db.Tickets.AsNoTracking()
            .Where(t => t.SiteId == site.Id && t.Status == TicketStatus.Waiting)
            .GroupBy(t => t.ServiceId).Select(g => new { g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.Key, x => x.Count, cancellationToken).ConfigureAwait(false);

        var perService = services.Select(s =>
        {
            var mine = tickets.Where(t => t.ServiceId == s.Id).ToList();
            List<double> waits = mine.Where(t => t.CalledAtUtc is not null)
                .Select(t => Math.Max(0, (t.CalledAtUtc!.Value - t.ReferenceAtUtc).TotalMinutes)).ToList();
            List<double> serviceTimes = mine.Where(t => t.ServingAtUtc is not null && t.ClosedAtUtc is not null && t.Status == TicketStatus.Done)
                .Select(t => (t.ClosedAtUtc!.Value - t.ServingAtUtc!.Value).TotalMinutes).ToList();
            return new ServiceStatsDto(s.Id, s.Code, s.Name,
                Issued: mine.Count,
                Served: mine.Count(t => t.Status == TicketStatus.Done),
                NoShow: mine.Count(t => t.Status == TicketStatus.NoShow),
                Cancelled: mine.Count(t => t.Status == TicketStatus.Cancelled),
                WaitingNow: waitingNow.GetValueOrDefault(s.Id),
                AverageWaitMinutes: waits.Count > 0 ? Math.Round(waits.Average(), 1) : null,
                MaxWaitMinutes: waits.Count > 0 ? Math.Round(waits.Max(), 1) : null,
                AverageServiceMinutes: serviceTimes.Count > 0 ? Math.Round(serviceTimes.Average(), 1) : null);
        }).ToList();

        var hourly = tickets
            .GroupBy(t => QueueClock.ToLocal(t.IssuedAtUtc, site.TimeZoneId).Hour)
            .OrderBy(g => g.Key)
            .Select(g => new HourlyLoadDto(g.Key, g.Count()))
            .ToList();
        return new QueueStatsDto(perService, hourly);
    }
}

public sealed class GetQueueStatsQueryValidator : AbstractValidator<GetQueueStatsQuery>
{
    public GetQueueStatsQueryValidator()
    {
        RuleFor(x => x.SiteId).NotEmpty();
        RuleFor(x => x).Must(x => x.From <= x.To && x.To.DayNumber - x.From.DayNumber <= 92)
            .WithMessage("Choose a period of at most 92 days.");
    }
}

public static class GetQueueStatsEndpoint
{
    internal static RouteHandlerBuilder MapGetQueueStatsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/sites/{siteId:guid}/stats", async (Guid siteId, DateOnly from, DateOnly to, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetQueueStatsQuery(siteId, from, to), ct)))
            .WithName("GetQueueStats")
            .WithSummary("Company: tickets, served, no-shows, waiting and service times, hourly load (max 92 days)")
            .RequirePermission(QueuesPermissions.Stats.View);
}
