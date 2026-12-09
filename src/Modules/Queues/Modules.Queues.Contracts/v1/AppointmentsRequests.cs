using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

// ─── Company staff: types and agendas ──────────────────────────────────

public sealed record ListAppointmentTypesQuery(Guid ServiceId) : IQuery<IReadOnlyList<AppointmentTypeDto>>;

public sealed record CreateAppointmentTypeCommand(
    Guid ServiceId, string Name, string? Description, int DurationMinutes, bool BookableByVisitors, int SortOrder) : ICommand<Guid>;

public sealed record UpdateAppointmentTypeCommand(
    Guid TypeId, string Name, string? Description, int DurationMinutes, bool BookableByVisitors, int SortOrder, bool IsActive) : ICommand<Unit>;

/// <summary>Weekly windows and the blocks from today on.</summary>
public sealed record GetCounterAgendaQuery(Guid CounterId) : IQuery<CounterAgendaDto>;

/// <summary>Replaces the weekly agenda of a room. Appointments already booked stay.</summary>
public sealed record SetCounterAgendaCommand(Guid CounterId, IReadOnlyList<AgendaWindowDto> Windows) : ICommand<Unit>;

/// <summary>No appointments in this interval (site local time). Appointments already booked stay: the staff moves them.</summary>
public sealed record CreateAgendaBlockCommand(Guid CounterId, DateTime StartLocal, DateTime EndLocal, string? Reason) : ICommand<Guid>;

public sealed record DeleteAgendaBlockCommand(Guid BlockId) : ICommand<Unit>;

// ─── Company staff: appointments ───────────────────────────────────────

/// <summary>Appointments of a site on a local day (optionally one room), with name and phone.</summary>
public sealed record ListSiteAppointmentsQuery(Guid SiteId, DateOnly Day, Guid? CounterId) : IQuery<IReadOnlyList<StaffAppointmentDto>>;

/// <summary>Free slots of a type on a local day; every room that does the type, or one.</summary>
public sealed record GetStaffAvailabilityQuery(Guid TypeId, DateOnly Day, Guid? CounterId) : IQuery<IReadOnlyList<AppointmentSlotDto>>;

/// <summary>
/// The staff books for a visitor the company already sees (<c>VisitorUserId</c>) or for a guest
/// (name and phone). Any type, any day ahead.
/// </summary>
public sealed record BookStaffAppointmentCommand(
    Guid TypeId, Guid CounterId, DateTime StartUtc, Guid? VisitorUserId, string? GuestName, string? GuestPhone, string? Notes)
    : ICommand<StaffAppointmentDto>;

public sealed record CancelStaffAppointmentCommand(Guid AppointmentId) : ICommand<Unit>;

// ─── Visitor app ───────────────────────────────────────────────────────

/// <summary>Types visitors may book at a site.</summary>
public sealed record ListBookableTypesQuery(Guid SiteId) : IQuery<IReadOnlyList<AppointmentTypeDto>>;

public sealed record GetMyAvailabilityQuery(Guid TypeId, DateOnly Day) : IQuery<IReadOnlyList<AppointmentSlotDto>>;

public sealed record BookMyAppointmentCommand(Guid TypeId, Guid CounterId, DateTime StartUtc) : ICommand<MyAppointmentDto>;

public sealed record ListMyAppointmentsQuery(bool IncludePast) : IQuery<IReadOnlyList<MyAppointmentDto>>;

public sealed record CancelMyAppointmentCommand(Guid AppointmentId) : ICommand<Unit>;

/// <summary>"I'm here": from the phone, within the site radius; creates the ticket for the room.</summary>
public sealed record CheckInMyAppointmentCommand(Guid AppointmentId, double Latitude, double Longitude) : ICommand<PublicTicketDto>;

// ─── Kiosk ─────────────────────────────────────────────────────────────

/// <summary>Check-in at the kiosk with the appointment code; returns the ticket to print.</summary>
public sealed record CheckInKioskAppointmentCommand(string Token, string Code) : ICommand<PublicTicketDto>;
