namespace FSH.Modules.Queues.Contracts.Dtos;

public sealed record AppointmentTypeDto(
    Guid Id,
    Guid SiteId,
    Guid ServiceId,
    string Name,
    string? Description,
    int DurationMinutes,
    bool BookableByVisitors,
    bool IsActive,
    int SortOrder);

/// <summary>On this day, from Start to End (site local time), the room takes appointments of these types.</summary>
public sealed record AgendaWindowDto(DayOfWeek Day, TimeOnly Start, TimeOnly End, IReadOnlyList<Guid> TypeIds);

public sealed record AgendaBlockDto(Guid Id, DateTime StartUtc, DateTime EndUtc, string? Reason);

public sealed record CounterAgendaDto(Guid CounterId, IReadOnlyList<AgendaWindowDto> Windows, IReadOnlyList<AgendaBlockDto> Blocks);

/// <summary>A free slot: in this room, at this time.</summary>
public sealed record AppointmentSlotDto(Guid CounterId, string CounterName, CounterKind CounterKind, DateTime StartUtc, DateTime EndUtc);

/// <summary>An appointment as the staff sees it (name and phone of the visitor or of the guest).</summary>
public sealed record StaffAppointmentDto(
    Guid Id,
    string Code,
    Guid SiteId,
    Guid ServiceId,
    Guid TypeId,
    string TypeName,
    Guid CounterId,
    string CounterName,
    DateTime StartUtc,
    DateTime EndUtc,
    AppointmentStatus Status,
    Guid? VisitorUserId,
    string? PersonName,
    string? PersonPhone,
    string? Notes,
    bool BookedByStaff,
    Guid? TicketId,
    string? TicketNumber);

/// <summary>An appointment in the visitor app: where, when, what to do (cancel, check in).</summary>
public sealed record MyAppointmentDto(
    Guid Id,
    string Code,
    string CompanyId,
    string CompanyName,
    Guid SiteId,
    string SiteName,
    string? SiteAddress,
    string ServiceName,
    string TypeName,
    string CounterName,
    CounterKind CounterKind,
    DateTime StartUtc,
    DateTime EndUtc,
    AppointmentStatus Status,
    DateTime CancelableUntilUtc,
    DateTime CheckInFromUtc,
    Guid? TicketId);
