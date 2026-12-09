using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using Hangfire;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Queues.Jobs;

/// <summary>
/// Every hour (sites live in different time zones): tickets still open from a past local day are
/// closed as cancelled and the counters of that site are closed, so every morning starts empty.
/// Tickets older than the company's retention are deleted (they only feed the statistics).
/// </summary>
public sealed partial class QueuesNightlyJob(QueuesDbContext db, TimeProvider clock, ILogger<QueuesNightlyJob> logger)
{
    public const string JobId = "queues-day-close";

    [AutomaticRetry(Attempts = 3, DelaysInSeconds = [60, 300, 900])]
    public async Task RunAsync(CancellationToken cancellationToken)
    {
        DateTime now = clock.GetUtcNow().UtcDateTime;
        DateOnly utcTomorrow = DateOnly.FromDateTime(now).AddDays(1);

        List<Ticket> open = await db.Tickets
            .Where(t => t.Day < utcTomorrow && (t.Status == TicketStatus.Waiting || t.Status == TicketStatus.Called || t.Status == TicketStatus.Serving))
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        List<Guid> siteIds = open.Select(t => t.SiteId).Distinct().ToList();
        Dictionary<Guid, string> zones = await db.Sites.AsNoTracking().Where(s => siteIds.Contains(s.Id))
            .ToDictionaryAsync(s => s.Id, s => s.TimeZoneId, cancellationToken).ConfigureAwait(false);

        var closedSites = new HashSet<Guid>();
        int expired = 0;
        foreach (Ticket ticket in open)
        {
            string zone = zones.GetValueOrDefault(ticket.SiteId, Site.DefaultTimeZoneId);
            if (ticket.Day < QueueClock.LocalDay(now, zone))
            {
                ticket.Expire(now);
                closedSites.Add(ticket.SiteId);
                expired++;
            }
        }
        if (closedSites.Count > 0)
        {
            List<Counter> counters = await db.Counters.Where(c => closedSites.Contains(c.SiteId) && c.IsOpen)
                .ToListAsync(cancellationToken).ConfigureAwait(false);
            counters.ForEach(c => c.Close());
        }
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);

        // Appointments whose slot is over and that nobody checked in.
        int noShows = await db.Appointments
            .Where(a => a.Status == AppointmentStatus.Booked && a.EndUtc < now)
            .ExecuteUpdateAsync(u => u.SetProperty(a => a.Status, AppointmentStatus.NoShow), cancellationToken).ConfigureAwait(false);

        int deleted = 0;
        Dictionary<string, int> retention = await db.Settings.AsNoTracking()
            .ToDictionaryAsync(s => s.TenantId, s => s.RetentionDays, cancellationToken).ConfigureAwait(false);
        List<string> tenants = await db.Tickets.Select(t => t.TenantId).Distinct().ToListAsync(cancellationToken).ConfigureAwait(false);
        foreach (string tenant in tenants)
        {
            int days = retention.GetValueOrDefault(tenant, QueueSettings.DefaultRetentionDays);
            DateOnly limit = DateOnly.FromDateTime(now).AddDays(-days);
            deleted += await db.Tickets.Where(t => t.TenantId == tenant && t.Day < limit)
                .ExecuteDeleteAsync(cancellationToken).ConfigureAwait(false);
        }
        foreach (string tenant in await db.Appointments.Select(a => a.TenantId).Distinct().ToListAsync(cancellationToken).ConfigureAwait(false))
        {
            DateTime limit = now.AddDays(-retention.GetValueOrDefault(tenant, QueueSettings.DefaultRetentionDays));
            deleted += await db.Appointments.Where(a => a.TenantId == tenant && a.EndUtc < limit)
                .ExecuteDeleteAsync(cancellationToken).ConfigureAwait(false);
        }

        if (expired > 0 || deleted > 0 || noShows > 0) LogDone(logger, expired, noShows, deleted);
    }

    [LoggerMessage(Level = LogLevel.Information, Message = "Queues day close: {Expired} tickets left open expired, {NoShows} appointments not checked in, {Deleted} old tickets and appointments deleted")]
    private static partial void LogDone(ILogger logger, int expired, int noShows, int deleted);
}
