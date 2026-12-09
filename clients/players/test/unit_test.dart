import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/api_exception.dart';
import 'package:nopqueue_players/core/assets.dart';
import 'package:nopqueue_players/data/booking_models.dart';
import 'package:nopqueue_players/data/messaging.dart';
import 'package:nopqueue_players/data/models.dart';
import 'package:nopqueue_players/features/clubs/club_players_page.dart';
import 'package:nopqueue_players/l10n/app_localizations_it.dart';
import 'package:nopqueue_players/widgets/common.dart';

DioException _problem(int status, Object data) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: status, data: data),
    );

void main() {
  group('ApiException', () {
    test('uses the ProblemDetails detail', () {
      final e = ApiException.from(_problem(409, {'title': 'Conflict', 'detail': 'You are already linked to this club.'}));
      expect(e.statusCode, 409);
      expect(e.message, 'You are already linked to this club.');
    });

    test('joins validation errors (map of field → messages)', () {
      final e = ApiException.from(_problem(400, {
        'title': 'Validation error',
        'errors': {'Phone': ['Phone is required.'], 'FirstName': ['First name is required.']},
      }));
      expect(e.message, 'Phone is required.\nFirst name is required.');
    });

    test('network failures have no status and no message', () {
      final e = ApiException.from(DioException(requestOptions: RequestOptions(path: '/x')));
      expect(e.isNetwork, isTrue);
      expect(e.message, isNull);
    });
  });

  group('Validators', () {
    final l10n = AppLocalizationsIt();

    test('email', () {
      expect(Validators.email(l10n, 'mario@nopqueue.app'), isNull);
      expect(Validators.email(l10n, 'mario'), l10n.invalidEmail);
      expect(Validators.email(l10n, ' '), l10n.required);
    });

    test('new password follows the API rules (10+, upper, lower, digit)', () {
      expect(Validators.newPassword(l10n, 'Padel2026ok'), isNull);
      expect(Validators.newPassword(l10n, 'Padel2026'), l10n.passwordTooWeak);   // 9 chars
      expect(Validators.newPassword(l10n, 'padel2026ok'), l10n.passwordTooWeak); // no upper
      expect(Validators.newPassword(l10n, 'PadelPadelX'), l10n.passwordTooWeak); // no digit
    });
  });

  test('level names follow the club scale', () {
    final l10n = AppLocalizationsIt();
    expect(levelName(l10n, 1.0), 'Principiante base');
    expect(levelName(l10n, 2.0), 'Principiante avanzato');
    expect(levelName(l10n, 2.5), 'Intermedio base');
    expect(levelName(l10n, 3.0), 'Intermedio pieno');
    expect(levelName(l10n, 3.5), 'Intermedio avanzato');
    expect(levelName(l10n, 4.5), 'Avanzato pieno');
    expect(levelName(l10n, 5.0), 'Agonista base');
    expect(levelName(l10n, 7.0), 'Pro avanzato');
    expect(levelText(l10n, 3.0), '3.0 · Intermedio pieno');
    expect(levelText(l10n, null), 'Non indicato');
  });

  test('MyClub reads the API JSON', () {
    final club = MyClub.fromJson({
      'clubId': 'acme',
      'clubName': 'Acme Corp',
      'status': 'Active',
      'shareEmail': true,
      'shareFederationCards': false,
      'clubLevel': 3.5,
      'membershipType': 'Annuale',
      'membershipValidUntil': '2026-12-31',
      'isMember': true,
      'linkedAtUtc': '2026-10-06T10:00:00Z',
    });
    expect(club.isActive, isTrue);
    expect(club.clubLevel, 3.5);
    expect(club.membershipValidUntil, DateTime(2026, 12, 31));
  });

  test('FederationCard writes DateOnly as YYYY-MM-DD', () {
    final json = FederationCard(federation: 'FITP', number: '123', validUntil: DateTime(2027, 3, 5)).toJson();
    expect(json['validUntil'], '2027-03-05');
  });

  test('PlayerRating reads a signed opinion', () {
    final r = PlayerRating.fromJson({
      'raterPlayerId': 'p1',
      'raterFirstName': 'Lucia',
      'raterLastName': 'Bianchi',
      'raterNickname': null,
      'level': 4,
      'comment': 'Forte a rete',
      'updatedAtUtc': '2026-10-14T08:00:00Z',
    });
    expect(r.raterName, 'Lucia Bianchi');
    expect(r.level, 4.0);
    expect(r.comment, 'Forte a rete');
  });

  test('ClubMate reads levels and my opinion', () {
    final m = ClubMate.fromJson({
      'playerId': 'p2',
      'firstName': 'Mario',
      'lastName': 'Rossi',
      'nickname': 'Il Muro',
      'selfLevel': 3.5,
      'peerLevel': {'average': 4.0, 'count': 2},
      'myRating': 4.5,
      'myComment': null,
    });
    expect(m.peerLevel.count, 2);
    expect(m.myRating, 4.5);
    expect(m.myComment, isNull);
  });

  test('Players search matches names in any order, or the declared level', () {
    const mario = ClubMate('p2', 'Mario', 'Rossi', 'Il Muro', selfLevel: 3.5);
    expect(matesSearchMatches(mario, ''), isTrue);
    expect(matesSearchMatches(mario, 'rossi mario'), isTrue);
    expect(matesSearchMatches(mario, 'muro'), isTrue);
    expect(matesSearchMatches(mario, 'bianchi'), isFalse);
    expect(matesSearchMatches(mario, '3,5'), isTrue);
    expect(matesSearchMatches(mario, '4'), isFalse);
  });

  test('ClubCard reads the public card with gallery and counts', () {
    final card = ClubCard.fromJson({
      'profile': {
        'clubId': 'acme',
        'clubName': 'Acme Corp',
        'description': 'Quattro campi coperti',
        'address': 'Via dello Sport 10',
        'city': 'Cassino',
        'phone': null,
        'website': null,
        'latitude': 41.4921,
        'longitude': 13.8318,
        'media': [
          {'id': 'm1', 'kind': 'Photo', 'url': '/tenants/acme/a.png', 'caption': null, 'isCover': true, 'sortOrder': 0},
          {'id': 'm2', 'kind': 'VideoLink', 'url': 'https://youtu.be/abc', 'caption': 'Tour', 'isCover': false, 'sortOrder': 1},
        ],
      },
      'linkedPlayers': 9,
      'members': 2,
      'isLinked': false,
    });
    expect(card.hasPosition, isTrue);
    expect(card.photos.length, 1);
    expect(card.media[1].kind, ClubMediaKind.videoLink);
    expect(card.linkedPlayers, 9);
  });

  test('Asset and upload URLs resolve against the API in development', () {
    expect(assetUrl('/tenants/acme/a.png'), endsWith('/tenants/acme/a.png'));
    expect(assetUrl('/tenants/acme/a.png'), startsWith('http'));
    expect(assetUrl('https://cdn.example/a.png'), 'https://cdn.example/a.png');
    expect(assetUrl(null), isNull);
    expect(uploadUrl('local://upload/abc'), endsWith('/local-upload/abc'));
    expect(uploadUrl('https://s3.example/put'), 'https://s3.example/put');
  });

  test('Messaging models read conversations, club messages and badges', () {
    final c = ConversationSummary.fromJson({
      'id': 'c1', 'kind': 'Match', 'title': 'Centrale · 2026-10-15 09:30', 'subtitle': 'Acme Corp', 'photoUrl': null,
      'clubId': 'acme', 'bookingId': 'b1', 'otherPlayerId': null, 'lastMessageAtUtc': '2026-10-14T09:00:00Z',
      'lastMessagePreview': 'Porto le palline', 'unreadCount': 2, 'canWrite': false,
    });
    expect(c.kind, ConversationKind.match);
    expect(c.canWrite, isFalse);
    final m = ChatMessage.fromJson({
      'id': 'm1', 'conversationId': 'c1', 'senderKind': 'Club', 'senderPlayerId': null, 'senderName': 'Acme Corp',
      'senderPhotoUrl': null, 'operatorName': 'ACME Admin', 'body': 'Ciao', 'sentAtUtc': '2026-10-14T09:00:00Z', 'isMine': false,
    });
    expect(m.fromClub, isTrue);
    expect(m.operatorName, 'ACME Admin');
    expect(UnreadCounts.fromJson({'conversations': 2, 'announcements': 1}).total, 3);
  });

  group('Match categories', () {
    test('follow the API rule: one sex, or at most two of each in a mixed match', () {
      const m = Gender.male, f = Gender.female;
      expect(categoryAllows(MatchCategory.any, [null, m, f]), isTrue);
      expect(categoryAllows(MatchCategory.men, [m, m, m]), isTrue);
      expect(categoryAllows(MatchCategory.men, [m, f]), isFalse);
      expect(categoryAllows(MatchCategory.women, [f, null]), isFalse);
      expect(categoryAllows(MatchCategory.mixed, [m, m, f, f]), isTrue);
      expect(categoryAllows(MatchCategory.mixed, [m, m, m]), isFalse);
    });

    test('a booking reads its category and the sex of each seat', () {
      Map<String, dynamic> seat(int position, String kind, String? gender) => {
            'position': position, 'kind': kind, 'isMember': false, 'amount': 10, 'payment': 'Due', 'gender': gender,
          };
      final booking = Booking.fromJson({
        'id': 'b', 'clubId': 'acme', 'courtId': 'c', 'courtName': 'Centrale', 'date': '2030-06-10',
        'start': '18:00:00', 'end': '19:30:00', 'type': 'OpenMatch', 'status': 'Confirmed', 'currency': 'EUR',
        'memberSeatPrice': 10, 'nonMemberSeatPrice': 12, 'total': 44, 'category': 'Mixed',
        'seats': [seat(0, 'Player', 'Male'), seat(1, 'Anonymous', 'Male'), seat(2, 'Player', 'Female'), seat(3, 'Empty', null)],
      });

      expect(booking.category, MatchCategory.mixed);
      expect(booking.hasRequirements, isTrue);
      expect(booking.categoryFits(Gender.female), isTrue);
      expect(booking.categoryFits(Gender.male), isFalse);
      expect(booking.categoryFits(null), isFalse);
      expect(matchCategoryName(MatchCategory.women), 'Women');
    });

    test('the profile sends and reads the sex', () {
      expect(const ProfileInput(firstName: 'A', lastName: 'B', phone: '1', gender: Gender.female).toJson()['gender'], 'Female');
      expect(parseGender('Male'), Gender.male);
      expect(parseGender(null), isNull);
    });
  });

  group('Playing side', () {
    test('is read, sent, and fits the side an open match looks for', () {
      expect(parseSide('Left'), PlayingSide.left);
      expect(parseSide(null), PlayingSide.unspecified);
      expect(parseWantedSide('Both'), isNull);
      expect(const ProfileInput(firstName: 'A', lastName: 'B', phone: '1', side: PlayingSide.both).toJson()['side'], 'Both');

      final booking = Booking.fromJson({
        'id': 'b', 'clubId': 'acme', 'courtId': 'c', 'courtName': 'Centrale', 'date': '2030-06-10',
        'start': '18:00:00', 'end': '19:30:00', 'type': 'OpenMatch', 'status': 'Confirmed', 'currency': 'EUR',
        'memberSeatPrice': 10, 'nonMemberSeatPrice': 12, 'total': 44, 'wantedSide': 'Left',
        'seats': [
          {'position': 0, 'kind': 'Player', 'isMember': false, 'amount': 10, 'payment': 'Due', 'side': 'Right'},
        ],
      });
      expect(booking.wantedSide, PlayingSide.left);
      expect(booking.seats.first.side, PlayingSide.right);
      expect(booking.hasRequirements, isTrue);
      expect(booking.sideFits(PlayingSide.left), isTrue);
      expect(booking.sideFits(PlayingSide.both), isTrue);
      expect(booking.sideFits(PlayingSide.right), isFalse);
      expect(booking.sideFits(PlayingSide.unspecified), isFalse);
    });
  });

  test('A blocked account deletion lists the matches to settle', () {
    final result = AccountDeletionResult.fromJson({
      'deleted': false,
      'invalidCredentials': false,
      'blocks': [
        {'kind': 'Organizer', 'clubId': 'acme', 'clubName': 'Acme', 'date': '2026-11-10', 'start': '08:00:00'},
        {'kind': 'TooLate', 'clubId': 'acme', 'clubName': 'Acme', 'date': '2026-11-06', 'start': '10:30:00'},
      ],
    });
    expect(result.deleted, isFalse);
    expect(result.blocks.map((b) => b.isOrganizer), [true, false]);
  });
}
