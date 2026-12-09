// DTOs of the Bookings API (/api/v1/bookings/me…). Dates are "YYYY-MM-DD" and times "HH:mm:ss",
// club local time; an end of "00:00" means midnight.

import 'models.dart';

double? _toDouble(Object? value) => value == null ? null : (value as num).toDouble();

enum BookingType { private, openMatch }

enum SeatKind { empty, player, anonymous }

/// Who may play: anyone, only men, only women, or two men and two women. The API enforces it.
enum MatchCategory { any, men, women, mixed }

MatchCategory parseCategory(Object? value) => switch (value) {
      'Men' => MatchCategory.men,
      'Women' => MatchCategory.women,
      'Mixed' => MatchCategory.mixed,
      _ => MatchCategory.any,
    };

String matchCategoryName(MatchCategory category) => switch (category) {
      MatchCategory.men => 'Men',
      MatchCategory.women => 'Women',
      MatchCategory.mixed => 'Mixed',
      MatchCategory.any => 'Any',
    };

/// Whether people of these sexes may play together in a match of [category], with the API's rule:
/// men's and women's only one sex, mixed at most two of each; an unknown sex fits only "anyone".
bool categoryAllows(MatchCategory category, Iterable<Gender?> genders) {
  if (category == MatchCategory.any) return true;
  final list = genders.toList();
  if (list.any((g) => g == null)) return false;
  return switch (category) {
    MatchCategory.men => list.every((g) => g == Gender.male),
    MatchCategory.women => list.every((g) => g == Gender.female),
    _ => list.where((g) => g == Gender.male).length <= 2 && list.where((g) => g == Gender.female).length <= 2,
  };
}

BookingType _type(Object? value) => value == 'OpenMatch' ? BookingType.openMatch : BookingType.private;

String bookingTypeName(BookingType type) => type == BookingType.openMatch ? 'OpenMatch' : 'Private';

SeatKind _kind(Object? value) => switch (value) {
      'Player' => SeatKind.player,
      'Anonymous' => SeatKind.anonymous,
      _ => SeatKind.empty,
    };

/// "18:30:00" → "18:30".
String hhmm(String time) => time.substring(0, 5);

/// "18:30:00", "00:00:00" → "18:30–24:00".
String timeRange(String start, String end) {
  final e = hhmm(end);
  return '${hhmm(start)}–${e == '00:00' ? '24:00' : e}';
}

/// "YYYY-MM-DD" (local calendar) of [date].
String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Local DateTime of a club date + time of day.
DateTime atLocal(String date, String time) {
  final d = DateTime.parse(date);
  final parts = time.split(':').map(int.parse).toList();
  return DateTime(d.year, d.month, d.day, parts[0], parts[1]);
}

class BookingSeat {
  const BookingSeat({
    required this.position,
    required this.kind,
    required this.isMember,
    required this.amount,
    required this.paid,
    this.playerId,
    this.name,
    this.gender,
    this.side = PlayingSide.unspecified,
  });

  factory BookingSeat.fromJson(Map<String, dynamic> json) => BookingSeat(
        position: json['position'] as int,
        kind: _kind(json['kind']),
        playerId: json['playerId'] as String?,
        name: json['name'] as String?,
        isMember: json['isMember'] as bool,
        amount: _toDouble(json['amount'])!,
        paid: json['payment'] == 'Paid',
        gender: parseGender(json['gender']),
        side: parseSide(json['side']),
      );

  final int position;
  final SeatKind kind;
  final String? playerId;
  final String? name;
  final bool isMember;
  final double amount;
  final bool paid;
  final Gender? gender;
  final PlayingSide side;

  bool get isEmpty => kind == SeatKind.empty;
}

