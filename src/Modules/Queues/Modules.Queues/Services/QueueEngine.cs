using FSH.Framework.Core.Exceptions;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Visitors.Contracts.Dtos;
using FSH.Modules.Visitors.Contracts.v1;
using Mediator;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace FSH.Modules.Queues.Services;

/// <summary>
/// Queue operations shared by staff, kiosk, app and boards. Every lookup takes the tenant it must
/// belong to (the data is global). Saves notify boards, staff and visitors through
/// <see cref="QueuesNotifier"/>.
/// </summary>
public sealed class QueueEngine(QueuesDbContext db, QueuesNotifier notifier, TimeProvider clock, IMediator mediator)
{
    private const int MaxSaveAttempts = 5;

    public DateTime UtcNow => clock.GetUtcNow().UtcDateTime;

    // ─── Lookups ────────────────────────────────────────────────────────

    public async Task<Site> RequireSiteAsync(string tenantId, Guid siteId, CancellationToken ct)
    {
        Site? site = await db.Sites.FirstOrDefaultAsync(s => s.Id == siteId && s.TenantId == tenantId, ct).ConfigureAwait(false);
        return site ?? throw new NotFoundException("Site not found.");
    }

    public async Task<QueueService> RequireServiceAsync(string tenantId, Guid serviceId, CancellationToken ct)
    {
        QueueService? service = await db.Services.FirstOrDefaultAsync(s => s.Id == serviceId && s.TenantId == tenantId, ct).ConfigureAwait(false);
        return service ?? throw new NotFoundException("Service not found.");
    }

    public async Task<Counter> RequireCounterAsync(string tenantId, Guid counterId, CancellationToken ct)
    {
        Counter? counter = await db.Counters.FirstOrDefaultAsync(c => c.Id == counterId && c.TenantId == tenantId, ct).ConfigureAwait(false);
        return counter ?? throw new NotFoundException("Counter not found.");
    }

    public async Task<Ticket> RequireTicketAsync(string tenantId, Guid ticketId, CancellationToken ct)
    {
        Ticket? ticket = await db.Tickets.FirstOrDefaultAsync(t => t.Id == ticketId && t.TenantId == tenantId, ct).ConfigureAwait(false);
        return ticket ?? throw new NotFoundException("Ticket not found.");
    }

    public async Task<QueueSettings> GetSettingsAsync(string tenantId, CancellationToken ct) =>
        await db.Settings.AsNoTracking().FirstOrDefaultAsync(s => s.TenantId == tenantId, ct).ConfigureAwait(false)
        ?? QueueSettings.CreateDefault(tenantId);

    // ─── Issue ──────────────────────────────────────────────────────────

    /// <summary>
    /// Next number of the service for the site's local day. Two kiosks issuing at the same moment
    /// collide on the unique (service, day, sequence) index: the loser takes the next number.
    /// </summary>
    public async Task<Ticket> IssueAsync(Site site, QueueService service, TicketPriority priority, TicketSource source,
        Guid? visitorUserId, CancellationToken ct, DateTime? scheduledAtUtc = null, Guid? assignedCounterId = null, Guid? appointmentId = null)
    {
        ArgumentNullException.ThrowIfNull(site);
        ArgumentNullException.ThrowIfNull(service);
        if (!site.IsActive || !service.IsActive)
        {
            throw new QueueRuleException("The service is not available.", QueueErrorCodes.ServiceClosed);
        }

        DateTime now = UtcNow;
        DateOnly day = QueueClock.LocalDay(now, site.TimeZoneId);
        QueueSettings settings = await GetSettingsAsync(site.TenantId, ct).ConfigureAwait(false);

        int attempt = 0;
        while (true)
        {
            attempt++;
            int last = await db.Tickets
                .Where(t => t.IssuedServiceId == service.Id && t.Day == day)
                .MaxAsync(t => (int?)t.Sequence, ct).ConfigureAwait(false) ?? 0;

            var ticket = Ticket.Issue(site.TenantId, site.Id, service, day, last + 1, priority, source, now,
                visitorUserId, scheduledAtUtc, settings.BookingGraceMinutes, assignedCounterId, appointmentId);
            db.Tickets.Add(ticket);
            try
            {
                await db.SaveChangesAsync(ct).ConfigureAwait(false);
                await notifier.ChangedAsync(site.TenantId, site.Id, visitorUserId, ct).ConfigureAwait(false);
                return ticket;
            }
            catch (DbUpdateException ex) when (IsUniqueViolation(ex) && attempt < MaxSaveAttempts)
            {
                db.Entry(ticket).State = EntityState.Detached;
            }
        }
    }

