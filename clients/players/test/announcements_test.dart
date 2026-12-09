import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/push.dart';
import 'package:nopqueue_players/data/messaging.dart';

void main() {
  test('A formatted announcement carries its HTML, cover and button', () {
    final a = Announcement.fromJson({
      'id': 'a1',
      'clubId': 'acme',
      'clubName': 'Acme',
      'title': 'Torneo di Natale',
      'body': 'Sabato 20 dicembre',
      'audience': 'Members',
      'operatorName': 'Staff',
      'publishedAtUtc': '2026-11-25T10:00:00Z',
      'isRead': false,
      'bodyHtml': '<h2>Sabato 20 dicembre</h2>',
      'coverImageUrl': '/tenants/acme/clubannouncement/cover.png',
      'actionLabel': 'Iscriviti',
      'actionUrl': 'https://nopqueue.tech/torneo',
      'isPublished': true,
      'editedAtUtc': '2026-11-25T11:00:00Z',
    });
    expect(a.membersOnly, isTrue);
    expect(a.bodyHtml, '<h2>Sabato 20 dicembre</h2>');
    expect(a.coverImageUrl, '/tenants/acme/clubannouncement/cover.png');
    expect(a.hasButton, isTrue);
    expect(a.editedAt, DateTime.utc(2026, 11, 25, 11));
  });

  test('An older plain-text announcement still reads', () {
    final a = Announcement.fromJson({
      'id': 'a2',
      'clubName': 'Acme',
      'title': 'Chiusura',
      'body': 'Lunedì chiusi',
      'audience': 'AllLinked',
      'publishedAtUtc': '2026-11-01T10:00:00Z',
      'isRead': true,
    });
    expect(a.bodyHtml, isNull);
    expect(a.coverImageUrl, isNull);
    expect(a.hasButton, isFalse);
    expect(a.editedAt, isNull);
  });

  test('An announcement push opens the announcement', () {
    expect(const PushTarget('announcement', 'a1').route, '/announcement/a1');
  });
}
