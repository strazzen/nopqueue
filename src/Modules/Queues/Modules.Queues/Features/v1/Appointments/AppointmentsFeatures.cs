using FluentValidation;
using FSH.Framework.Core.Exceptions;
using FSH.Framework.Shared.Identity.Authorization;
using FSH.Modules.Queues.Contracts.Authorization;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Contracts.v1;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Services;
using FSH.Modules.Visitors.Contracts.Dtos;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Appointments;

// ─── Staff ─────────────────────────────────────────────────────────────

public sealed class ListSiteAppointmentsQueryHandler(QueuesDbContext db, QueueEngine engine, AppointmentBook book, QueuesAccess access)
    : IQueryHandler<ListSiteAppointmentsQuery, IReadOnlyList<StaffAppointmentDto>>
{
    public async ValueTask<IReadOnlyList<StaffAppointmentDto>> Handle(ListSiteAppointmentsQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        string company = access.RequireCompanyId();
        Site site = await engine.RequireSiteAsync(company, query.SiteId, cancellationToken).ConfigureAwait(false);
        DateTime from = QueueClock.StartOfDayUtc(query.Day, site.TimeZoneId);
        DateTime to = QueueClock.StartOfDayUtc(query.Day.AddDays(1), site.TimeZoneId);
        IQueryable<Appointment> rows = db.Appointments.AsNoTracking()
            .Where(a => a.SiteId == site.Id && a.StartUtc >= from && a.StartUtc < to);
        if (query.CounterId is Guid counter) rows = rows.Where(a => a.CounterId == counter);
        List<Appointment> list = await rows.ToListAsync(cancellationToken).ConfigureAwait(false);
        return await book.ToStaffAsync(company, list, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class GetStaffAvailabilityQueryHandler(AppointmentBook book, QueuesAccess access)
    : IQueryHandler<GetStaffAvailabilityQuery, IReadOnlyList<AppointmentSlotDto>>
{
    public async ValueTask<IReadOnlyList<AppointmentSlotDto>> Handle(GetStaffAvailabilityQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        AppointmentType type = await book.RequireTypeAsync(access.RequireCompanyId(), query.TypeId, cancellationToken).ConfigureAwait(false);
        return await book.AvailabilityAsync(type, query.Day, query.CounterId, cancellationToken).ConfigureAwait(false);
    }
}

/// <summary>For a visitor the company already sees (it gets a new contact), or for a guest.</summary>
public sealed class BookStaffAppointmentCommandHandler(AppointmentBook book, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<BookStaffAppointmentCommand, StaffAppointmentDto>
{
    public async ValueTask<StaffAppointmentDto> Handle(BookStaffAppointmentCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        AppointmentType type = await book.RequireTypeAsync(company, command.TypeId, cancellationToken).ConfigureAwait(false);
        if (command.VisitorUserId is Guid visitor)
        {
            IReadOnlyDictionary<Guid, VisitorCardDto> cards = await engine.VisitorCardsForAsync(company, [visitor], cancellationToken).ConfigureAwait(false);
            if (!cards.ContainsKey(visitor)) throw new NotFoundException("Visitor not found.");
        }
        Appointment appointment = await book.BookAsync(type,
            new AppointmentBook.BookingRequest(command.CounterId, command.StartUtc, command.VisitorUserId, command.GuestName, command.GuestPhone, command.Notes, ByStaff: true),
            cancellationToken).ConfigureAwait(false);
        if (command.VisitorUserId is Guid seen)
        {
            await engine.LinkVisitorAsync(company, seen, cancellationToken).ConfigureAwait(false);
        }
        return (await book.ToStaffAsync(company, [appointment], cancellationToken).ConfigureAwait(false))[0];
    }
}

public sealed class CancelStaffAppointmentCommandHandler(AppointmentBook book, QueuesAccess access) : ICommandHandler<CancelStaffAppointmentCommand, Unit>
{
    public async ValueTask<Unit> Handle(CancelStaffAppointmentCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Appointment appointment = await book.RequireAppointmentAsync(access.RequireCompanyId(), command.AppointmentId, cancellationToken).ConfigureAwait(false);
        await book.CancelAsync(appointment, 0, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

// ─── Visitor app ───────────────────────────────────────────────────────

public sealed class ListBookableTypesQueryHandler(QueuesDbContext db, CompanyDirectory companies, QueuesAccess access)
    : IQueryHandler<ListBookableTypesQuery, IReadOnlyList<AppointmentTypeDto>>
{
    public async ValueTask<IReadOnlyList<AppointmentTypeDto>> Handle(ListBookableTypesQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        access.RequireVisitorUserId();
        Site? site = await db.Sites.AsNoTracking().FirstOrDefaultAsync(s => s.Id == query.SiteId && s.IsActive, cancellationToken).ConfigureAwait(false);
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);
        if (site is null || !names.ContainsKey(site.TenantId)) throw new NotFoundException("Site not found.");
        List<Guid> activeServices = await db.Services.AsNoTracking().Where(s => s.SiteId == site.Id && s.IsActive)
            .Select(s => s.Id).ToListAsync(cancellationToken).ConfigureAwait(false);
        List<AppointmentType> types = await db.AppointmentTypes.AsNoTracking()
            .Where(t => t.SiteId == site.Id && t.IsActive && t.BookableByVisitors && activeServices.Contains(t.ServiceId))
            .OrderBy(t => t.SortOrder).ThenBy(t => t.Name).ToListAsync(cancellationToken).ConfigureAwait(false);
        return types.Select(t => t.ToDto()).ToList();
    }
}

public sealed class GetMyAvailabilityQueryHandler(AppointmentBook book, VisitorBooking visitorBooking, QueuesAccess access)
    : IQueryHandler<GetMyAvailabilityQuery, IReadOnlyList<AppointmentSlotDto>>
{
    public async ValueTask<IReadOnlyList<AppointmentSlotDto>> Handle(GetMyAvailabilityQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        access.RequireVisitorUserId();
        (AppointmentType type, bool withinRange) = await visitorBooking.RequireBookableAsync(query.TypeId, query.Day, cancellationToken).ConfigureAwait(false);
        if (!withinRange) return [];
        return await book.AvailabilityAsync(type, query.Day, null, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class BookMyAppointmentCommandHandler(AppointmentBook book, VisitorBooking visitorBooking, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<BookMyAppointmentCommand, MyAppointmentDto>
{
    public async ValueTask<MyAppointmentDto> Handle(BookMyAppointmentCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Guid visitor = access.RequireVisitorUserId();
        (AppointmentType type, _) = await visitorBooking.RequireBookableAsync(command.TypeId, null, cancellationToken).ConfigureAwait(false);
        // First appointment with this company: from now on it sees the visitor's name and phone.
        await engine.LinkVisitorAsync(type.TenantId, visitor, cancellationToken).ConfigureAwait(false);
        Appointment appointment = await book.BookAsync(type,
            new AppointmentBook.BookingRequest(command.CounterId, command.StartUtc, visitor, null, null, null, ByStaff: false),
            cancellationToken).ConfigureAwait(false);
        return (await book.ToMineAsync([appointment], cancellationToken).ConfigureAwait(false))[0];
    }
}

public sealed class ListMyAppointmentsQueryHandler(QueuesDbContext db, AppointmentBook book, QueuesAccess access)
    : IQueryHandler<ListMyAppointmentsQuery, IReadOnlyList<MyAppointmentDto>>
{
    private const int MaxHistory = 100;

    public async ValueTask<IReadOnlyList<MyAppointmentDto>> Handle(ListMyAppointmentsQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Guid visitor = access.RequireVisitorUserId();
        DateTime now = book.UtcNow;
        IQueryable<Appointment> mine = db.Appointments.AsNoTracking().Where(a => a.VisitorUserId == visitor);
        if (!query.IncludePast)
        {
            mine = mine.Where(a => a.Status == AppointmentStatus.Booked && a.EndUtc > now);
        }
        List<Appointment> list = await mine.OrderByDescending(a => a.StartUtc).Take(MaxHistory).ToListAsync(cancellationToken).ConfigureAwait(false);
        return await book.ToMineAsync(list, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class CancelMyAppointmentCommandHandler(AppointmentBook book, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<CancelMyAppointmentCommand, Unit>
{
    public async ValueTask<Unit> Handle(CancelMyAppointmentCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Appointment appointment = await book.RequireMineAsync(access.RequireVisitorUserId(), command.AppointmentId, cancellationToken).ConfigureAwait(false);
        QueueSettings settings = await engine.GetSettingsAsync(appointment.TenantId, cancellationToken).ConfigureAwait(false);
        await book.CancelAsync(appointment, settings.CancelHoursBefore, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

/// <summary>"I'm here" from the phone: the site must have coordinates and the phone be within the check-in radius.</summary>
public sealed class CheckInMyAppointmentCommandHandler(AppointmentBook book, QueueEngine engine, QueuesAccess access)
    : ICommandHandler<CheckInMyAppointmentCommand, PublicTicketDto>
{
    public async ValueTask<PublicTicketDto> Handle(CheckInMyAppointmentCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Appointment appointment = await book.RequireMineAsync(access.RequireVisitorUserId(), command.AppointmentId, cancellationToken).ConfigureAwait(false);
        Site site = await engine.RequireSiteAsync(appointment.TenantId, appointment.SiteId, cancellationToken).ConfigureAwait(false);
        QueueSettings settings = await engine.GetSettingsAsync(appointment.TenantId, cancellationToken).ConfigureAwait(false);
        if (site.Latitude is null || site.Longitude is null)
        {
            throw new QueueRuleException($"{site.Name} takes check-ins at the kiosk: type the code {appointment.Code}.", QueueErrorCodes.CheckInNotAvailable);
        }
        double meters = QueueClock.DistanceKm(command.Latitude, command.Longitude, site.Latitude.Value, site.Longitude.Value) * 1000;
        if (meters > settings.CheckInRadiusMeters)
        {
            throw new QueueRuleException($"You are {meters / 1000:0.0} km from {site.Name}: check in when you arrive (within {settings.CheckInRadiusMeters} m).",
                QueueErrorCodes.TooFar);
        }
        Ticket ticket = await book.CheckInAsync(appointment, cancellationToken).ConfigureAwait(false);
        return await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

// ─── Kiosk ─────────────────────────────────────────────────────────────

public sealed class CheckInKioskAppointmentCommandHandler(DeviceAuth auth, QueuesDbContext db, AppointmentBook book, QueueEngine engine)
    : ICommandHandler<CheckInKioskAppointmentCommand, PublicTicketDto>
{
    public async ValueTask<PublicTicketDto> Handle(CheckInKioskAppointmentCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Device device = await auth.RequirePairedAsync(command.Token, DeviceKind.Kiosk, cancellationToken).ConfigureAwait(false);
        string code = Appointment.NormalizeCode(command.Code);
        Appointment? appointment = await db.Appointments
            .FirstOrDefaultAsync(a => a.TenantId == device.TenantId && a.SiteId == device.SiteId && a.Code == code && a.Status == AppointmentStatus.Booked,
                cancellationToken).ConfigureAwait(false);
        if (appointment is null) throw new NotFoundException("No appointment with this code at this site.");
        Ticket ticket = await book.CheckInAsync(appointment, cancellationToken).ConfigureAwait(false);
        return await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

// ─── Validators ────────────────────────────────────────────────────────

public sealed class ListSiteAppointmentsQueryValidator : AbstractValidator<ListSiteAppointmentsQuery>
{
    public ListSiteAppointmentsQueryValidator() => RuleFor(x => x.SiteId).NotEmpty();
}

public sealed class BookStaffAppointmentCommandValidator : AbstractValidator<BookStaffAppointmentCommand>
{
    public BookStaffAppointmentCommandValidator()
    {
        RuleFor(x => x.TypeId).NotEmpty();
        RuleFor(x => x.CounterId).NotEmpty();
        RuleFor(x => x.StartUtc).NotEmpty();
        RuleFor(x => x.GuestName).NotEmpty().MaximumLength(Appointment.MaxNameLength).When(x => x.VisitorUserId is null)
            .WithMessage("Choose a visitor or enter the name of the person.");
        RuleFor(x => x.GuestPhone).NotEmpty().MaximumLength(Appointment.MaxPhoneLength).When(x => x.VisitorUserId is null)
            .WithMessage("Choose a visitor or enter the phone of the person.");
        RuleFor(x => x.Notes).MaximumLength(Appointment.MaxNotesLength);
    }
}

public sealed class CancelStaffAppointmentCommandValidator : AbstractValidator<CancelStaffAppointmentCommand>
{
    public CancelStaffAppointmentCommandValidator() => RuleFor(x => x.AppointmentId).NotEmpty();
}

public sealed class BookMyAppointmentCommandValidator : AbstractValidator<BookMyAppointmentCommand>
{
    public BookMyAppointmentCommandValidator()
    {
        RuleFor(x => x.TypeId).NotEmpty();
        RuleFor(x => x.CounterId).NotEmpty();
        RuleFor(x => x.StartUtc).NotEmpty();
    }
}

public sealed class CancelMyAppointmentCommandValidator : AbstractValidator<CancelMyAppointmentCommand>
{
    public CancelMyAppointmentCommandValidator() => RuleFor(x => x.AppointmentId).NotEmpty();
}

public sealed class CheckInMyAppointmentCommandValidator : AbstractValidator<CheckInMyAppointmentCommand>
{
    public CheckInMyAppointmentCommandValidator()
    {
        RuleFor(x => x.AppointmentId).NotEmpty();
        RuleFor(x => x.Latitude).InclusiveBetween(-90, 90);
        RuleFor(x => x.Longitude).InclusiveBetween(-180, 180);
    }
}

public sealed class CheckInKioskAppointmentCommandValidator : AbstractValidator<CheckInKioskAppointmentCommand>
{
    public CheckInKioskAppointmentCommandValidator()
    {
        RuleFor(x => x.Token).NotEmpty();
        RuleFor(x => x.Code).NotEmpty().MaximumLength(Appointment.CodeLength + 4);
    }
}

// ─── Endpoints: staff ──────────────────────────────────────────────────

public static class ListSiteAppointmentsEndpoint
{
    internal static RouteHandlerBuilder MapListSiteAppointmentsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/sites/{siteId:guid}/appointments", async (Guid siteId, DateOnly day, Guid? counterId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListSiteAppointmentsQuery(siteId, day, counterId), ct)))
            .WithName("ListSiteAppointments")
            .WithSummary("Company: appointments of a site on a local day (optionally one room), with name and phone")
            .RequirePermission(QueuesPermissions.Appointments.View);
}

public static class GetStaffAvailabilityEndpoint
{
    internal static RouteHandlerBuilder MapGetStaffAvailabilityEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/appointment-types/{typeId:guid}/availability", async (Guid typeId, DateOnly day, Guid? counterId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetStaffAvailabilityQuery(typeId, day, counterId), ct)))
            .WithName("GetStaffAppointmentAvailability")
            .WithSummary("Company: free slots of a type on a local day, per room")
            .RequirePermission(QueuesPermissions.Appointments.View);
}

public static class BookStaffAppointmentEndpoint
{
    internal static RouteHandlerBuilder MapBookStaffAppointmentEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/appointments", async (BookStaffAppointmentCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("BookStaffAppointment")
            .WithSummary("Company: book for a visitor of the company or for a guest (name and phone)")
            .RequirePermission(QueuesPermissions.Appointments.Manage);
}

public static class CancelStaffAppointmentEndpoint
{
    internal static RouteHandlerBuilder MapCancelStaffAppointmentEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/appointments/{appointmentId:guid}/cancel", async (Guid appointmentId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new CancelStaffAppointmentCommand(appointmentId), ct);
                    return Results.NoContent();
                })
            .WithName("CancelStaffAppointment")
            .WithSummary("Company: cancel an appointment that has not started")
            .RequirePermission(QueuesPermissions.Appointments.Manage);
}

// ─── Endpoints: visitor ────────────────────────────────────────────────

public static class ListBookableTypesEndpoint
{
    internal static RouteHandlerBuilder MapListBookableTypesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/sites/{siteId:guid}/appointment-types", async (Guid siteId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListBookableTypesQuery(siteId), ct)))
            .WithName("ListBookableAppointmentTypes")
            .WithSummary("Visitor: appointment types bookable from the app at a site");
}

public static class GetMyAvailabilityEndpoint
{
    internal static RouteHandlerBuilder MapGetMyAvailabilityEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/appointment-types/{typeId:guid}/availability", async (Guid typeId, DateOnly day, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetMyAvailabilityQuery(typeId, day), ct)))
            .WithName("GetMyAppointmentAvailability")
            .WithSummary("Visitor: free slots of a type on a local day (empty beyond the booking horizon)");
}

public static class BookMyAppointmentEndpoint
{
    internal static RouteHandlerBuilder MapBookMyAppointmentEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/me/appointments", async (BookMyAppointmentCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("BookMyAppointment")
            .WithSummary("Visitor: book a free slot (the company sees the visitor from now on)");
}

public static class ListMyAppointmentsEndpoint
{
    internal static RouteHandlerBuilder MapListMyAppointmentsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/appointments", async (bool? includePast, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListMyAppointmentsQuery(includePast ?? false), ct)))
            .WithName("ListMyAppointments")
            .WithSummary("Visitor: my upcoming appointments (or all, with includePast)");
}

public static class CancelMyAppointmentEndpoint
{
    internal static RouteHandlerBuilder MapCancelMyAppointmentEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/me/appointments/{appointmentId:guid}/cancel", async (Guid appointmentId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new CancelMyAppointmentCommand(appointmentId), ct);
                    return Results.NoContent();
                })
            .WithName("CancelMyAppointment")
            .WithSummary("Visitor: cancel an appointment (up to the company's hours before)");
}

public static class CheckInMyAppointmentEndpoint
{
    internal static RouteHandlerBuilder MapCheckInMyAppointmentEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/me/appointments/{appointmentId:guid}/check-in", async (Guid appointmentId, CheckInPositionBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new CheckInMyAppointmentCommand(appointmentId, body.Latitude, body.Longitude), ct));
                })
            .WithName("CheckInMyAppointment")
            .WithSummary("Visitor: I'm here (phone within the check-in radius): returns the ticket for the room");
}

public sealed record CheckInPositionBody(double Latitude, double Longitude);

// ─── Endpoints: kiosk ──────────────────────────────────────────────────

public static class CheckInKioskAppointmentEndpoint
{
    internal static RouteHandlerBuilder MapCheckInKioskAppointmentEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/devices/kiosk/check-in", async ([FromHeader(Name = DeviceAuth.HeaderName)] string? token, KioskCheckInBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new CheckInKioskAppointmentCommand(token ?? string.Empty, body.Code), ct));
                })
            .WithName("CheckInQueueKioskAppointment")
            .WithSummary("Kiosk: check in with the appointment code; returns the ticket to print")
            .AllowAnonymous();
}

public sealed record KioskCheckInBody(string Code);
