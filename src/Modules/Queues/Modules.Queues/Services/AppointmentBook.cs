using FSH.Framework.Core.Exceptions;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Visitors.Contracts.Dtos;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Services;

/// <summary>
/// Agendas and bookings. A slot is bookable only if it is one of the free slots computed from the
/// room's agenda (alignment, windows, blocks, other appointments), checked again under a per-room
/// advisory lock, so two people never get the same slot.
/// </summary>
public sealed class AppointmentBook(QueuesDbContext db, QueueEngine engine, QueuesNotifier notifier, CompanyDirectory companies)
{
    /// <summary>Booked appointments a visitor may hold with one company (no hoarding of slots).</summary>
    public const int MaxBookedPerVisitorAndCompany = 3;

    private const int MaxCodeAttempts = 10;

    public DateTime UtcNow => engine.UtcNow;

    public async Task<AppointmentType> RequireTypeAsync(string tenantId, Guid typeId, CancellationToken ct)
    {
        AppointmentType? type = await db.AppointmentTypes.FirstOrDefaultAsync(t => t.Id == typeId && t.TenantId == tenantId, ct).ConfigureAwait(false);
        return type ?? throw new NotFoundException("Appointment type not found.");
    }

    public async Task<Appointment> RequireAppointmentAsync(string tenantId, Guid appointmentId, CancellationToken ct)
    {
        Appointment? appointment = await db.Appointments.FirstOrDefaultAsync(a => a.Id == appointmentId && a.TenantId == tenantId, ct).ConfigureAwait(false);
        return appointment ?? throw new NotFoundException("Appointment not found.");
    }

    /// <summary>The visitor's own appointment, of any company.</summary>
    public async Task<Appointment> RequireMineAsync(Guid visitorUserId, Guid appointmentId, CancellationToken ct)
    {
        Appointment? appointment = await db.Appointments.FirstOrDefaultAsync(a => a.Id == appointmentId && a.VisitorUserId == visitorUserId, ct).ConfigureAwait(false);
        return appointment ?? throw new NotFoundException("Appointment not found.");
    }

    // ─── Availability ───────────────────────────────────────────────────

    /// <summary>Free slots of the type on the local day, in every active room of the site that does it (or one).</summary>
    public async Task<List<AppointmentSlotDto>> AvailabilityAsync(AppointmentType type, DateOnly day, Guid? counterId, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(type);
        Site site = await engine.RequireSiteAsync(type.TenantId, type.SiteId, ct).ConfigureAwait(false);
        List<Counter> rooms = await db.Counters.AsNoTracking()
            .Where(c => c.SiteId == type.SiteId && c.IsActive && c.Services.Any(s => s.ServiceId == type.ServiceId))
            .OrderBy(c => c.SortOrder).ThenBy(c => c.Name)
            .ToListAsync(ct).ConfigureAwait(false);
        if (counterId is Guid only) rooms = rooms.Where(c => c.Id == only).ToList();

        var slots = new List<AppointmentSlotDto>();
        foreach (Counter room in rooms)
        {
            foreach (var (start, end) in await FreeAsync(site, room.Id, type, day, ct).ConfigureAwait(false))
            {
                slots.Add(new AppointmentSlotDto(room.Id, room.Name, room.Kind, start, end));
            }
        }
        return slots.OrderBy(s => s.StartUtc).ThenBy(s => s.CounterName, StringComparer.Ordinal).ToList();
    }

