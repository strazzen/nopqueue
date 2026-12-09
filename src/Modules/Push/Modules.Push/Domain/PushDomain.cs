using FSH.Framework.Core.Domain;

namespace FSH.Modules.Push.Domain;

/// <summary>A device of a player that receives pushes (one row per token), with its language for the texts.</summary>
public sealed class PushDevice : BaseEntity<Guid>, IGlobalEntity
{
    public const int MaxTokenLength = 512;

    public Guid PlayerId { get; private set; }
    public string Token { get; private set; } = default!;
    public string Platform { get; private set; } = default!;
    public string Language { get; private set; } = default!;
    public DateTime UpdatedAtUtc { get; private set; }

    private PushDevice() { }

    public static PushDevice Create(Guid playerId, string token, string platform, string language) => new()
    {
        Id = Guid.CreateVersion7(),
        PlayerId = playerId,
        Token = token,
        Platform = platform,
        Language = NormalizeLanguage(language),
        UpdatedAtUtc = DateTime.UtcNow
    };

    /// <summary>The same token can move to another account (sign out, sign in as someone else).</summary>
    public void Refresh(Guid playerId, string platform, string language)
    {
        PlayerId = playerId;
        Platform = platform;
        Language = NormalizeLanguage(language);
        UpdatedAtUtc = DateTime.UtcNow;
    }

    /// <summary>"it" or "en" (anything else falls back to Italian, the default of the app).</summary>
    public static string NormalizeLanguage(string? language) =>
        language is not null && language.StartsWith("en", StringComparison.OrdinalIgnoreCase) ? "en" : "it";
}

/// <summary>What a player wants to be pushed about. Missing row = everything on.</summary>
public sealed class PushPreferences : BaseEntity<Guid>, IGlobalEntity
{
    public Guid PlayerId { get; private set; }
    public bool Messages { get; private set; } = true;
    public bool Announcements { get; private set; } = true;
    public bool Matches { get; private set; } = true;
    public bool Reminders { get; private set; } = true;
    public bool Documents { get; private set; } = true;

    private PushPreferences() { }

    public static PushPreferences Create(Guid playerId) => new() { Id = Guid.CreateVersion7(), PlayerId = playerId };

    public void Update(bool messages, bool announcements, bool matches, bool reminders, bool? documents = null)
    {
        Messages = messages;
        Announcements = announcements;
        Matches = matches;
        Reminders = reminders;
        if (documents is bool d) Documents = d;
    }
}