class Booking {
  const Booking({
    required this.id,
    required this.clubId,
    required this.courtId,
    required this.courtName,
    required this.date,
    required this.start,
    required this.end,
    required this.type,
    required this.isConfirmed,
    required this.currency,
    required this.memberSeatPrice,
    required this.nonMemberSeatPrice,
    required this.total,
    required this.seats,
    this.organizerPlayerId,
    this.minLevel,
    this.maxLevel,
    this.cancelledBy,
    this.cancelReason,
    this.hasStarted = false,
    this.result,
    this.canEnterResult = false,
    this.canReviewResult = false,
    this.category = MatchCategory.any,
    this.wantedSide,
  });

  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
        id: json['id'] as String,
        clubId: json['clubId'] as String,
        courtId: json['courtId'] as String,
        courtName: json['courtName'] as String,
        date: json['date'] as String,
        start: json['start'] as String,
        end: json['end'] as String,
        type: _type(json['type']),
        isConfirmed: json['status'] == 'Confirmed',
        organizerPlayerId: json['organizerPlayerId'] as String?,
        minLevel: _toDouble(json['minLevel']),
        maxLevel: _toDouble(json['maxLevel']),
        currency: json['currency'] as String,
        memberSeatPrice: _toDouble(json['memberSeatPrice'])!,
        nonMemberSeatPrice: _toDouble(json['nonMemberSeatPrice'])!,
        total: _toDouble(json['total'])!,
        seats: (json['seats'] as List).map((s) => BookingSeat.fromJson(s as Map<String, dynamic>)).toList()
          ..sort((a, b) => a.position.compareTo(b.position)),
        cancelledBy: json['cancelledBy'] as String?,
        cancelReason: json['cancelReason'] as String?,
        hasStarted: json['hasStarted'] as bool? ?? false,
        result: json['result'] == null ? null : MatchResult.fromJson(json['result'] as Map<String, dynamic>),
        canEnterResult: json['canEnterResult'] as bool? ?? false,
        canReviewResult: json['canReviewResult'] as bool? ?? false,
        category: parseCategory(json['category']),
        wantedSide: parseWantedSide(json['wantedSide']),
      );

  final String id;
  final String clubId;
  final String courtId;
  final String courtName;
  final String date;
  final String start;
  final String end;
  final BookingType type;
  final bool isConfirmed;
  final String? organizerPlayerId;
  final double? minLevel;
  final double? maxLevel;
  final String currency;
  final double memberSeatPrice;
  final double nonMemberSeatPrice;
  final double total;
  final List<BookingSeat> seats;
  final String? cancelledBy;
  final String? cancelReason;

  /// Decided by the API in the club's time zone: never the device clock, which may be in another zone.
  final bool hasStarted;

  /// The score, once someone entered it.
  final MatchResult? result;

  /// I may enter or correct the result now (the match is over, all 4 seats taken, within 7 days).
  final bool canEnterResult;

  /// I may confirm or contest the pending result (an opponent of who entered it).
  final bool canReviewResult;

  /// Who may play: anyone, men, women, or two men and two women.
  final MatchCategory category;

  /// Open matches: the side the organizer looks for (right or left; null: any). A hint, not a rule.
  final PlayingSide? wantedSide;

  /// The result asks something of me: enter it (none yet) or confirm/contest it.
  bool get resultToDo => isConfirmed && ((canEnterResult && result == null) || canReviewResult);

  bool get isOpenMatch => type == BookingType.openMatch;
  int get occupiedSeats => seats.where((s) => !s.isEmpty).length;
  bool get hasFreeSeats => seats.any((s) => s.isEmpty);
  bool get hasLevelRange => minLevel != null && maxLevel != null;
  DateTime get startsAt => atLocal(date, start);

  BookingSeat? seatOf(String playerId) => seats.where((s) => s.playerId == playerId).firstOrNull;

  /// The player may join: no range, or a known level within it.
  bool levelFits(double? level) =>
      !hasLevelRange || (level != null && level >= minLevel! && level <= maxLevel!);

  /// Sexes of who is in the match now.
  Iterable<Gender?> get occupantGenders => seats.where((s) => !s.isEmpty).map((s) => s.gender);

  /// Someone of sex [gender] may take a seat, as far as the category goes.
  bool categoryFits(Gender? gender) => categoryAllows(category, [...occupantGenders, gender]);

  /// The match asks something of who joins: a level range, a category or a side.
  bool get hasRequirements => hasLevelRange || category != MatchCategory.any || wantedSide != null;

  /// My side is the one looked for (or I play both); unknown sides don't fit.
  bool sideFits(PlayingSide side) => wantedSide == null || side == wantedSide || side == PlayingSide.both;
}

