import 'dart:convert';

import '../core/api_client.dart';
import 'booking_models.dart';
import 'models.dart';

/// Player side of the Bookings module (/bookings/me…, players tenant).
class BookingsApi {
  BookingsApi(this._api);

  final ApiClient _api;

  static String _club(String clubId) => Uri.encodeComponent(clubId);

  /// Upcoming bookings; with [includePast] every booking of mine, most recent first (cancelled included).
  Future<List<MyBooking>> listMyBookings({bool includePast = false}) async =>
      (await _api.get<List<dynamic>>('/bookings/me', query: includePast ? {'includePast': 'true'} : null))
          .map((b) => MyBooking.fromJson(b as Map<String, dynamic>))
          .toList();

  /// One of my bookings, whatever its date or status.
  Future<MyBooking> getMyBooking(String bookingId) async =>
      MyBooking.fromJson(await _api.get<Map<String, dynamic>>('/bookings/me/$bookingId'));

  /// Enters or corrects the score: pairs as seat positions, sets with pair A first.
  Future<void> setResult(String bookingId, List<int> teamA, List<int> teamB, List<SetScore> sets) =>
      _api.put<dynamic>('/bookings/me/$bookingId/result', data: {
        'teamA': teamA,
        'teamB': teamB,
        'sets': sets.map((s) => s.toJson()).toList(),
      });

  Future<void> confirmResult(String bookingId) => _api.post<dynamic>('/bookings/me/$bookingId/result/confirm');

  Future<void> disputeResult(String bookingId, String? note) =>
      _api.post<dynamic>('/bookings/me/$bookingId/result/dispute', data: {'note': note});

  Future<MyMatchStats> getStats() async => MyMatchStats.fromJson(await _api.get<Map<String, dynamic>>('/bookings/me/stats'));

  Future<List<DayCourt>> getClubDay(String clubId, String date) async {
    final data = await _api.get<Map<String, dynamic>>('/bookings/me/clubs/${_club(clubId)}/day', query: {'date': date});
    return (data['courts'] as List).map((c) => DayCourt.fromJson(c as Map<String, dynamic>)).toList();
  }

  Future<List<Booking>> listOpenMatches(String clubId) async =>
      (await _api.get<List<dynamic>>('/bookings/me/clubs/${_club(clubId)}/open-matches'))
          .map((b) => Booking.fromJson(b as Map<String, dynamic>))
          .toList();

  /// Returns the new booking's id.
  Future<String> book({
    required String clubId,
    required String courtId,
    required String date,
    required String start,
    required BookingType type,
    double? minLevel,
    double? maxLevel,
    MatchCategory category = MatchCategory.any,
    PlayingSide? wantedSide,
  }) =>
      _api.post<dynamic>('/bookings/me/clubs/${_club(clubId)}', data: {
        'courtId': courtId,
        'date': date,
        'start': hhmm(start),
        'type': bookingTypeName(type),
        'minLevel': minLevel,
        'maxLevel': maxLevel,
        'category': matchCategoryName(category),
        'wantedSide': wantedSide == null ? null : sideName(wantedSide),
      }).then(_guid);

  /// The API answers a bare JSON string (`"…"`); asked for a String, dio hands it over undecoded.
  static String _guid(Object? body) {
    final text = '$body'.trim();
    return text.startsWith('"') ? jsonDecode(text) as String : text;
  }

  Future<void> join(String bookingId) => _api.post<dynamic>('/bookings/me/$bookingId/join');

  Future<void> leave(String bookingId) => _api.post<dynamic>('/bookings/me/$bookingId/leave');

  Future<void> cancel(String bookingId) => _api.post<dynamic>('/bookings/me/$bookingId/cancel');

  /// As organizer: a club mate ([playerId]) or a guest without an account ([guestName], optional, and
  /// [guestGender], needed in a men's, women's or mixed match).
  Future<void> setSeat(String bookingId, int position, {String? playerId, String? guestName, Gender? guestGender}) =>
      _api.put<dynamic>('/bookings/me/$bookingId/seats/$position', data: {
        'playerId': playerId,
        'anonymousName': guestName,
        'anonymousGender': guestGender == null ? null : genderName(guestGender),
      });

  /// As organizer, before the start: who may play (refused if the players already in don't fit).
  Future<void> setCategory(String bookingId, MatchCategory category) =>
      _api.put<dynamic>('/bookings/me/$bookingId/category', data: {'category': matchCategoryName(category)});

  /// As organizer of an open match, before the start: the side looked for (null: any).
  Future<void> setWantedSide(String bookingId, PlayingSide? side) =>
      _api.put<dynamic>('/bookings/me/$bookingId/wanted-side', data: {'wantedSide': side == null ? null : sideName(side)});

  /// A club's activity in the last 30 days (any club, linked or not).
  Future<ClubActivity> getClubActivity(String clubId) async => ClubActivity.fromJson(
      await _api.get<Map<String, dynamic>>('/bookings/me/clubs/${Uri.encodeComponent(clubId)}/activity'));

  Future<List<ClubMate>> listClubMates(String clubId) async =>
      (await _api.get<List<dynamic>>('/members/me/clubs/${_club(clubId)}/players'))
          .map((m) => ClubMate.fromJson(m as Map<String, dynamic>))
          .toList();
}
