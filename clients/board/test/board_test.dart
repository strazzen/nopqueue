import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_board/core/models.dart';
import 'package:nopqueue_board/core/strings.dart';

void main() {
  test('the number is spoken as a number, with the counter', () {
    expect(BoardStrings.of('it-IT').announcement('A003', 'Sportello 1'), 'Numero A 3, Sportello 1');
    expect(BoardStrings.of('it-IT').announcement('B120', 'Ambulatorio 2'), 'Numero B 120, Ambulatorio 2');
    expect(BoardStrings.of('en-GB').announcement('C010', 'Desk 4'), 'Number C 10, please go to Desk 4');
  });

  test('board state parses the API payload (enums as strings)', () {
    final state = BoardState.fromJson({
      'siteId': 's',
      'siteName': 'Poliambulatorio Centro',
      'boardName': 'TV sala attesa',
      'current': [
        {
          'ticketId': 't1',
          'number': 'A003',
          'counterId': 'c1',
          'counterName': 'Ambulatorio 1',
          'counterKind': 'Room',
          'calledAtUtc': '2026-12-07T09:51:51.472204Z',
          'recallCount': 1,
        }
      ],
      'recent': [],
      'services': [
        {'id': 'x', 'code': 'A', 'name': 'Accettazione', 'waiting': 2}
      ],
      'settings': {
        'voiceEnabled': true,
        'voiceLanguage': 'it-IT',
        'chimeEnabled': true,
        'voiceRepeat': 2,
        'counterIds': [],
        'serviceIds': []
      },
      'serverTimeUtc': '2026-12-07T09:51:51.6280009Z',
      'utcOffsetMinutes': 60,
    });
    expect(state.current.single.isRoom, isTrue);
    expect(state.current.single.key, 't1:1');
    expect(state.settings.voiceRepeat, 2);
    expect(state.utcOffsetMinutes, 60);
    expect(state.services.single.waiting, 2);
  });

  test('the panel title follows what is called: desks, rooms or both', () {
    final s = BoardStrings.of('it-IT');
    expect(s.calledAt([false, false]), 'Agli sportelli');
    expect(s.calledAt([true]), 'Negli ambulatori');
    expect(s.calledAt([true, false]), 'Sportelli e ambulatori');
  });
}