    // ─── Ordering & position ────────────────────────────────────────────

    /// <summary>
    /// Waiting tickets of the services in call order. With <paramref name="counterId"/>: only what that
    /// counter may call (tickets of appointments booked with another room are left out).
    /// </summary>
    public async Task<List<Ticket>> WaitingAsync(Guid siteId, IReadOnlyCollection<Guid> serviceIds, int boostMinutes, CancellationToken ct,
        Guid? counterId = null)
    {
        ArgumentNullException.ThrowIfNull(serviceIds);
        if (serviceIds.Count == 0) return [];
        IQueryable<Ticket> query = db.Tickets
            .Where(t => t.SiteId == siteId && t.Status == TicketStatus.Waiting && serviceIds.Contains(t.ServiceId));
        if (counterId is Guid counter)
        {
            query = query.Where(t => t.AssignedCounterId == null || t.AssignedCounterId == counter);
        }
        List<Ticket> waiting = await query.ToListAsync(ct).ConfigureAwait(false);
        return QueueOrdering.Order(waiting, boostMinutes);
    }

    public async Task<int> OpenCountersForAsync(Guid siteId, Guid serviceId, CancellationToken ct) =>
        await db.Counters.CountAsync(c => c.SiteId == siteId && c.IsActive && c.IsOpen && c.Services.Any(s => s.ServiceId == serviceId), ct)
            .ConfigureAwait(false);

    public async Task<TicketPositionDto?> PositionAsync(Ticket ticket, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(ticket);
        if (ticket.Status != TicketStatus.Waiting) return null;
        QueueSettings settings = await GetSettingsAsync(ticket.TenantId, ct).ConfigureAwait(false);
        List<Ticket> queue = await WaitingAsync(ticket.SiteId, [ticket.ServiceId], settings.PriorityBoostMinutes, ct, ticket.AssignedCounterId).ConfigureAwait(false);
        // An appointment ticket: only its room calls it, so the people ahead are the ones that room calls first.
        int ahead = Math.Max(0, queue.FindIndex(t => t.Id == ticket.Id));
        int average = await db.Services.Where(s => s.Id == ticket.ServiceId).Select(s => s.AverageMinutes).FirstAsync(ct).ConfigureAwait(false);
        int open = ticket.AssignedCounterId is null ? await OpenCountersForAsync(ticket.SiteId, ticket.ServiceId, ct).ConfigureAwait(false) : 1;
        return QueueOrdering.Position(ahead, average, open);
    }

    // ─── Calls ──────────────────────────────────────────────────────────

    public async Task<Ticket?> CurrentAtCounterAsync(Guid counterId, CancellationToken ct) =>
        await db.Tickets
            .Where(t => t.CounterId == counterId && (t.Status == TicketStatus.Called || t.Status == TicketStatus.Serving))
            .OrderByDescending(t => t.CalledAtUtc)
            .FirstOrDefaultAsync(ct).ConfigureAwait(false);

    /// <summary>
    /// Calls the best waiting ticket of the counter's services. Two counters calling at once: the one
    /// whose save loses the row-version race moves on to the next ticket.
    /// </summary>
    public async Task<Ticket?> CallNextAsync(string tenantId, Guid counterId, Guid? operatorUserId, CancellationToken ct)
    {
        int attempt = 0;
        while (true)
        {
            attempt++;
            Counter counter = await RequireCallableCounterAsync(tenantId, counterId, ct).ConfigureAwait(false);
            QueueSettings settings = await GetSettingsAsync(tenantId, ct).ConfigureAwait(false);
            List<Ticket> queue = await WaitingAsync(counter.SiteId, counter.ServiceIds, settings.PriorityBoostMinutes, ct, counter.Id).ConfigureAwait(false);
            Ticket? next = queue.FirstOrDefault();
            if (next is null) return null;

            next.Call(counter.Id, operatorUserId, UtcNow);
            try
            {
                await SaveCallAsync(next, counter, ct).ConfigureAwait(false);
                return next;
            }
            catch (DbUpdateConcurrencyException) when (attempt < MaxSaveAttempts)
            {
                db.ChangeTracker.Clear();
            }
        }
    }

