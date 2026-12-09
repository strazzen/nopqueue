import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/push.dart';

void main() {
  test('a tapped push opens the screen of its kind', () {
    expect(PushTarget.fromData({'kind': 'conversation', 'id': 'c1'})!.route, '/chat/c1');
    expect(PushTarget.fromData({'kind': 'announcement', 'id': 'a1'})!.route, '/announcement/a1');
    expect(PushTarget.fromData({'kind': 'booking', 'id': 'b1'})!.route, '/play/booking/b1');
    expect(PushTarget.fromData({'kind': 'other', 'id': 'x'})!.route, isNull);
    expect(PushTarget.fromData({'kind': 'booking'}), isNull);
  });

  test('without Firebase values pushes are off', () {
    expect(PushConfig.enabled, isFalse);
  });
}
