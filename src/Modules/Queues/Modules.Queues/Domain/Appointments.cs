using System.Security.Cryptography;
using FSH.Framework.Core.Domain;
using FSH.Modules.Queues.Contracts.Dtos;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A kind of visit of a service (Visita cardiologica 30', Controllo 15'…): its duration sets the
/// slot length. Visitors book from the app only the types marked bookable; the staff books any.
/// </summary>
public sealed class AppointmentType : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxNameLength = 80;
    public const int MaxDescriptionLength = 300;
    public const int MinDuration = 5;
    public const int MaxDuration = 240;

    public string TenantId { get; private set; } = default!;
    public Guid SiteId { get; private set; }
    public Guid ServiceId { get; private set; }
    public string Name { get; private set; } = default!;
    public string? Description { get; private set; }
    public int DurationMinutes { get; private set; }
    public bool BookableByVisitors { get; private set; }
    public bool IsActive { get; private set; }
    public int SortOrder { get; private set; }

    private AppointmentType() { }

    public static AppointmentType Create(QueueService service, string name, string? description, int durationMinutes,
        bool bookableByVisitors, int sortOrder)
    {
        ArgumentNullException.ThrowIfNull(service);
        var type = new AppointmentType { Id = Guid.CreateVersion7(), TenantId = service.TenantId, SiteId = service.SiteId, ServiceId = service.Id };
        type.Update(name, description, durationMinutes, bookableByVisitors, sortOrder, true);
        return type;
    }

    public void Update(string name, string? description, int durationMinutes, bool bookableByVisitors, int sortOrder, bool isActive)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (durationMinutes is < MinDuration or > MaxDuration)
        {
            throw new QueueRuleException($"The duration must be between {MinDuration} and {MaxDuration} minutes.");
        }
        Name = name.Trim();
        Description = string.IsNullOrWhiteSpace(description) ? null : description.Trim();
        DurationMinutes = durationMinutes;
        BookableByVisitors = bookableByVisitors;
        SortOrder = sortOrder;
        IsActive = isActive;
    }
}

/// <summary>
/// Weekly agenda of a room (or desk): on this day, from Start to End (site local time), it takes
/// appointments of these types. Slots start at Start and step by the type's duration.
/// </summary>
public sealed class AgendaWindow : IGlobalEntity
{
    public Guid Id { get; private set; }
    public string TenantId { get; private set; } = default!;
    public Guid CounterId { get; private set; }
    public DayOfWeek Day { get; private set; }
    public TimeOnly Start { get; private set; }
    public TimeOnly End { get; private set; }
    public List<Guid> TypeIds { get; private set; } = [];

    private AgendaWindow() { }

    public static AgendaWindow Create(string tenantId, Guid counterId, DayOfWeek day, TimeOnly start, TimeOnly end, IEnumerable<Guid> typeIds)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        ArgumentNullException.ThrowIfNull(typeIds);
        if (end <= start) throw new QueueRuleException("An agenda window must end after it starts (no windows past midnight).");
        List<Guid> types = typeIds.Distinct().ToList();
        if (types.Count == 0) throw new QueueRuleException("An agenda window needs at least one appointment type.");
        return new AgendaWindow { Id = Guid.CreateVersion7(), TenantId = tenantId, CounterId = counterId, Day = day, Start = start, End = end, TypeIds = types };
    }

    /// <summary>Windows of the same day may not overlap (one doctor, one room).</summary>
    public static void EnsureNoOverlap(IEnumerable<AgendaWindow> windows)
    {
        ArgumentNullException.ThrowIfNull(windows);
        List<AgendaWindow> list = windows.OrderBy(w => w.Day).ThenBy(w => w.Start).ToList();
        for (int i = 1; i < list.Count; i++)
        {
            if (list[i].Day == list[i - 1].Day && list[i].Start < list[i - 1].End)
            {
                throw new QueueRuleException($"Overlapping agenda windows on {list[i].Day}.");
            }
        }
    }
}

/// <summary>The room takes no appointments in this interval (holidays, a meeting, the doctor is away).</summary>
public sealed class AgendaBlock : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxReasonLength = 120;

    public string TenantId { get; private set; } = default!;
    public Guid CounterId { get; private set; }
    public DateTime StartUtc { get; private set; }
    public DateTime EndUtc { get; private set; }
    public string? Reason { get; private set; }

    private AgendaBlock() { }

    public static AgendaBlock Create(string tenantId, Guid counterId, DateTime startUtc, DateTime endUtc, string? reason)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        if (endUtc <= startUtc) throw new QueueRuleException("A block must end after it starts.");
        return new AgendaBlock
        {
            Id = Guid.CreateVersion7(), TenantId = tenantId, CounterId = counterId, StartUtc = startUtc, EndUtc = endUtc,
            Reason = string.IsNullOrWhiteSpace(reason) ? null : reason.Trim(),
        };
    }
}

