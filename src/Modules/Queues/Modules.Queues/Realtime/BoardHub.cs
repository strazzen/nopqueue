using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Queues.Realtime;

/// <summary>
/// Hub of the paired devices (Android TV boards, kiosks). They are not users: they connect with
/// their device token (<c>?device=…</c>) and join <c>site:{siteId}</c> and <c>device:{deviceId}</c>.
/// Events: <c>TicketCalled</c> (BoardCallDto), <c>QueueChanged</c> { siteId }, <c>DeviceChanged</c>
/// (settings changed or device revoked: reload state). The QR page connects with the secret key of
/// its number (<c>?ticket=…</c>) and joins only <c>site:{siteId}</c>: it reloads its number on every
/// event (the events carry no personal data). The hub accepts no calls from clients.
/// </summary>
[AllowAnonymous]
public sealed partial class BoardHub(QueuesDbContext db, ILogger<BoardHub> logger) : Hub
{
    public const string Path = "/api/v1/queues/devices/hub";
    public const string TicketCalledEvent = "TicketCalled";
    public const string QueueChangedEvent = "QueueChanged";
    public const string DeviceChangedEvent = "DeviceChanged";

    public static string SiteGroup(Guid siteId) => $"site:{siteId}";
    public static string DeviceGroup(Guid deviceId) => $"device:{deviceId}";

    public override async Task OnConnectedAsync()
    {
        string? ticketKey = Context.GetHttpContext()?.Request.Query["ticket"];
        if (!string.IsNullOrWhiteSpace(ticketKey))
        {
            await ConnectWebTicketAsync(ticketKey).ConfigureAwait(false);
            return;
        }

        string? token = Context.GetHttpContext()?.Request.Query["device"];
        if (string.IsNullOrWhiteSpace(token))
        {
            Context.Abort();
            return;
        }

        string hash = Device.HashToken(token);
        var device = await db.Devices.AsNoTracking()
            .Where(d => d.TokenHash == hash && d.PairedAtUtc != null && d.RevokedAtUtc == null)
            .Select(d => new { d.Id, d.SiteId })
            .FirstOrDefaultAsync(Context.ConnectionAborted)
            .ConfigureAwait(false);
        if (device?.SiteId is not Guid siteId)
        {
            Context.Abort();
            return;
        }

        await Groups.AddToGroupAsync(Context.ConnectionId, SiteGroup(siteId), Context.ConnectionAborted).ConfigureAwait(false);
        await Groups.AddToGroupAsync(Context.ConnectionId, DeviceGroup(device.Id), Context.ConnectionAborted).ConfigureAwait(false);
        LogConnected(logger, device.Id, siteId);
        await base.OnConnectedAsync().ConfigureAwait(false);
    }

    private async Task ConnectWebTicketAsync(string key)
    {
        string hash = Device.HashToken(key.Trim());
        Guid? siteId = await db.Tickets.AsNoTracking()
            .Where(t => t.WebKeyHash == hash)
            .Select(t => (Guid?)t.SiteId)
            .FirstOrDefaultAsync(Context.ConnectionAborted)
            .ConfigureAwait(false);
        if (siteId is not Guid site)
        {
            Context.Abort();
            return;
        }
        await Groups.AddToGroupAsync(Context.ConnectionId, SiteGroup(site), Context.ConnectionAborted).ConfigureAwait(false);
        await base.OnConnectedAsync().ConfigureAwait(false);
    }

    [LoggerMessage(Level = LogLevel.Debug, Message = "Device {DeviceId} connected to board hub for site {SiteId}")]
    private static partial void LogConnected(ILogger logger, Guid deviceId, Guid siteId);
}
