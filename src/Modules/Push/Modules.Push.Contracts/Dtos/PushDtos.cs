namespace FSH.Modules.Push.Contracts.Dtos;

/// <summary>What a push is about; the player turns each category on or off.</summary>
public enum PushCategory
{
    Messages = 0,
    Announcements = 1,
    Matches = 2,
    Reminders = 3,
    Documents = 4
}

/// <summary>The player's choices (all on until they change them).</summary>
public sealed record PushPreferencesDto(bool Messages, bool Announcements, bool Matches, bool Reminders, bool Documents = true);
