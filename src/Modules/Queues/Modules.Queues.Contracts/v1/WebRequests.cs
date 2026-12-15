using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

/// <summary>Anonymous: the site behind a printed QR code and the services it gives numbers for.</summary>
public sealed record GetWebSiteQuery(string Code) : IQuery<WebSiteDto>;

/// <summary>
/// Anonymous: a number from the QR page. The phone's position (from the browser) must be at the site:
/// within the company's presence radius, widened by the reported accuracy up to a limit.
/// </summary>
public sealed record IssueWebTicketCommand(
    string Code,
    Guid ServiceId,
    TicketPriority Priority,
    double Latitude,
    double Longitude,
    double? AccuracyMeters) : ICommand<WebTicketIssuedDto>;

/// <summary>Anonymous: the number behind a web key (X-Ticket-Key header).</summary>
public sealed record GetWebTicketQuery(string Key) : IQuery<WebTicketDto>;
