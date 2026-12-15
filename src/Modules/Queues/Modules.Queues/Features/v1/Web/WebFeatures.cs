using FluentValidation;
using FSH.Framework.Core.Exceptions;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Contracts.v1;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Web;

// The web page behind a site's printed QR code: visitors without the app take a number from the
// browser and follow it. Anonymous like the kiosk; the phone must be at the site.

public sealed class GetWebSiteQueryHandler(QueuesDbContext db, QueueEngine engine, CompanyDirectory companies)
    : IQueryHandler<GetWebSiteQuery, WebSiteDto>
{
    public async ValueTask<WebSiteDto> Handle(GetWebSiteQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        (Site site, string company) = await WebSites.RequireAsync(db, companies, query.Code, cancellationToken).ConfigureAwait(false);
        List<QueueService> services = await db.Services.AsNoTracking()
            .Where(s => s.SiteId == site.Id && s.IsActive && s.AllowQr)
            .OrderBy(s => s.SortOrder).ThenBy(s => s.Code)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        DateTime local = QueueClock.ToLocal(engine.UtcNow, site.TimeZoneId);
        return new WebSiteDto(company, site.Name, site.Address, site.City,
            services.Select(s => new WebServiceDto(s.Id, s.Code, s.Name, s.Description, s.IsOpenAt(local))).ToList());
    }
}

/// <summary>
/// A number from the QR page: the service must allow it and be issuing now; the phone must be within
/// the company's presence radius (the same as the app check-in), widened by the accuracy the browser
/// reports, up to <see cref="MaxAccuracyAllowanceMeters"/> (indoor positions are rough).
/// </summary>
public sealed class IssueWebTicketCommandHandler(QueuesDbContext db, QueueEngine engine, CompanyDirectory companies)
    : ICommandHandler<IssueWebTicketCommand, WebTicketIssuedDto>
{
    public const double MaxAccuracyAllowanceMeters = 150;

    public async ValueTask<WebTicketIssuedDto> Handle(IssueWebTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        (Site site, _) = await WebSites.RequireAsync(db, companies, command.Code, cancellationToken).ConfigureAwait(false);
        QueueService? service = await db.Services
            .FirstOrDefaultAsync(s => s.Id == command.ServiceId && s.SiteId == site.Id, cancellationToken).ConfigureAwait(false);
        if (service is null || !service.IsActive || !service.AllowQr)
        {
            throw new QueueRuleException("This service does not give numbers from the QR code.", QueueErrorCodes.QrNotAllowed);
        }
        engine.EnsureOpenNow(site, service);

        QueueSettings settings = await engine.GetSettingsAsync(site.TenantId, cancellationToken).ConfigureAwait(false);
        double meters = QueueClock.DistanceKm(command.Latitude, command.Longitude, site.Latitude!.Value, site.Longitude!.Value) * 1000;
        if (!IsAtSite(meters, command.AccuracyMeters, settings.CheckInRadiusMeters))
        {
            throw new QueueRuleException($"You are {meters:0} m from {site.Name}: numbers from the QR code are given at the site.",
                QueueErrorCodes.QrTooFar);
        }

        Ticket ticket = await engine.IssueAsync(site, service, command.Priority, TicketSource.Qr, null, cancellationToken).ConfigureAwait(false);
        string key = ticket.AttachWebKey();
        await engine.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return new WebTicketIssuedDto(key, await WebSites.ToDtoAsync(db, ticket, cancellationToken).ConfigureAwait(false));
    }

    public static bool IsAtSite(double distanceMeters, double? accuracyMeters, int radiusMeters) =>
        distanceMeters <= radiusMeters + Math.Clamp(accuracyMeters ?? 0, 0, MaxAccuracyAllowanceMeters);
}

public sealed class GetWebTicketQueryHandler(QueuesDbContext db) : IQueryHandler<GetWebTicketQuery, WebTicketDto>
{
    public async ValueTask<WebTicketDto> Handle(GetWebTicketQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Ticket ticket = await WebSites.RequireTicketAsync(db, query.Key, cancellationToken).ConfigureAwait(false)
            ?? throw new NotFoundException("Ticket not found.");
        return await WebSites.ToDtoAsync(db, ticket, cancellationToken).ConfigureAwait(false);
    }
}

internal static class WebSites
{
    public const string TicketKeyHeader = "X-Ticket-Key";

