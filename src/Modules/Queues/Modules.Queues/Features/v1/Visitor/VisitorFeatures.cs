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
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Visitor;

public sealed class SearchVisitorSitesQueryHandler(QueuesDbContext db, QueueEngine engine, CompanyDirectory companies, QueuesAccess access)
    : IQueryHandler<SearchVisitorSitesQuery, IReadOnlyList<VisitorSiteDto>>
{
    private const int MaxResults = 50;

    public async ValueTask<IReadOnlyList<VisitorSiteDto>> Handle(SearchVisitorSitesQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        access.RequireVisitorUserId();
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);
        List<string> ids = names.Keys.ToList();
        List<Site> sites = await db.Sites.AsNoTracking()
            .Where(s => s.IsActive && ids.Contains(s.TenantId))
            .OrderBy(s => s.Name)
            .ToListAsync(cancellationToken).ConfigureAwait(false);

        string[] words = (query.Search ?? string.Empty).Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        IEnumerable<Site> matches = sites.Where(s => words.All(w =>
            s.Name.Contains(w, StringComparison.CurrentCultureIgnoreCase)
            || (s.City?.Contains(w, StringComparison.CurrentCultureIgnoreCase) ?? false)
            || (s.Address?.Contains(w, StringComparison.CurrentCultureIgnoreCase) ?? false)
            || names[s.TenantId].Contains(w, StringComparison.CurrentCultureIgnoreCase)));

        var result = new List<VisitorSiteDto>();
        foreach (Site site in matches.Take(MaxResults))
        {
            List<VisitorServiceDto> services = await engine.VisitorServicesAsync(site, [], cancellationToken).ConfigureAwait(false);
            result.Add(VisitorSites.ToDto(site, names[site.TenantId], services));
        }
        return result;
    }
}

public sealed class GetVisitorSiteQueryHandler(QueuesDbContext db, QueueEngine engine, CompanyDirectory companies, QueuesAccess access)
    : IQueryHandler<GetVisitorSiteQuery, VisitorSiteDto>
{
    public async ValueTask<VisitorSiteDto> Handle(GetVisitorSiteQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        access.RequireVisitorUserId();
        Site? site = await db.Sites.AsNoTracking().FirstOrDefaultAsync(s => s.Id == query.SiteId && s.IsActive, cancellationToken).ConfigureAwait(false);
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);
        if (site is null || !names.TryGetValue(site.TenantId, out string? company)) throw new NotFoundException("Site not found.");
        List<VisitorServiceDto> services = await engine.VisitorServicesAsync(site, [], cancellationToken).ConfigureAwait(false);
        return VisitorSites.ToDto(site, company, services);
    }
}

/// <summary>
/// A ticket from the app: the service must allow it and be issuing now; the phone (approximate
/// position) must be within the site's radius; one open ticket per visitor and service.
/// </summary>
public sealed class IssueMyTicketCommandHandler(QueuesDbContext db, QueueEngine engine, CompanyDirectory companies, QueuesAccess access)
    : ICommandHandler<IssueMyTicketCommand, PublicTicketDto>
{
    public async ValueTask<PublicTicketDto> Handle(IssueMyTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Guid visitor = access.RequireVisitorUserId();
        QueueService? service = await db.Services.FirstOrDefaultAsync(s => s.Id == command.ServiceId, cancellationToken).ConfigureAwait(false);
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);
        if (service is null || !names.ContainsKey(service.TenantId)) throw new NotFoundException("Service not found.");
        Site site = await engine.RequireSiteAsync(service.TenantId, service.SiteId, cancellationToken).ConfigureAwait(false);

        if (!service.AllowRemote || site.Latitude is null || site.Longitude is null || site.RemoteRadiusKm is null)
        {
            throw new QueueRuleException($"{service.Name} does not issue tickets from the app.", QueueErrorCodes.RemoteNotAllowed);
        }
        engine.EnsureOpenNow(site, service);
        double distance = QueueClock.DistanceKm(command.Latitude, command.Longitude, site.Latitude.Value, site.Longitude.Value);
        if (distance > site.RemoteRadiusKm.Value)
        {
            throw new QueueRuleException($"You are {distance:0.0} km from {site.Name}: tickets from the app within {site.RemoteRadiusKm:0.#} km.",
                QueueErrorCodes.TooFar);
        }
        bool duplicate = await db.Tickets.AnyAsync(t => t.VisitorUserId == visitor && t.ServiceId == service.Id
            && (t.Status == TicketStatus.Waiting || t.Status == TicketStatus.Called || t.Status == TicketStatus.Serving), cancellationToken).ConfigureAwait(false);
        if (duplicate)
        {
            throw new QueueRuleException("You already have a ticket for this service.", QueueErrorCodes.AlreadyWaiting);
        }

        // First ticket with this company: from now on it sees the visitor's name and phone.
        await engine.LinkVisitorAsync(service.TenantId, visitor, cancellationToken).ConfigureAwait(false);
        Ticket ticket = await engine.IssueAsync(site, service, command.Priority, TicketSource.App, visitor, cancellationToken).ConfigureAwait(false);
        return await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class ListMyTicketsQueryHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access)
    : IQueryHandler<ListMyTicketsQuery, IReadOnlyList<PublicTicketDto>>
{
    private const int MaxHistory = 100;

    public async ValueTask<IReadOnlyList<PublicTicketDto>> Handle(ListMyTicketsQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Guid visitor = access.RequireVisitorUserId();
        IQueryable<Ticket> mine = db.Tickets.AsNoTracking().Where(t => t.VisitorUserId == visitor);
        if (!query.IncludePast)
        {
            mine = mine.Where(t => t.Status == TicketStatus.Waiting || t.Status == TicketStatus.Called || t.Status == TicketStatus.Serving);
        }
        List<Ticket> tickets = await mine.OrderByDescending(t => t.IssuedAtUtc).Take(MaxHistory)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        var result = new List<PublicTicketDto>(tickets.Count);
        foreach (Ticket ticket in tickets)
        {
            result.Add(await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false));
        }
        return result;
    }
}