    private async Task<List<(DateTime StartUtc, DateTime EndUtc)>> FreeAsync(Site site, Guid counterId, AppointmentType type, DateOnly day, CancellationToken ct)
    {
        List<AgendaWindow> windows = await db.AgendaWindows.AsNoTracking()
            .Where(w => w.CounterId == counterId && w.Day == day.DayOfWeek)
            .ToListAsync(ct).ConfigureAwait(false);
        if (!windows.Any(w => w.TypeIds.Contains(type.Id))) return [];

        DateTime from = QueueClock.StartOfDayUtc(day, site.TimeZoneId);
        DateTime to = QueueClock.StartOfDayUtc(day.AddDays(1), site.TimeZoneId);
        var busy = await db.Appointments.AsNoTracking()
            .Where(a => a.CounterId == counterId && a.StartUtc < to && a.EndUtc > from
                && (a.Status == AppointmentStatus.Booked || a.Status == AppointmentStatus.CheckedIn))
            .Select(a => new AppointmentSlots.Busy(a.StartUtc, a.EndUtc))
            .ToListAsync(ct).ConfigureAwait(false);
        busy.AddRange(await db.AgendaBlocks.AsNoTracking()
            .Where(b => b.CounterId == counterId && b.StartUtc < to && b.EndUtc > from)
            .Select(b => new AppointmentSlots.Busy(b.StartUtc, b.EndUtc))
            .ToListAsync(ct).ConfigureAwait(false));
        return AppointmentSlots.Free(day, site.TimeZoneId, windows, type.Id, type.DurationMinutes, busy, UtcNow);
    }

    // ─── Booking ────────────────────────────────────────────────────────

    public sealed record BookingRequest(Guid CounterId, DateTime StartUtc, Guid? VisitorUserId, string? GuestName, string? GuestPhone,
        string? Notes, bool ByStaff);

    public async Task<Appointment> BookAsync(AppointmentType type, BookingRequest request, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(type);
        ArgumentNullException.ThrowIfNull(request);
        if (!type.IsActive) throw new NotFoundException("Appointment type not found.");
        Site site = await engine.RequireSiteAsync(type.TenantId, type.SiteId, ct).ConfigureAwait(false);
        QueueService service = await engine.RequireServiceAsync(type.TenantId, type.ServiceId, ct).ConfigureAwait(false);
        if (!site.IsActive || !service.IsActive)
        {
            throw new QueueRuleException("The service is not available.", QueueErrorCodes.ServiceClosed);
        }
        DateTime startUtc = DateTime.SpecifyKind(request.StartUtc, DateTimeKind.Utc);
        DateOnly day = QueueClock.LocalDay(startUtc, site.TimeZoneId);

        if (!request.ByStaff)
        {
            QueueSettings settings = await engine.GetSettingsAsync(type.TenantId, ct).ConfigureAwait(false);
            DateOnly today = QueueClock.LocalDay(UtcNow, site.TimeZoneId);
            if (day > today.AddDays(settings.MaxBookingDaysAhead))
            {
                throw new QueueRuleException($"Appointments can be booked up to {settings.MaxBookingDaysAhead} days ahead.", QueueErrorCodes.BookingTooFarAhead);
            }
        }

        var strategy = db.Database.CreateExecutionStrategy();
        return await strategy.ExecuteAsync(async () =>
        {
            await using var tx = await db.Database.BeginTransactionAsync(ct).ConfigureAwait(false);
            // One room at a time: the free-slot check and the insert are atomic per room.
            long lockKey = BitConverter.ToInt64(request.CounterId.ToByteArray(), 0);
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({lockKey})", ct).ConfigureAwait(false);

            var free = await FreeAsync(site, request.CounterId, type, day, ct).ConfigureAwait(false);
            if (!free.Any(s => s.StartUtc == startUtc))
            {
                throw new QueueRuleException("This time is no longer available: choose another one.", QueueErrorCodes.SlotTaken);
            }
            if (request.VisitorUserId is Guid visitor)
            {
                await EnsureVisitorCanBookAsync(type.TenantId, visitor, startUtc, startUtc.AddMinutes(type.DurationMinutes), request.ByStaff, ct).ConfigureAwait(false);
            }

            Appointment appointment = Appointment.Book(type, request.CounterId, startUtc, request.VisitorUserId,
                request.GuestName, request.GuestPhone, request.Notes, request.ByStaff, UtcNow);
            int attempt = 0;
            while (await db.Appointments.AnyAsync(a => a.TenantId == type.TenantId && a.Code == appointment.Code && a.Status == AppointmentStatus.Booked, ct).ConfigureAwait(false))
            {
                attempt++;
                if (attempt >= MaxCodeAttempts) throw new InvalidOperationException("Could not generate a free appointment code.");
                appointment.RegenerateCode();
            }
            db.Appointments.Add(appointment);
            await db.SaveChangesAsync(ct).ConfigureAwait(false);
            await tx.CommitAsync(ct).ConfigureAwait(false);
            await notifier.ChangedAsync(type.TenantId, type.SiteId, request.VisitorUserId, ct).ConfigureAwait(false);
            return appointment;
        }).ConfigureAwait(false);
    }