enum MatchResultStatus { pending, disputed, confirmed }

/// Games of one set: pair A, pair B.
class SetScore {
  const SetScore(this.a, this.b);

  factory SetScore.fromJson(Map<String, dynamic> json) => SetScore(json['a'] as int, json['b'] as int);

  final int a;
  final int b;

  Map<String, dynamic> toJson() => {'a': a, 'b': b};
}

/// The score of a played match: pairs as seat positions (0–3), sets with pair A first.
class MatchResult {
  const MatchResult({
    required this.teamA,
    required this.teamB,
    required this.sets,
    required this.winnerIsA,
    required this.status,
    required this.submittedByName,
    required this.submittedByStaff,
    required this.confirmDeadlineUtc,
    this.disputedByName,
    this.disputeNote,
    this.resolvedBy,
  });

  factory MatchResult.fromJson(Map<String, dynamic> json) => MatchResult(
        teamA: (json['teamA'] as List).cast<int>(),
        teamB: (json['teamB'] as List).cast<int>(),
        sets: (json['sets'] as List).map((s) => SetScore.fromJson(s as Map<String, dynamic>)).toList(),
        winnerIsA: json['winner'] == 'A',
        status: switch (json['status']) {
          'Disputed' => MatchResultStatus.disputed,
          'Confirmed' => MatchResultStatus.confirmed,
          _ => MatchResultStatus.pending,
        },
        submittedByName: json['submittedByName'] as String,
        submittedByStaff: json['submittedByStaff'] as bool? ?? false,
        confirmDeadlineUtc: DateTime.parse(json['confirmDeadlineUtc'] as String),
        disputedByName: json['disputedByName'] as String?,
        disputeNote: json['disputeNote'] as String?,
        resolvedBy: json['resolvedBy'] as String?,
      );

  final List<int> teamA;
  final List<int> teamB;
  final List<SetScore> sets;
  final bool winnerIsA;
  final MatchResultStatus status;
  final String submittedByName;
  final bool submittedByStaff;
  final DateTime confirmDeadlineUtc;
  final String? disputedByName;
  final String? disputeNote;

  /// Opponent, Deadline or Staff, once confirmed.
  final String? resolvedBy;

  bool get isConfirmed => status == MatchResultStatus.confirmed;

  /// Whether the seat at [position] is in the winning pair (null if in neither).
  bool? wonBy(int position) {
    if (teamA.contains(position)) return winnerIsA;
    if (teamB.contains(position)) return !winnerIsA;
    return null;
  }

  /// The score from the side of the pair of [position]: "6-4 3-6 7-6".
  String scoreFor(int position) =>
      sets.map((s) => teamB.contains(position) ? '${s.b}-${s.a}' : '${s.a}-${s.b}').join(' ');
}

/// My record over the confirmed results of every club.
class MyMatchStats {
  const MyMatchStats(this.played, this.won, this.lost, this.winPercent);

  factory MyMatchStats.fromJson(Map<String, dynamic> json) => MyMatchStats(
        json['played'] as int,
        json['won'] as int,
        json['lost'] as int,
        (json['winPercent'] as num?)?.toDouble(),
      );

  final int played;
  final int won;
  final int lost;
  final double? winPercent;
}

/// A booking I am part of, with the club's name.
class MyBooking {
  const MyBooking(this.clubName, this.myPosition, this.isOrganizer, this.booking);

  factory MyBooking.fromJson(Map<String, dynamic> json) => MyBooking(
        json['clubName'] as String,
        json['myPosition'] as int,
        json['isOrganizer'] as bool,
        Booking.fromJson(json['booking'] as Map<String, dynamic>),
      );

  final String clubName;
  final int myPosition;
  final bool isOrganizer;
  final Booking booking;
}

class BookingSummary {
  const BookingSummary(this.id, this.type, this.occupiedSeats, this.organizerName, this.minLevel, this.maxLevel, this.isMine,
      {this.category = MatchCategory.any});

