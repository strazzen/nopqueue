// Messaging module (/api/v1/messaging/me…): conversations with players, matches and clubs, and the
// clubs' announcements. Every write is checked by the API (shared club, link, seat in the match).
import '../core/api_client.dart';

enum ConversationKind { direct, match, club }

ConversationKind _kind(Object? v) => switch (v) {
      'Match' => ConversationKind.match,
      'Club' => ConversationKind.club,
      _ => ConversationKind.direct,
    };

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.kind,
    required this.title,
    required this.unreadCount,
    required this.canWrite,
    this.subtitle,
    this.photoUrl,
    this.clubId,
    this.lastMessageAt,
    this.lastMessagePreview,
  });

  factory ConversationSummary.fromJson(Map<String, dynamic> json) => ConversationSummary(
        id: json['id'] as String,
        kind: _kind(json['kind']),
        title: json['title'] as String,
        subtitle: json['subtitle'] as String?,
        photoUrl: json['photoUrl'] as String?,
        clubId: json['clubId'] as String?,
        lastMessageAt: _date(json['lastMessageAtUtc']),
        lastMessagePreview: json['lastMessagePreview'] as String?,
        unreadCount: json['unreadCount'] as int,
        canWrite: json['canWrite'] as bool,
      );

  final String id;
  final ConversationKind kind;
  final String title;
  final String? subtitle;
  final String? photoUrl;
  final String? clubId;
  final DateTime? lastMessageAt;
  final String? lastMessagePreview;
  final int unreadCount;

  /// False once the rule that allowed writing stopped holding: the history stays readable.
  final bool canWrite;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromClub,
    required this.senderName,
    required this.body,
    required this.sentAt,
    required this.isMine,
    this.senderPhotoUrl,
    this.operatorName,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        fromClub: json['senderKind'] == 'Club',
        senderName: json['senderName'] as String,
        senderPhotoUrl: json['senderPhotoUrl'] as String?,
        operatorName: json['operatorName'] as String?,
        body: json['body'] as String,
        sentAt: DateTime.parse(json['sentAtUtc'] as String),
        isMine: json['isMine'] as bool,
      );

  final String id;
  final bool fromClub;
  final String senderName;
  final String? senderPhotoUrl;
  final String? operatorName;
  final String body;
  final DateTime sentAt;
  final bool isMine;
}

/// A club's announcement. [body] is its plain text (list preview); [bodyHtml] the formatted text written
/// with the dashboard editor (null for the older plain-text announcements), whose images and [coverImageUrl]
/// may be server-relative paths to complete with [assetUrl].
class Announcement {
  const Announcement({
    required this.id,
    required this.clubName,
    required this.title,
    required this.body,
    required this.membersOnly,
    required this.publishedAt,
    required this.isRead,
    this.bodyHtml,
    this.coverImageUrl,
    this.actionLabel,
    this.actionUrl,
    this.editedAt,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        id: json['id'] as String,
        clubName: json['clubName'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        membersOnly: json['audience'] == 'Members',
        publishedAt: DateTime.parse(json['publishedAtUtc'] as String),
        isRead: json['isRead'] as bool,
        bodyHtml: json['bodyHtml'] as String?,
        coverImageUrl: json['coverImageUrl'] as String?,
        actionLabel: json['actionLabel'] as String?,
        actionUrl: json['actionUrl'] as String?,
        editedAt: json['editedAtUtc'] == null ? null : DateTime.parse(json['editedAtUtc'] as String),
      );

  final String id;
  final String clubName;
  final String title;
  final String body;
  final bool membersOnly;
  final DateTime publishedAt;
  final bool isRead;
  final String? bodyHtml;
  final String? coverImageUrl;
  final String? actionLabel;
  final String? actionUrl;
  final DateTime? editedAt;

  bool get hasButton => (actionLabel?.isNotEmpty ?? false) && (actionUrl?.isNotEmpty ?? false);
}

class UnreadCounts {
  const UnreadCounts(this.conversations, this.announcements);

  factory UnreadCounts.fromJson(Map<String, dynamic> json) =>
      UnreadCounts(json['conversations'] as int, json['announcements'] as int);

  static const none = UnreadCounts(0, 0);

  final int conversations;
  final int announcements;

  int get total => conversations + announcements;
}

class MessagingApi {
  MessagingApi(this._api);

  final ApiClient _api;
  static const _base = '/messaging/me';

  Future<List<ConversationSummary>> listConversations() async => (await _api.get<List<dynamic>>('$_base/conversations'))
      .map((c) => ConversationSummary.fromJson(c as Map<String, dynamic>))
      .toList();

  /// Newest first.
  Future<List<ChatMessage>> getMessages(String conversationId) async =>
      (await _api.get<List<dynamic>>('$_base/conversations/$conversationId/messages', query: {'take': 100}))
          .map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
          .toList();

  Future<void> send(String conversationId, String body) =>
      _api.post<dynamic>('$_base/conversations/$conversationId/messages', data: {'body': body});

  Future<void> markRead(String conversationId) => _api.post<dynamic>('$_base/conversations/$conversationId/read');

  Future<String> startDirect(String playerId) async => await _api.post<dynamic>('$_base/direct/$playerId') as String;

  Future<String> startClub(String clubId) async =>
      await _api.post<dynamic>('$_base/clubs/${Uri.encodeComponent(clubId)}/conversation') as String;

  Future<String> startMatch(String bookingId) async => await _api.post<dynamic>('$_base/bookings/$bookingId/conversation') as String;

  Future<List<Announcement>> listAnnouncements() async => (await _api.get<List<dynamic>>('$_base/announcements'))
      .map((a) => Announcement.fromJson(a as Map<String, dynamic>))
      .toList();

  Future<void> markAnnouncementsRead() => _api.post<dynamic>('$_base/announcements/read');

  Future<UnreadCounts> unread() async => UnreadCounts.fromJson(await _api.get<Map<String, dynamic>>('$_base/unread'));
}
