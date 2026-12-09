using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

// Visitor app (visitors tenant).

public sealed record SearchVisitorSitesQuery(string? Search) : IQuery<IReadOnlyList<VisitorSiteDto>>;

public sealed record GetVisitorSiteQuery(Guid SiteId) : IQuery<VisitorSiteDto>;

/// <summary>
/// A ticket from the app: only while the service issues tickets and within the site's remote radius
/// of the phone position (approximate, sent by the app).
/// </summary>
public sealed record IssueMyTicketCommand(Guid ServiceId, TicketPriority Priority, double Latitude, double Longitude) : ICommand<PublicTicketDto>;

public sealed record ListMyTicketsQuery(bool IncludePast) : IQuery<IReadOnlyList<PublicTicketDto>>;

public sealed record GetMyTicketQuery(Guid TicketId) : IQuery<PublicTicketDto>;

public sealed record CancelMyTicketCommand(Guid TicketId) : ICommand<Unit>;