    /// <summary>
    /// The doctor's single gesture: opens the counter if it is closed, closes the visitor at the counter
    /// (called or being served) as served, then calls the next one. Called is null when nobody waits.
    /// </summary>
    public async Task<(Ticket? Completed, Ticket? Called)> CallNextAtCounterAsync(string tenantId, Guid counterId, Guid? operatorUserId, CancellationToken ct)
    {
        Counter counter = await RequireCounterAsync(tenantId, counterId, ct).ConfigureAwait(false);
        if (!counter.IsActive)
        {
            throw new QueueRuleException($"{counter.Name} is not active.", QueueErrorCodes.CounterClosed);
        }
        bool opened = !counter.IsOpen;
        if (opened) counter.Open();
        Ticket? current = await CurrentAtCounterAsync(counter.Id, ct).ConfigureAwait(false);
        if (current is not null)
        {
            current.Complete(UtcNow);
            await SaveAsync(current, ct).ConfigureAwait(false);
        }
        else if (opened)
        {
            await db.SaveChangesAsync(ct).ConfigureAwait(false);
            await notifier.ChangedAsync(counter.TenantId, counter.SiteId, null, ct).ConfigureAwait(false);
        }
        Ticket? next = await CallNextAsync(tenantId, counterId, operatorUserId, ct).ConfigureAwait(false);
        return (current, next);
    }

    /// <summary>Calls the visitor at the counter again (board and voice); null when nobody is called there.</summary>
    public async Task<Ticket?> RecallAtCounterAsync(string tenantId, Guid counterId, CancellationToken ct)
    {
        Counter counter = await RequireCounterAsync(tenantId, counterId, ct).ConfigureAwait(false);
        Ticket? current = await CurrentAtCounterAsync(counter.Id, ct).ConfigureAwait(false);
        if (current is null || current.Status != TicketStatus.Called) return null;
        return await RecallAsync(current, ct).ConfigureAwait(false);
    }

    public async Task<Ticket> CallSpecificAsync(string tenantId, Guid ticketId, Guid counterId, Guid? operatorUserId, CancellationToken ct)
    {
        Counter counter = await RequireCallableCounterAsync(tenantId, counterId, ct).ConfigureAwait(false);
        Ticket ticket = await RequireTicketAsync(tenantId, ticketId, ct).ConfigureAwait(false);
        if (ticket.SiteId != counter.SiteId || !counter.ServiceIds.Contains(ticket.ServiceId) || !ticket.CallableBy(counter.Id))
        {
            throw new QueueRuleException($"{counter.Name} does not serve ticket {ticket.Number}.");
        }
        ticket.Call(counter.Id, operatorUserId, UtcNow);
        try
        {
            await SaveCallAsync(ticket, counter, ct).ConfigureAwait(false);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new QueueRuleException($"Ticket {ticket.Number} was just called by another counter.");
        }
        return ticket;
    }

    public async Task<Ticket> RecallAsync(Ticket ticket, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(ticket);
        ticket.Recall(UtcNow);
        Counter counter = await db.Counters.AsNoTracking().FirstAsync(c => c.Id == ticket.CounterId, ct).ConfigureAwait(false);
        await SaveCallAsync(ticket, counter, ct).ConfigureAwait(false);
        return ticket;
    }

    private async Task<Counter> RequireCallableCounterAsync(string tenantId, Guid counterId, CancellationToken ct)
    {
        Counter counter = await RequireCounterAsync(tenantId, counterId, ct).ConfigureAwait(false);
        if (!counter.IsActive || !counter.IsOpen)
        {
            throw new QueueRuleException($"{counter.Name} is closed: open it first.", QueueErrorCodes.CounterClosed);
        }
        Ticket? current = await CurrentAtCounterAsync(counter.Id, ct).ConfigureAwait(false);
        if (current is not null)
        {
            throw new QueueRuleException(
                $"{counter.Name} already has ticket {current.Number}: close it before calling another.", QueueErrorCodes.CounterBusy);
        }
        return counter;
    }

    private async Task SaveCallAsync(Ticket ticket, Counter counter, CancellationToken ct)
    {
        try
        {
            await db.SaveChangesAsync(ct).ConfigureAwait(false);
        }
        catch (DbUpdateException ex) when (ex is not DbUpdateConcurrencyException && IsUniqueViolation(ex))
        {
            // UX_Tickets_ActivePerCounter: the same counter called from two screens at once.
            throw new QueueRuleException($"{counter.Name} already has a ticket.", QueueErrorCodes.CounterBusy);
        }
        await notifier.CalledAsync(ticket, counter, ct).ConfigureAwait(false);
    }