  factory BookingSummary.fromJson(Map<String, dynamic> json) => BookingSummary(
        json['id'] as String,
        _type(json['type']),
        json['occupiedSeats'] as int,
        json['organizerName'] as String?,
        _toDouble(json['minLevel']),
        _toDouble(json['maxLevel']),
        json['isMine'] as bool,
        category: parseCategory(json['category']),
      );

  final String id;
  final BookingType type;
  final int occupiedSeats;
  final String? organizerName;
  final double? minLevel;
  final double? maxLevel;
  final bool isMine;
  final MatchCategory category;
}

class DaySlot {
  const DaySlot(this.start, this.end, this.isClosed, this.booking, {this.isPast = false});

  factory DaySlot.fromJson(Map<String, dynamic> json) => DaySlot(
        json['start'] as String,
        json['end'] as String,
        json['isClosed'] as bool,
        json['booking'] == null ? null : BookingSummary.fromJson(json['booking'] as Map<String, dynamic>),
        isPast: json['isPast'] as bool? ?? false,
      );

  final String start;
  final String end;
  final bool isClosed;
  final BookingSummary? booking;

  /// Decided by the API in the club's time zone (a slot can't be booked from its start): never the
  /// device clock, which may be in another time zone.
  final bool isPast;
}

class DayCourt {
  const DayCourt(this.courtId, this.courtName, this.slotDurationMinutes, this.slots);

  factory DayCourt.fromJson(Map<String, dynamic> json) => DayCourt(
        json['courtId'] as String,
        json['courtName'] as String,
        json['slotDurationMinutes'] as int,
        (json['slots'] as List).map((s) => DaySlot.fromJson(s as Map<String, dynamic>)).toList(),
      );

  final String courtId;
  final String courtName;
  final int slotDurationMinutes;
  final List<DaySlot> slots;
}

/// Another player of a club I'm linked to, with levels and my own opinion of them (if any).
class ClubMate {
  const ClubMate(
    this.playerId,
    this.firstName,
    this.lastName,
    this.nickname, {
    this.selfLevel,
    this.peerLevel = const PeerLevel(null, 0),
    this.myRating,
    this.myComment,
    this.photoUrl,
    this.gender,
    this.side = PlayingSide.unspecified,
  });

  factory ClubMate.fromJson(Map<String, dynamic> json) => ClubMate(
        json['playerId'] as String,
        json['firstName'] as String,
        json['lastName'] as String,
        json['nickname'] as String?,
        selfLevel: _toDouble(json['selfLevel']),
        peerLevel: json['peerLevel'] == null
            ? const PeerLevel(null, 0)
            : PeerLevel.fromJson(json['peerLevel'] as Map<String, dynamic>),
        myRating: _toDouble(json['myRating']),
        myComment: json['myComment'] as String?,
        photoUrl: json['photoUrl'] as String?,
        gender: parseGender(json['gender']),
        side: parseSide(json['side']),
      );

  final String playerId;
  final String firstName;
  final String lastName;
  final String? nickname;
  final double? selfLevel;
  final PeerLevel peerLevel;
  final double? myRating;
  final String? myComment;
  final String? photoUrl;
  final Gender? gender;
  final PlayingSide side;

  String get fullName => '$firstName $lastName';
}

/// A club's activity in the last 30 days (no money): matches, court occupancy, players per match.
class ClubActivity {
  const ClubActivity({
    required this.matches,
    required this.openMatches,
    required this.distinctPlayers,
    this.occupancyPercent,
    this.averagePlayers,
  });

  factory ClubActivity.fromJson(Map<String, dynamic> json) => ClubActivity(
        matches: json['matches'] as int,
        openMatches: json['openMatches'] as int,
        distinctPlayers: json['distinctPlayers'] as int,
        occupancyPercent: _toDouble(json['occupancyPercent']),
        averagePlayers: _toDouble(json['averagePlayers']),
      );

  final int matches;
  final int openMatches;
  final int distinctPlayers;
  final double? occupancyPercent;
  final double? averagePlayers;
}