/// <summary>
/// A booked visit in a room at a time. The visitor (app account) or a guest (name and phone, booked
/// by the staff). The code is what the visitor types at the kiosk to check in; checking in creates
/// the ticket that only this room calls.
/// </summary>
public sealed class Appointment : AggregateRoot<Guid>, IGlobalEntity
{
    public const int CodeLength = 6;
    public const int MaxNameLength = 120;
    public const int MaxPhoneLength = 30;
    public const int MaxNotesLength = 300;
    private const string CodeAlphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

    public string TenantId { get; private set; } = default!;
    public Guid SiteId { get; private set; }
    public Guid ServiceId { get; private set; }
    public Guid TypeId { get; private set; }
    public Guid CounterId { get; private set; }
    public DateTime StartUtc { get; private set; }
    public DateTime EndUtc { get; private set; }
    public AppointmentStatus Status { get; private set; }
    public string Code { get; private set; } = default!;
    /// <summary>Visitor account (visitors tenant); null for a guest booked by the staff.</summary>
    public Guid? VisitorUserId { get; private set; }
    public string? GuestName { get; private set; }
    public string? GuestPhone { get; private set; }
    public string? Notes { get; private set; }
    public bool BookedByStaff { get; private set; }
    public DateTime CreatedAtUtc { get; private set; }
    public DateTime? CheckedInAtUtc { get; private set; }
    public DateTime? CancelledAtUtc { get; private set; }
    public Guid? TicketId { get; private set; }

    private Appointment() { }

    public static Appointment Book(AppointmentType type, Guid counterId, DateTime startUtc, Guid? visitorUserId,
        string? guestName, string? guestPhone, string? notes, bool bookedByStaff, DateTime nowUtc)
    {
        ArgumentNullException.ThrowIfNull(type);
        if (visitorUserId is null && (string.IsNullOrWhiteSpace(guestName) || string.IsNullOrWhiteSpace(guestPhone)))
        {
            throw new QueueRuleException("An appointment needs a visitor or the name and phone of the person.");
        }
        return new Appointment
        {
            Id = Guid.CreateVersion7(),
            TenantId = type.TenantId,
            SiteId = type.SiteId,
            ServiceId = type.ServiceId,
            TypeId = type.Id,
            CounterId = counterId,
            StartUtc = startUtc,
            EndUtc = startUtc.AddMinutes(type.DurationMinutes),
            Status = AppointmentStatus.Booked,
            Code = NewCode(),
            VisitorUserId = visitorUserId,
            GuestName = visitorUserId is null ? guestName?.Trim() : null,
            GuestPhone = visitorUserId is null ? guestPhone?.Trim() : null,
            Notes = string.IsNullOrWhiteSpace(notes) ? null : notes.Trim(),
            BookedByStaff = bookedByStaff,
            CreatedAtUtc = nowUtc,
        };
    }

    public static string NewCode() =>
        new(Enumerable.Range(0, CodeLength).Select(_ => CodeAlphabet[RandomNumberGenerator.GetInt32(CodeAlphabet.Length)]).ToArray());

    public static string NormalizeCode(string code) =>
        (code ?? string.Empty).Replace(" ", string.Empty, StringComparison.Ordinal).Replace("-", string.Empty, StringComparison.Ordinal).ToUpperInvariant();

    public void RegenerateCode() => Code = NewCode();

    /// <summary>Check-in from <paramref name="earlyMinutes"/> before the start until the end of the slot.</summary>
    public bool CanCheckIn(DateTime nowUtc, int earlyMinutes) =>
        Status == AppointmentStatus.Booked && nowUtc >= StartUtc.AddMinutes(-earlyMinutes) && nowUtc < EndUtc;