    /// <summary>The active site behind a QR code that is switched on, of an active company; 404 otherwise.</summary>
    public static async Task<(Site Site, string Company)> RequireAsync(QueuesDbContext db, CompanyDirectory companies, string code, CancellationToken ct)
    {
        string normalized = Site.NormalizeQrCode(code);
        Site? site = normalized.Length == Site.QrCodeLength
            ? await db.Sites.AsNoTracking().FirstOrDefaultAsync(s => s.QrCode == normalized && s.QrEnabled && s.IsActive, ct).ConfigureAwait(false)
            : null;
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);
        if (site is null || site.Latitude is null || site.Longitude is null || !names.TryGetValue(site.TenantId, out string? company))
        {
            throw new NotFoundException("This QR code is not active.");
        }
        return (site, company);
    }

    public static async Task<Ticket?> RequireTicketAsync(QueuesDbContext db, string key, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(key)) return null;
        string hash = Device.HashToken(key.Trim());
        return await db.Tickets.AsNoTracking().FirstOrDefaultAsync(t => t.WebKeyHash == hash, ct).ConfigureAwait(false);
    }

    public static async Task<WebTicketDto> ToDtoAsync(QueuesDbContext db, Ticket ticket, CancellationToken ct)
    {
        string siteName = await db.Sites.Where(s => s.Id == ticket.SiteId).Select(s => s.Name).FirstAsync(ct).ConfigureAwait(false);
        string serviceName = await db.Services.Where(s => s.Id == ticket.ServiceId).Select(s => s.Name).FirstAsync(ct).ConfigureAwait(false);
        var counter = ticket.CounterId is Guid cid
            ? await db.Counters.AsNoTracking().Where(c => c.Id == cid).Select(c => new { c.Name, c.Kind }).FirstOrDefaultAsync(ct).ConfigureAwait(false)
            : null;
        return new WebTicketDto(ticket.Number, siteName, serviceName, ticket.Status, ticket.Priority, ticket.IssuedAtUtc,
            ticket.CalledAtUtc, counter?.Name, counter?.Kind, ticket.RecallCount);
    }
}

public sealed class IssueWebTicketCommandValidator : AbstractValidator<IssueWebTicketCommand>
{
    public IssueWebTicketCommandValidator()
    {
        RuleFor(x => x.Code).NotEmpty().MaximumLength(40);
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Priority).IsInEnum().NotEqual(TicketPriority.Urgent).WithMessage("Urgent tickets are issued at the desk.");
        RuleFor(x => x.Latitude).InclusiveBetween(-90, 90);
        RuleFor(x => x.Longitude).InclusiveBetween(-180, 180);
        RuleFor(x => x.AccuracyMeters).GreaterThanOrEqualTo(0);
    }
}

/// <summary>Body of the QR page's request: the code comes from the route.</summary>
public sealed record WebTicketBody(Guid ServiceId, TicketPriority Priority, double Latitude, double Longitude, double? AccuracyMeters);

public static class GetWebSiteEndpoint
{
    internal static RouteHandlerBuilder MapGetWebSiteEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/web/sites/{code}", async (string code, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetWebSiteQuery(code), ct)))
            .WithName("GetQueueWebSite")
            .WithSummary("QR page: the site behind a printed QR code and its services")
            .AllowAnonymous();
}

public static class IssueWebTicketEndpoint
{
    internal static RouteHandlerBuilder MapIssueWebTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/web/sites/{code}/tickets", async (string code, WebTicketBody body, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(body);
                    return TypedResults.Ok(await mediator.Send(new IssueWebTicketCommand(code, body.ServiceId, body.Priority,
                        body.Latitude, body.Longitude, body.AccuracyMeters), ct));
                })
            .WithName("IssueQueueWebTicket")
            .WithSummary("QR page: take a number (normal or priority) from a phone at the site")
            .AllowAnonymous();
}

public static class GetWebTicketEndpoint
{
    internal static RouteHandlerBuilder MapGetWebTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/web/ticket", async ([FromHeader(Name = WebSites.TicketKeyHeader)] string? key, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetWebTicketQuery(key ?? string.Empty), ct)))
            .WithName("GetQueueWebTicket")
            .WithSummary("QR page: the number taken from this phone (secret key in the X-Ticket-Key header)")
            .AllowAnonymous();
}
