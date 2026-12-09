namespace FSH.Modules.Push.Contracts;

/// <summary>
/// Templates of the pushes, rendered by the Push module in the device's language. Arguments by template:
/// message.direct (name, text) · message.match (court, date, time, name, text) · message.club (club, text) ·
/// announcement (club, title, text) · match.joined / match.left (name, count, court, date, time) ·
/// match.full / match.cancelled / match.added / match.reminder (court, date, time, club) ·
/// match.result / match.result.confirmed (winners, score, court, date, time, club) · match.result.disputed (name, court, date, time, club) ·
/// document.expiring (document, expires, days) · document.approved (document, club) · document.rejected (document, club, reason).
/// Dates are "yyyy-MM-dd", times "HH:mm".
/// </summary>
public static class PushTemplates
{
    public const string MessageDirect = "message.direct";
    public const string MessageMatch = "message.match";
    public const string MessageClub = "message.club";
    public const string Announcement = "announcement";
    public const string AnnouncementUpdated = "announcement.updated";
    public const string MatchJoined = "match.joined";
    public const string MatchLeft = "match.left";
    public const string MatchFull = "match.full";
    public const string MatchCancelled = "match.cancelled";
    public const string MatchAdded = "match.added";
    public const string MatchReminder = "match.reminder";
    public const string MatchResult = "match.result";
    public const string MatchResultDisputed = "match.result.disputed";
    public const string MatchResultConfirmed = "match.result.confirmed";
    public const string DocumentExpiring = "document.expiring";
    public const string DocumentApproved = "document.approved";
    public const string DocumentRejected = "document.rejected";

    /// <summary>Data keys the app reads to open the right screen on tap.</summary>
    public const string KindKey = "kind";
    public const string IdKey = "id";
    public const string KindConversation = "conversation";
    public const string KindAnnouncement = "announcement";
    public const string KindBooking = "booking";
    public const string KindDocuments = "documents";
}