    private async Task EnsureVisitorCanBookAsync(string tenantId, Guid visitor, DateTime startUtc, DateTime endUtc, bool byStaff, CancellationToken ct)
    {
        DateTime now = UtcNow;
        List<Appointment> booked = await db.Appointments.AsNoTracking()
            .Where(a => a.VisitorUserId == visitor && a.Status == AppointmentStatus.Booked && a.EndUtc > now)
            .ToListAsync(ct).ConfigureAwait(false);
        if (booked.Any(a => a.Overlaps(startUtc, endUtc)))
        {
            throw new QueueRuleException("There is already an appointment at this time.", QueueErrorCodes.SlotTaken);
        }
        if (!byStaff && booked.Count(a => a.TenantId == tenantId) >= MaxBookedPerVisitorAndCompany)
        {
            throw new QueueRuleException($"At most {MaxBookedPerVisitorAndCompany} appointments booked with the same facility.", QueueErrorCodes.BookingLimit);
        }
    }

    public async Task CancelAsync(Appointment appointment, int minHoursBefore, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(appointment);
        appointment.Cancel(UtcNow, minHoursBefore);
        await db.SaveChangesAsync(ct).ConfigureAwait(false);
        await notifier.ChangedAsync(appointment.TenantId, appointment.SiteId, appointment.VisitorUserId, ct).ConfigureAwait(false);
    }

    // ─── Check-in ───────────────────────────────────────────────────────

    /// <summary>
    /// The visitor is here: a ticket of the appointment's service that only its room calls, ordered by
    /// the appointment time (on time keeps the slot, late beyond the grace counts as a walk-in).
    /// </summary>
    public async Task<Ticket> CheckInAsync(Appointment appointment, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(appointment);
        QueueSettings settings = await engine.GetSettingsAsync(appointment.TenantId, ct).ConfigureAwait(false);
        appointment.EnsureCanCheckIn(UtcNow, settings.CheckInEarlyMinutes);
        Site site = await engine.RequireSiteAsync(appointment.TenantId, appointment.SiteId, ct).ConfigureAwait(false);
        QueueService service = await engine.RequireServiceAsync(appointment.TenantId, appointment.ServiceId, ct).ConfigureAwait(false);
        Ticket ticket;
        try
        {
            ticket = await engine.IssueAsync(site, service, TicketPriority.Normal, TicketSource.Appointment, appointment.VisitorUserId, ct,
                appointment.StartUtc, appointment.CounterId, appointment.Id).ConfigureAwait(false);
        }
        catch (DbUpdateException ex) when (QueueEngine.IsUniqueViolation(ex))
        {
            // Kiosk and app at the same moment: the other one created the ticket.
            throw new QueueRuleException("The appointment is already checked in.", QueueErrorCodes.AppointmentNotBooked);
        }
        appointment.CheckIn(ticket.Id, UtcNow, settings.CheckInEarlyMinutes);
        await db.SaveChangesAsync(ct).ConfigureAwait(false);
        return ticket;
    }

    // ─── Views ──────────────────────────────────────────────────────────

