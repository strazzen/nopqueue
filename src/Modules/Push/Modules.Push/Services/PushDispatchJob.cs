using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Push.Services;

/// <summary>A push to send, as the background job receives it (plain data, serializable).</summary>
public sealed record PushDispatch(
    IReadOnlyList<Guid> PlayerIds,
    PushCategory Category,
    string Template,
    IReadOnlyDictionary<string, string> Args,
    IReadOnlyDictionary<string, string> Data);

/// <summary>
/// Sends a push to the devices of the players who want this category, each in its device's language,
/// and forgets tokens Firebase reports as invalid. Runs in the background (Hangfire).
/// </summary>
public sealed partial class PushDispatchJob(PushDbContext dbContext, IPushSender sender, ILogger<PushDispatchJob> logger)
{
    public async Task SendAsync(PushDispatch dispatch, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(dispatch);
        if (dispatch.PlayerIds.Count == 0) return;

        var preferences = await dbContext.Preferences
            .AsNoTracking()
            .Where(p => dispatch.PlayerIds.Contains(p.PlayerId))
            .ToDictionaryAsync(p => p.PlayerId, cancellationToken)
            .ConfigureAwait(false);
        List<Guid> wanted = dispatch.PlayerIds
            .Where(id => !preferences.TryGetValue(id, out PushPreferences? p) || Allows(p, dispatch.Category))
            .ToList();
        if (wanted.Count == 0) return;

        List<PushDevice> devices = await dbContext.Devices
            .Where(d => wanted.Contains(d.PlayerId))
            .ToListAsync(cancellationToken)
            .ConfigureAwait(false);

        int sent = 0;
        foreach (PushDevice device in devices)
        {
            var (title, body) = PushTexts.Render(dispatch.Template, device.Language, dispatch.Args);
            PushResult result = await sender.SendAsync(device.Token, title, body, dispatch.Data, cancellationToken).ConfigureAwait(false);
            if (result == PushResult.InvalidToken) dbContext.Devices.Remove(device);
            if (result == PushResult.Sent) sent++;
        }
        await dbContext.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        LogDispatched(dispatch.Template, sent, devices.Count);
    }

    public static bool Allows(PushPreferences preferences, PushCategory category)
    {
        ArgumentNullException.ThrowIfNull(preferences);
        return category switch
        {
            PushCategory.Messages => preferences.Messages,
            PushCategory.Announcements => preferences.Announcements,
            PushCategory.Matches => preferences.Matches,
            PushCategory.Documents => preferences.Documents,
            _ => preferences.Reminders,
        };
    }

    [LoggerMessage(Level = LogLevel.Information, Message = "[Push] {Template}: sent to {Sent} of {Devices} devices")]
    private partial void LogDispatched(string template, int sent, int devices);
}