    /// <summary>Saves a ticket change that is not a call and tells everyone who cares.</summary>
    public async Task SaveAsync(Ticket ticket, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(ticket);
        try
        {
            await db.SaveChangesAsync(ct).ConfigureAwait(false);
        }
        catch (DbUpdateConcurrencyException)
        {
            throw new QueueRuleException($"Ticket {ticket.Number} was changed meanwhile: reload and retry.");
        }
        await notifier.ChangedAsync(ticket.TenantId, ticket.SiteId, ticket.VisitorUserId, ct).ConfigureAwait(false);
    }

    public Task SaveChangesAsync(CancellationToken ct) => db.SaveChangesAsync(ct);

    public async Task<Dictionary<Guid, string>> ServiceCodesAsync(Guid siteId, CancellationToken ct) =>
        await db.Services.AsNoTracking().Where(s => s.SiteId == siteId)
            .ToDictionaryAsync(s => s.Id, s => s.Code, ct).ConfigureAwait(false);

    /// <summary>
    /// Services a visitor (or a kiosk) sees for a site: waiting count, open now (site local time).
    /// <paramref name="only"/> empty = all the active services of the site.
    /// </summary>
    public async Task<List<VisitorServiceDto>> VisitorServicesAsync(Site site, IReadOnlyCollection<Guid> only, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(site);
        ArgumentNullException.ThrowIfNull(only);
        List<QueueService> services = await db.Services.AsNoTracking()
            .Where(s => s.SiteId == site.Id && s.IsActive)
            .OrderBy(s => s.SortOrder).ThenBy(s => s.Code)
            .ToListAsync(ct).ConfigureAwait(false);
        if (only.Count > 0) services = services.Where(s => only.Contains(s.Id)).ToList();
        var waiting = await db.Tickets.AsNoTracking()
            .Where(t => t.SiteId == site.Id && t.Status == TicketStatus.Waiting)
            .GroupBy(t => t.ServiceId)
            .Select(g => new { ServiceId = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.ServiceId, x => x.Count, ct).ConfigureAwait(false);
        DateTime local = QueueClock.ToLocal(UtcNow, site.TimeZoneId);
        return services.Select(s => new VisitorServiceDto(s.Id, s.Code, s.Name, s.Description,
            waiting.GetValueOrDefault(s.Id), site.IsActive && s.IsOpenAt(local), s.AllowRemote)).ToList();
    }

    /// <summary>The service issues tickets right now (site local time); 409 otherwise.</summary>
    public void EnsureOpenNow(Site site, QueueService service)
    {
        ArgumentNullException.ThrowIfNull(site);
        ArgumentNullException.ThrowIfNull(service);
        if (!site.IsActive || !service.IsActive || !service.IsOpenAt(QueueClock.ToLocal(UtcNow, site.TimeZoneId)))
        {
            throw new QueueRuleException($"{service.Name} is not issuing tickets now.", QueueErrorCodes.ServiceClosed);
        }
    }

    // ─── Views ──────────────────────────────────────────────────────────

    public async Task<PublicTicketDto> ToPublicAsync(Ticket ticket, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(ticket);
        string siteName = await db.Sites.Where(s => s.Id == ticket.SiteId).Select(s => s.Name).FirstAsync(ct).ConfigureAwait(false);
        string serviceName = await db.Services.Where(s => s.Id == ticket.ServiceId).Select(s => s.Name).FirstAsync(ct).ConfigureAwait(false);
        var counter = ticket.CounterId is Guid cid
            ? await db.Counters.AsNoTracking().Where(c => c.Id == cid).Select(c => new { c.Name, c.Kind }).FirstOrDefaultAsync(ct).ConfigureAwait(false)
            : null;
        TicketPositionDto? position = await PositionAsync(ticket, ct).ConfigureAwait(false);
        return new PublicTicketDto(ticket.Id, ticket.Number, ticket.SiteId, siteName, serviceName, ticket.Status, ticket.Priority,
            ticket.IssuedAtUtc, ticket.CalledAtUtc, counter?.Name, counter?.Kind, position);
    }

    public async Task<StaffTicketDto> ToStaffAsync(Ticket ticket, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(ticket);
        string code = await db.Services.Where(s => s.Id == ticket.ServiceId).Select(s => s.Code).FirstAsync(ct).ConfigureAwait(false);
        return ticket.ToStaffDto(code, await VisitorCardsAsync(ticket.TenantId, [ticket], ct).ConfigureAwait(false));
    }

    /// <summary>Name and phone of the app users among the tickets, as the company sees them (since their first ticket).</summary>
    public Task<IReadOnlyDictionary<Guid, VisitorCardDto>> VisitorCardsAsync(string companyId, IEnumerable<Ticket> tickets, CancellationToken ct) =>
        VisitorCardsForAsync(companyId, tickets.Where(t => t.VisitorUserId is not null).Select(t => t.VisitorUserId!.Value), ct);

    public async Task<IReadOnlyDictionary<Guid, VisitorCardDto>> VisitorCardsForAsync(string companyId, IEnumerable<Guid> visitorUserIds, CancellationToken ct)
    {
        List<Guid> ids = visitorUserIds.Distinct().ToList();
        if (ids.Count == 0) return new Dictionary<Guid, VisitorCardDto>();
        return await mediator.Send(new GetCompanyVisitorCardsQuery(companyId, ids), ct).ConfigureAwait(false);
    }

    /// <summary>From now on the company sees the visitor (409 visitors.profile.required without a profile).</summary>
    public async Task LinkVisitorAsync(string companyId, Guid visitorUserId, CancellationToken ct) =>
        await mediator.Send(new LinkVisitorToCompanyCommand(visitorUserId, companyId), ct).ConfigureAwait(false);

    /// <summary>What a board shows: who is called where, the last calls, how many wait per service.</summary>
    public async Task<BoardStateDto> BoardStateAsync(Device device, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(device);
        Guid siteId = device.SiteId ?? throw new QueueRuleException("The device is not paired.");
        Site site = await db.Sites.AsNoTracking().FirstAsync(s => s.Id == siteId, ct).ConfigureAwait(false);
        DateOnly today = QueueClock.LocalDay(UtcNow, site.TimeZoneId);

        List<Counter> counters = await db.Counters.AsNoTracking()
            .Where(c => c.SiteId == siteId && c.IsActive)
            .ToListAsync(ct).ConfigureAwait(false);
        if (device.CounterIds.Count > 0)
        {
            counters = counters.Where(c => device.CounterIds.Contains(c.Id)).ToList();
        }
        Dictionary<Guid, Counter> byId = counters.ToDictionary(c => c.Id);
        List<Guid> counterIds = byId.Keys.ToList();

        List<Ticket> called = await db.Tickets.AsNoTracking()
            .Where(t => t.SiteId == siteId && t.Day == today && t.CalledAtUtc != null && t.CounterId != null && counterIds.Contains(t.CounterId.Value))
            .OrderByDescending(t => t.CalledAtUtc)
            .Take(50)
            .ToListAsync(ct).ConfigureAwait(false);

        BoardCallDto Call(Ticket t)
        {
            Counter c = byId[t.CounterId!.Value];
            return new BoardCallDto(t.Id, t.Number, c.Id, c.Name, c.Kind, t.CalledAtUtc!.Value, t.RecallCount);
        }

        var current = called
            .Where(t => t.Status is TicketStatus.Called or TicketStatus.Serving)
            .OrderBy(t => byId[t.CounterId!.Value].SortOrder).ThenBy(t => byId[t.CounterId!.Value].Name)
            .Select(Call).ToList();
        var recent = called.Take(10).Select(Call).ToList();

        List<QueueService> services = await db.Services.AsNoTracking()
            .Where(s => s.SiteId == siteId && s.IsActive)
            .OrderBy(s => s.SortOrder).ThenBy(s => s.Code)
            .ToListAsync(ct).ConfigureAwait(false);
        if (device.ServiceIds.Count > 0)
        {
            services = services.Where(s => device.ServiceIds.Contains(s.Id)).ToList();
        }
        var waitingCounts = await db.Tickets.AsNoTracking()
            .Where(t => t.SiteId == siteId && t.Status == TicketStatus.Waiting)
            .GroupBy(t => t.ServiceId)
            .Select(g => new { ServiceId = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.ServiceId, x => x.Count, ct).ConfigureAwait(false);

        return new BoardStateDto(site.Id, site.Name, device.Name ?? string.Empty, current, recent,
            services.Select(s => new BoardServiceDto(s.Id, s.Code, s.Name, waitingCounts.GetValueOrDefault(s.Id))).ToList(),
            device.Settings, UtcNow, QueueClock.UtcOffsetMinutes(UtcNow, site.TimeZoneId));
    }

    internal static bool IsUniqueViolation(DbUpdateException ex) =>
        ex.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation };
}