    public async Task<List<StaffAppointmentDto>> ToStaffAsync(string companyId, IReadOnlyCollection<Appointment> appointments, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(appointments);
        if (appointments.Count == 0) return [];
        List<Guid> typeIds = appointments.Select(a => a.TypeId).Distinct().ToList();
        List<Guid> counterIds = appointments.Select(a => a.CounterId).Distinct().ToList();
        List<Guid> ticketIds = appointments.Where(a => a.TicketId != null).Select(a => a.TicketId!.Value).ToList();
        Dictionary<Guid, string> types = await db.AppointmentTypes.AsNoTracking().Where(t => typeIds.Contains(t.Id))
            .ToDictionaryAsync(t => t.Id, t => t.Name, ct).ConfigureAwait(false);
        Dictionary<Guid, string> counters = await db.Counters.AsNoTracking().Where(c => counterIds.Contains(c.Id))
            .ToDictionaryAsync(c => c.Id, c => c.Name, ct).ConfigureAwait(false);
        Dictionary<Guid, string> tickets = await db.Tickets.AsNoTracking().Where(t => ticketIds.Contains(t.Id))
            .ToDictionaryAsync(t => t.Id, t => t.Number, ct).ConfigureAwait(false);
        IReadOnlyDictionary<Guid, VisitorCardDto> cards = await engine.VisitorCardsForAsync(companyId,
            appointments.Where(a => a.VisitorUserId != null).Select(a => a.VisitorUserId!.Value), ct).ConfigureAwait(false);

        return appointments.OrderBy(a => a.StartUtc).Select(a =>
        {
            VisitorCardDto? card = a.VisitorUserId is { } id ? cards.GetValueOrDefault(id) : null;
            return new StaffAppointmentDto(a.Id, a.Code, a.SiteId, a.ServiceId, a.TypeId, types.GetValueOrDefault(a.TypeId, "?"),
                a.CounterId, counters.GetValueOrDefault(a.CounterId, "?"), a.StartUtc, a.EndUtc, a.Status, a.VisitorUserId,
                card is null ? a.GuestName : $"{card.FirstName} {card.LastName}", card?.Phone ?? a.GuestPhone, a.Notes, a.BookedByStaff,
                a.TicketId, a.TicketId is { } t ? tickets.GetValueOrDefault(t) : null);
        }).ToList();
    }

    public async Task<List<MyAppointmentDto>> ToMineAsync(IReadOnlyCollection<Appointment> appointments, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(appointments);
        if (appointments.Count == 0) return [];
        List<Guid> typeIds = appointments.Select(a => a.TypeId).Distinct().ToList();
        List<Guid> counterIds = appointments.Select(a => a.CounterId).Distinct().ToList();
        List<Guid> siteIds = appointments.Select(a => a.SiteId).Distinct().ToList();
        List<Guid> serviceIds = appointments.Select(a => a.ServiceId).Distinct().ToList();
        List<string> tenants = appointments.Select(a => a.TenantId).Distinct().ToList();
        Dictionary<Guid, string> types = await db.AppointmentTypes.AsNoTracking().Where(t => typeIds.Contains(t.Id))
            .ToDictionaryAsync(t => t.Id, t => t.Name, ct).ConfigureAwait(false);
        Dictionary<Guid, Counter> counters = await db.Counters.AsNoTracking().Where(c => counterIds.Contains(c.Id))
            .ToDictionaryAsync(c => c.Id, ct).ConfigureAwait(false);
        Dictionary<Guid, Site> sites = await db.Sites.AsNoTracking().Where(s => siteIds.Contains(s.Id))
            .ToDictionaryAsync(s => s.Id, ct).ConfigureAwait(false);
        Dictionary<Guid, string> services = await db.Services.AsNoTracking().Where(s => serviceIds.Contains(s.Id))
            .ToDictionaryAsync(s => s.Id, s => s.Name, ct).ConfigureAwait(false);
        Dictionary<string, QueueSettings> settings = await db.Settings.AsNoTracking().Where(s => tenants.Contains(s.TenantId))
            .ToDictionaryAsync(s => s.TenantId, ct).ConfigureAwait(false);
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);

        return appointments.OrderBy(a => a.StartUtc).Select(a =>
        {
            QueueSettings rules = settings.GetValueOrDefault(a.TenantId) ?? QueueSettings.CreateDefault(a.TenantId);
            Site? site = sites.GetValueOrDefault(a.SiteId);
            Counter? counter = counters.GetValueOrDefault(a.CounterId);
            return new MyAppointmentDto(a.Id, a.Code, a.TenantId, names.GetValueOrDefault(a.TenantId, a.TenantId), a.SiteId,
                site?.Name ?? "?", site?.Address, services.GetValueOrDefault(a.ServiceId, "?"), types.GetValueOrDefault(a.TypeId, "?"),
                counter?.Name ?? "?", counter?.Kind ?? CounterKind.Room, a.StartUtc, a.EndUtc, a.Status,
                a.StartUtc.AddHours(-rules.CancelHoursBefore), a.StartUtc.AddMinutes(-rules.CheckInEarlyMinutes), a.TicketId);
        }).ToList();
    }
}