    /// <summary>Throws the reason (409 with a code) when the visitor cannot check in now.</summary>
    public void EnsureCanCheckIn(DateTime nowUtc, int earlyMinutes)
    {
        if (Status != AppointmentStatus.Booked)
        {
            throw new QueueRuleException($"The appointment is {Status}.", QueueErrorCodes.AppointmentNotBooked);
        }
        if (nowUtc < StartUtc.AddMinutes(-earlyMinutes))
        {
            throw new QueueRuleException($"Check-in opens {earlyMinutes} minutes before the appointment.", QueueErrorCodes.CheckInTooEarly);
        }
        if (nowUtc >= EndUtc)
        {
            throw new QueueRuleException("The appointment time is over: ask at the desk.", QueueErrorCodes.CheckInTooLate);
        }
    }

    public void CheckIn(Guid ticketId, DateTime nowUtc, int earlyMinutes)
    {
        EnsureCanCheckIn(nowUtc, earlyMinutes);
        Status = AppointmentStatus.CheckedIn;
        CheckedInAtUtc = nowUtc;
        TicketId = ticketId;
    }

    /// <summary>Visitors cancel up to <paramref name="minHoursBefore"/> hours before; the staff always (before the start).</summary>
    public void Cancel(DateTime nowUtc, int minHoursBefore)
    {
        if (Status != AppointmentStatus.Booked)
        {
            throw new QueueRuleException($"The appointment is {Status}.", QueueErrorCodes.AppointmentNotBooked);
        }
        if (nowUtc > StartUtc.AddHours(-minHoursBefore))
        {
            throw new QueueRuleException(minHoursBefore > 0
                ? $"Appointments can be cancelled up to {minHoursBefore} hours before: call the facility."
                : "The appointment has already started.", QueueErrorCodes.CancelTooLate);
        }
        Status = AppointmentStatus.Cancelled;
        CancelledAtUtc = nowUtc;
    }

    /// <summary>Slot over and never checked in.</summary>
    public void MarkNoShow()
    {
        if (Status == AppointmentStatus.Booked) Status = AppointmentStatus.NoShow;
    }

    /// <summary>The visitor deleted the account: future visits go, past ones stay anonymous.</summary>
    public void ForgetVisitor(DateTime nowUtc)
    {
        if (Status == AppointmentStatus.Booked && StartUtc > nowUtc)
        {
            Status = AppointmentStatus.Cancelled;
            CancelledAtUtc = nowUtc;
        }
        VisitorUserId = null;
        GuestName = VisitorsDeletedName;
        GuestPhone = null;
    }

    public const string VisitorsDeletedName = "Utente eliminato";

    public bool Overlaps(DateTime startUtc, DateTime endUtc) => StartUtc < endUtc && startUtc < EndUtc;
}

/// <summary>Free slots of a room for a type on a local day. Pure, unit tested.</summary>
public static class AppointmentSlots
{
    public readonly record struct Busy(DateTime StartUtc, DateTime EndUtc);

    /// <summary>
    /// Slots of <paramref name="durationMinutes"/> inside the windows that allow <paramref name="typeId"/>,
    /// starting at each window start; a slot is free when it starts after <paramref name="notBeforeUtc"/>
    /// and overlaps no busy interval (appointments, blocks). Local times that do not exist (DST jump) are skipped.
    /// </summary>
    public static List<(DateTime StartUtc, DateTime EndUtc)> Free(DateOnly day, string timeZoneId, IEnumerable<AgendaWindow> windows,
        Guid typeId, int durationMinutes, IReadOnlyCollection<Busy> busy, DateTime notBeforeUtc)
    {
        ArgumentNullException.ThrowIfNull(windows);
        ArgumentNullException.ThrowIfNull(busy);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(durationMinutes);
        var zone = TimeZoneInfo.FindSystemTimeZoneById(timeZoneId);
        var result = new List<(DateTime, DateTime)>();
        foreach (AgendaWindow window in windows.Where(w => w.Day == day.DayOfWeek && w.TypeIds.Contains(typeId)).OrderBy(w => w.Start))
        {
            DateTime local = day.ToDateTime(window.Start, DateTimeKind.Unspecified);
            DateTime windowEnd = day.ToDateTime(window.End, DateTimeKind.Unspecified);
            while (local.AddMinutes(durationMinutes) <= windowEnd)
            {
                if (!zone.IsInvalidTime(local))
                {
                    DateTime start = TimeZoneInfo.ConvertTimeToUtc(local, zone);
                    DateTime end = start.AddMinutes(durationMinutes);
                    if (start >= notBeforeUtc && !busy.Any(b => b.StartUtc < end && start < b.EndUtc))
                    {
                        result.Add((start, end));
                    }
                }
                local = local.AddMinutes(durationMinutes);
            }
        }
        return result;
    }
}