public sealed class GetMyTicketQueryHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access) : IQueryHandler<GetMyTicketQuery, PublicTicketDto>
{
    public async ValueTask<PublicTicketDto> Handle(GetMyTicketQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        Ticket ticket = await VisitorSites.RequireMineAsync(db, access.RequireVisitorUserId(), query.TicketId, cancellationToken).ConfigureAwait(false);
        return await engine.ToPublicAsync(ticket, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class CancelMyTicketCommandHandler(QueuesDbContext db, QueueEngine engine, QueuesAccess access) : ICommandHandler<CancelMyTicketCommand, Unit>
{
    public async ValueTask<Unit> Handle(CancelMyTicketCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Ticket ticket = await VisitorSites.RequireMineAsync(db, access.RequireVisitorUserId(), command.TicketId, cancellationToken).ConfigureAwait(false);
        if (ticket.Status != TicketStatus.Waiting)
        {
            throw new QueueRuleException("Only a waiting ticket can be cancelled from the app.");
        }
        ticket.Cancel(engine.UtcNow);
        await engine.SaveAsync(ticket, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

internal static class VisitorSites
{
    public static VisitorSiteDto ToDto(Site site, string companyName, IReadOnlyList<VisitorServiceDto> services) =>
        new(site.Id, site.TenantId, companyName, site.Name, site.Address, site.City, site.Latitude, site.Longitude,
            site.RemoteRadiusKm, services);

    public static async Task<Ticket> RequireMineAsync(QueuesDbContext db, Guid visitor, Guid ticketId, CancellationToken ct)
    {
        Ticket? ticket = await db.Tickets.FirstOrDefaultAsync(t => t.Id == ticketId && t.VisitorUserId == visitor, ct).ConfigureAwait(false);
        return ticket ?? throw new NotFoundException("Ticket not found.");
    }
}

public sealed class IssueMyTicketCommandValidator : AbstractValidator<IssueMyTicketCommand>
{
    public IssueMyTicketCommandValidator()
    {
        RuleFor(x => x.ServiceId).NotEmpty();
        RuleFor(x => x.Priority).IsInEnum().NotEqual(TicketPriority.Urgent).WithMessage("Urgent tickets are issued at the desk.");
        RuleFor(x => x.Latitude).InclusiveBetween(-90, 90);
        RuleFor(x => x.Longitude).InclusiveBetween(-180, 180);
    }
}

public sealed class CancelMyTicketCommandValidator : AbstractValidator<CancelMyTicketCommand>
{
    public CancelMyTicketCommandValidator() => RuleFor(x => x.TicketId).NotEmpty();
}

public static class SearchVisitorSitesEndpoint
{
    internal static RouteHandlerBuilder MapSearchVisitorSitesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/sites", async (string? search, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new SearchVisitorSitesQuery(search), ct)))
            .WithName("SearchQueueVisitorSites")
            .WithSummary("Visitor: find a site (name, city, address, company) with its services and queues");
}

public static class GetVisitorSiteEndpoint
{
    internal static RouteHandlerBuilder MapGetVisitorSiteEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/sites/{siteId:guid}", async (Guid siteId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetVisitorSiteQuery(siteId), ct)))
            .WithName("GetQueueVisitorSite")
            .WithSummary("Visitor: a site with its services, queues and opening state");
}

public static class IssueMyTicketEndpoint
{
    internal static RouteHandlerBuilder MapIssueMyTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/me/tickets", async (IssueMyTicketCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("IssueQueueMyTicket")
            .WithSummary("Visitor: take a ticket from the app (open service, within the site's distance)");
}

public static class ListMyTicketsEndpoint
{
    internal static RouteHandlerBuilder MapListMyTicketsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/tickets", async (bool? includePast, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListMyTicketsQuery(includePast ?? false), ct)))
            .WithName("ListQueueMyTickets")
            .WithSummary("Visitor: my open tickets with position and estimate (includePast for history)");
}

public static class GetMyTicketEndpoint
{
    internal static RouteHandlerBuilder MapGetMyTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/tickets/{ticketId:guid}", async (Guid ticketId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetMyTicketQuery(ticketId), ct)))
            .WithName("GetQueueMyTicket")
            .WithSummary("Visitor: one of my tickets (status, position, counter when called)");
}

public static class CancelMyTicketEndpoint
{
    internal static RouteHandlerBuilder MapCancelMyTicketEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/me/tickets/{ticketId:guid}/cancel", async (Guid ticketId, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(new CancelMyTicketCommand(ticketId), ct);
                    return Results.NoContent();
                })
            .WithName("CancelQueueMyTicket")
            .WithSummary("Visitor: give up a waiting ticket");
}
