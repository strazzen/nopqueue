using FSH.Framework.Web.Realtime;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Realtime;
using Microsoft.AspNetCore.SignalR;

namespace FSH.Modules.Queues.Services;

/// <summary>
/// Real-time nudges. Boards (BoardHub, group <c>site:{id}</c>) get the call itself so the TV can show
/// and announce it at once; staff (AppHub, <c>tenant:{company}</c>) and the visitor who owns the ticket
/// (AppHub, <c>user:{id}</c>) get <c>QueuesChanged</c> { siteId } and reload. No personal data travels.
/// </summary>
public sealed class QueuesNotifier(IHubContext<BoardHub> boards, IHubContext<AppHub> app)
{
    public const string StaffEvent = "QueuesChanged";

    public async Task CalledAsync(Ticket ticket, Counter counter, CancellationToken ct)
    {
        ArgumentNullException.ThrowIfNull(ticket);
        ArgumentNullException.ThrowIfNull(counter);
        var call = new BoardCallDto(ticket.Id, ticket.Number, counter.Id, counter.Name, counter.Kind,
            ticket.CalledAtUtc ?? DateTime.UtcNow, ticket.RecallCount);
        await boards.Clients.Group(BoardHub.SiteGroup(ticket.SiteId)).SendAsync(BoardHub.TicketCalledEvent, call, ct).ConfigureAwait(false);
        await ChangedAsync(ticket.TenantId, ticket.SiteId, ticket.VisitorUserId, ct).ConfigureAwait(false);
    }

    public async Task ChangedAsync(string tenantId, Guid siteId, Guid? visitorUserId, CancellationToken ct)
    {
        var payload = new { siteId };
        await boards.Clients.Group(BoardHub.SiteGroup(siteId)).SendAsync(BoardHub.QueueChangedEvent, payload, ct).ConfigureAwait(false);
        await app.Clients.Group($"tenant:{tenantId}").SendAsync(StaffEvent, payload, ct).ConfigureAwait(false);
        if (visitorUserId is Guid user)
        {
            await app.Clients.Group($"user:{user}").SendAsync(StaffEvent, payload, ct).ConfigureAwait(false);
        }
    }

    public Task DeviceChangedAsync(Guid deviceId, CancellationToken ct) =>
        boards.Clients.Group(BoardHub.DeviceGroup(deviceId)).SendAsync(BoardHub.DeviceChangedEvent, new { deviceId }, ct);
}
