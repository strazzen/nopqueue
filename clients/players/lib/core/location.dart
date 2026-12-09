import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

/// A point on the map, in degrees.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

/// Why the phone's position is not available.
enum LocationProblem { serviceOff, denied, deniedForever, unavailable }

/// The phone's approximate position, or why there is none. It stays on the phone: distances are
/// computed here, the server never receives it.
class MyLocation {
  const MyLocation.at(GeoPoint this.point) : problem = null;

  const MyLocation.none(LocationProblem this.problem) : point = null;

  final GeoPoint? point;
  final LocationProblem? problem;
}

/// The position for the distances to the clubs. Asks the permission the first time (approximate
/// location is enough); a recent last known position avoids waiting for a fix.
final myLocationProvider = FutureProvider<MyLocation>((ref) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return const MyLocation.none(LocationProblem.serviceOff);
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.deniedForever) return const MyLocation.none(LocationProblem.deniedForever);
    if (permission == LocationPermission.denied) return const MyLocation.none(LocationProblem.denied);

    final last = await Geolocator.getLastKnownPosition();
    if (last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 30)) {
      return MyLocation.at(GeoPoint(last.latitude, last.longitude));
    }
    return MyLocation.at(await _currentPosition());
  } catch (_) {
    return const MyLocation.none(LocationProblem.unavailable);
  }
});

/// The phone's usual location service first; on Android, if it fails (e.g. the player declined Google's
/// "Location Accuracy"), Android's own location manager. Approximate accuracy is enough.
Future<GeoPoint> _currentPosition() async {
  const timeLimit = Duration(seconds: 15);
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: timeLimit),
    );
    return GeoPoint(p.latitude, p.longitude);
  } catch (_) {
    if (defaultTargetPlatform != TargetPlatform.android) rethrow;
    final p = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(accuracy: LocationAccuracy.low, forceLocationManager: true, timeLimit: timeLimit),
    );
    return GeoPoint(p.latitude, p.longitude);
  }
}

/// Straight-line distance in km (haversine).
double distanceKm(GeoPoint a, GeoPoint b) {
  const earthRadiusKm = 6371.0;
  double rad(double degrees) => degrees * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLon = rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(h)));
}

/// "850 m", "3,2 km", "25 km" in the app's language.
String formatDistance(BuildContext context, double km) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  if (km < 1) return '${(km * 1000 / 50).round() * 50} m';
  return '${NumberFormat(km < 10 ? '0.0' : '0', locale).format(km)} km';
}
