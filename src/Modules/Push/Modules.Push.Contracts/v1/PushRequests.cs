using FSH.Modules.Push.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Push.Contracts.v1;

/// <summary>Registers (or refreshes) this device's push token for the signed-in player, with its language.</summary>
public sealed record RegisterMyDeviceCommand(string Token, string Platform, string Language) : ICommand<Unit>;

/// <summary>Forgets this device's token (sign out): it stops receiving pushes.</summary>
public sealed record RemoveMyDeviceCommand(string Token) : ICommand<Unit>;

public sealed record GetMyPushPreferencesQuery : IQuery<PushPreferencesDto>;

/// <summary><paramref name="Documents"/> null leaves it as it is (apps from before the documents send four switches).</summary>
public sealed record UpdateMyPushPreferencesCommand(bool Messages, bool Announcements, bool Matches, bool Reminders, bool? Documents = null) : ICommand<Unit>;

/// <summary>
/// In-process, for other modules (Messaging, Bookings): push a template to players, respecting each one's
/// preferences for <paramref name="Category"/>. Sent in the background; never fails the caller.
/// </summary>
public sealed record SendPushCommand(
    IReadOnlyList<Guid> PlayerIds,
    PushCategory Category,
    string Template,
    IReadOnlyDictionary<string, string> Args,
    IReadOnlyDictionary<string, string> Data) : ICommand<Unit>;
