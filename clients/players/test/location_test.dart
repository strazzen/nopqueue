import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/location.dart';
import 'package:nopqueue_players/data/models.dart';

void main() {
  test('distanceKm measures the straight line between two points', () {
    const cassino = GeoPoint(41.4921, 13.8318);
    const rome = GeoPoint(41.9028, 12.4964);
    expect(distanceKm(cassino, rome), closeTo(120, 3));
    expect(distanceKm(cassino, cassino), 0);
  });

  test('a club of the search carries its position when the staff set it', () {
    final withPosition = ClubDirectoryEntry.fromJson({
      'clubId': 'acme',
      'name': 'Acme Corp',
      'isLinked': true,
      'city': 'Cassino',
      'latitude': 41.4921,
      'longitude': 13.8318,
    });
    expect(withPosition.hasPosition, isTrue);
    expect(withPosition.latitude, 41.4921);

    final without = ClubDirectoryEntry.fromJson({'clubId': 'globex', 'name': 'Globex', 'isLinked': false});
    expect(without.hasPosition, isFalse);
  });
}
