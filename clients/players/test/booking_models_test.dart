import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/data/booking_models.dart';

Map<String, dynamic> _seat(int position, String kind, {String? playerId, String? name, bool member = false, double amount = 16.5}) => {
      'position': position,
      'kind': kind,
      'playerId': playerId,
      'name': name,
      'isMember': member,
      'amount': amount,
      'isPriceOverridden': false,
      'payment': 'Due',
      'paidAtUtc': null,
    };

Map<String, dynamic> _booking({String type = 'OpenMatch', double? min = 3.0, double? max = 4.5}) => {
      'id': 'b1',
      'clubId': 'acme',
      'courtId': 'c1',
      'courtName': 'Centrale',
      'date': '2026-10-14',
      'start': '18:30:00',
      'end': '00:00:00',
      'type': type,
      'status': 'Confirmed',
      'organizerPlayerId': 'p1',
      'minLevel': min,
      'maxLevel': max,
      'currency': 'EUR',
      'memberSeatPrice': 13.5,
      'nonMemberSeatPrice': 16.5,
      'total': 63,
      'paid': 0,
      // Out of order on purpose: the model sorts seats by position.
      'seats': [
        _seat(2, 'Empty'),
        _seat(0, 'Player', playerId: 'p1', name: 'Giulia Verdi', member: true, amount: 13.5),
        _seat(3, 'Empty'),
        _seat(1, 'Anonymous', name: 'Marco'),
      ],
      'createdAtUtc': '2026-10-13T08:00:00Z',
      'cancelledAtUtc': null,
      'cancelledBy': null,
      'cancelReason': null,
    };

void main() {
  test('Booking reads the API JSON and sorts the seats', () {
    final b = Booking.fromJson(_booking());
    expect(b.isOpenMatch, isTrue);
    expect(b.isConfirmed, isTrue);
    expect(b.seats.map((s) => s.position), [0, 1, 2, 3]);
    expect(b.occupiedSeats, 2);
    expect(b.hasFreeSeats, isTrue);
    expect(b.seatOf('p1')?.isMember, isTrue);
    expect(b.seats[1].kind, SeatKind.anonymous);
    expect(b.startsAt, DateTime(2026, 10, 14, 18, 30));
    expect(b.total, 63.0);
  });

  test('level range: known level within it, or no range at all', () {
    final ranged = Booking.fromJson(_booking());
    expect(ranged.levelFits(3.5), isTrue);
    expect(ranged.levelFits(4.5), isTrue);
    expect(ranged.levelFits(5.0), isFalse);
    expect(ranged.levelFits(null), isFalse);

    final open = Booking.fromJson(_booking(min: null, max: null));
    expect(open.levelFits(null), isTrue);
  });

  test('times: an end of 00:00 is midnight', () {
    expect(timeRange('22:30:00', '00:00:00'), '22:30–24:00');
    expect(hhmm('08:00:00'), '08:00');
    expect(isoDate(DateTime(2026, 3, 5)), '2026-03-05');
  });

  test('MyBooking and DaySlot read the API JSON', () {
    final mine = MyBooking.fromJson({'clubName': 'Acme Corp', 'myPosition': 0, 'isOrganizer': true, 'booking': _booking()});
    expect(mine.isOrganizer, isTrue);

    final slot = DaySlot.fromJson({
      'start': '17:00:00',
      'end': '18:30:00',
      'isClosed': false,
      'booking': {'id': 'b1', 'type': 'Private', 'occupiedSeats': 4, 'organizerName': null, 'minLevel': null, 'maxLevel': null, 'isMine': false},
    });
    expect(slot.booking!.type, BookingType.private);
    expect(slot.booking!.organizerName, isNull);
  });

  test('a match result reads pairs, sets and the winner from my side', () {
    final result = MatchResult.fromJson({
      'teamA': [0, 2],
      'teamB': [1, 3],
      'sets': [
        {'a': 6, 'b': 4},
        {'a': 3, 'b': 6},
        {'a': 7, 'b': 6},
      ],
      'winner': 'A',
      'status': 'Disputed',
      'submittedByName': 'Mario Rossi',
      'submittedByStaff': false,
      'submittedAtUtc': '2026-10-20T18:00:00Z',
      'confirmDeadlineUtc': '2026-10-21T18:00:00Z',
      'disputedByName': 'Lucia Bianchi',
      'disputeNote': 'No',
    });

    expect(result.status, MatchResultStatus.disputed);
    expect(result.wonBy(2), isTrue);
    expect(result.wonBy(3), isFalse);
    expect(result.scoreFor(0), '6-4 3-6 7-6');
    expect(result.scoreFor(1), '4-6 6-3 6-7');
    expect(result.isConfirmed, isFalse);
  });
}
