// Push module (/api/v1/push/me…): this device's token and the player's push preferences.
import '../core/api_client.dart';

class PushPreferences {
  const PushPreferences({
    required this.messages,
    required this.announcements,
    required this.matches,
    required this.reminders,
    this.documents = true,
  });

  factory PushPreferences.fromJson(Map<String, dynamic> json) => PushPreferences(
        messages: json['messages'] as bool,
        announcements: json['announcements'] as bool,
        matches: json['matches'] as bool,
        reminders: json['reminders'] as bool,
        documents: json['documents'] as bool? ?? true,
      );

  final bool messages;
  final bool announcements;
  final bool matches;
  final bool reminders;
  final bool documents;

  PushPreferences copyWith({bool? messages, bool? announcements, bool? matches, bool? reminders, bool? documents}) => PushPreferences(
        messages: messages ?? this.messages,
        announcements: announcements ?? this.announcements,
        matches: matches ?? this.matches,
        reminders: reminders ?? this.reminders,
        documents: documents ?? this.documents,
      );

  Map<String, dynamic> toJson() => {
        'messages': messages,
        'announcements': announcements,
        'matches': matches,
        'reminders': reminders,
        'documents': documents,
      };
}

class PushApi {
  PushApi(this._api);

  final ApiClient _api;

  Future<void> registerDevice(String token, String language) =>
      _api.put<dynamic>('/push/me/devices', data: {'token': token, 'platform': 'android', 'language': language});

  Future<void> removeDevice(String token) => _api.post<dynamic>('/push/me/devices/remove', data: {'token': token});

  Future<PushPreferences> getPreferences() async =>
      PushPreferences.fromJson(await _api.get<Map<String, dynamic>>('/push/me/preferences'));

  Future<void> updatePreferences(PushPreferences preferences) =>
      _api.put<dynamic>('/push/me/preferences', data: preferences.toJson());
}
