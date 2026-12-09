// DTOs of the Members API (/api/v1/members), as JSON (camelCase; enums by name).

double? _toDouble(Object? value) => value == null ? null : (value as num).toDouble();
DateTime? _toDate(Object? value) => value == null ? null : DateTime.parse(value as String);

class FederationCard {
  const FederationCard({required this.federation, required this.number, this.validUntil});

  factory FederationCard.fromJson(Map<String, dynamic> json) => FederationCard(
        federation: json['federation'] as String,
        number: json['number'] as String,
        validUntil: _toDate(json['validUntil']),
      );

  final String federation;
  final String number;
  final DateTime? validUntil;

  Map<String, dynamic> toJson() => {
        'federation': federation,
        'number': number,
        'validUntil': validUntil == null ? null : _dateOnly(validUntil!),
      };
}

/// "YYYY-MM-DD" for DateOnly fields.
String _dateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class PeerLevel {
  const PeerLevel(this.average, this.count);

  factory PeerLevel.fromJson(Map<String, dynamic> json) =>
      PeerLevel(_toDouble(json['average']), json['count'] as int);

  final double? average;
  final int count;
}

/// The player's sex, for men's, women's and mixed matches.
enum Gender { male, female }

Gender? parseGender(Object? value) => switch (value) {
      'Male' => Gender.male,
      'Female' => Gender.female,
      _ => null,
    };

String genderName(Gender gender) => gender == Gender.male ? 'Male' : 'Female';

/// Side of the court the player plays on (padel).
enum PlayingSide { unspecified, right, left, both }

PlayingSide parseSide(Object? value) => switch (value) {
      'Right' => PlayingSide.right,
      'Left' => PlayingSide.left,
      'Both' => PlayingSide.both,
      _ => PlayingSide.unspecified,
    };

/// Null for "any" (used for the side an open match looks for).
PlayingSide? parseWantedSide(Object? value) => switch (value) {
      'Right' => PlayingSide.right,
      'Left' => PlayingSide.left,
      _ => null,
    };

String sideName(PlayingSide side) => switch (side) {
      PlayingSide.right => 'Right',
      PlayingSide.left => 'Left',
      PlayingSide.both => 'Both',
      PlayingSide.unspecified => 'Unspecified',
    };

class PlayerProfile {
  const PlayerProfile({
    required this.playerId,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.peerLevel,
    required this.federationCards,
    this.nickname,
    this.contactEmail,
    this.selfLevel,
    this.photoUrl,
    this.gender,
    this.side = PlayingSide.unspecified,
  });

  factory PlayerProfile.fromJson(Map<String, dynamic> json) => PlayerProfile(
        playerId: json['playerId'] as String,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        nickname: json['nickname'] as String?,
        phone: json['phone'] as String,
        contactEmail: json['contactEmail'] as String?,
        selfLevel: _toDouble(json['selfLevel']),
        peerLevel: PeerLevel.fromJson(json['peerLevel'] as Map<String, dynamic>),
        federationCards: (json['federationCards'] as List)
            .map((c) => FederationCard.fromJson(c as Map<String, dynamic>))
            .toList(),
        photoUrl: json['photoUrl'] as String?,
        gender: parseGender(json['gender']),
        side: parseSide(json['side']),
      );

  final String playerId;
  final String firstName;
  final String lastName;
  final String? nickname;
  final String phone;
  final String? contactEmail;
  final double? selfLevel;
  final PeerLevel peerLevel;
  final List<FederationCard> federationCards;
  final String? photoUrl;

  /// Null only for profiles created before the app asked it: the app asks it at the next access.
  final Gender? gender;
  final PlayingSide side;

  String get fullName => '$firstName $lastName';
}

/// An opinion another player gave me: signed, so I see who gave it.
class PlayerRating {
  const PlayerRating({
    required this.raterPlayerId,
    required this.raterFirstName,
    required this.raterLastName,
    required this.level,
    required this.updatedAtUtc,
    this.raterNickname,
    this.comment,
  });

  factory PlayerRating.fromJson(Map<String, dynamic> json) => PlayerRating(
        raterPlayerId: json['raterPlayerId'] as String,
        raterFirstName: json['raterFirstName'] as String,
        raterLastName: json['raterLastName'] as String,
        raterNickname: json['raterNickname'] as String?,
        level: (json['level'] as num).toDouble(),
        comment: json['comment'] as String?,
        updatedAtUtc: DateTime.parse(json['updatedAtUtc'] as String),
      );

  final String raterPlayerId;
  final String raterFirstName;
  final String raterLastName;
  final String? raterNickname;
  final double level;
  final String? comment;
  final DateTime updatedAtUtc;

  String get raterName =>
      raterNickname == null ? '$raterFirstName $raterLastName' : '$raterFirstName $raterLastName “$raterNickname”';
}

enum ClubLinkStatus { active, revoked }

class MyClub {
  const MyClub({
    required this.clubId,
    required this.clubName,
    required this.status,
    required this.shareEmail,
    required this.shareFederationCards,
    required this.isMember,
    required this.linkedAtUtc,
    this.clubLevel,
    this.membershipType,
    this.membershipValidUntil,
  });

  factory MyClub.fromJson(Map<String, dynamic> json) => MyClub(
        clubId: json['clubId'] as String,
        clubName: json['clubName'] as String,
        status: json['status'] == 'Revoked' ? ClubLinkStatus.revoked : ClubLinkStatus.active,
        shareEmail: json['shareEmail'] as bool,
        shareFederationCards: json['shareFederationCards'] as bool,
        clubLevel: _toDouble(json['clubLevel']),
        membershipType: json['membershipType'] as String?,
        membershipValidUntil: _toDate(json['membershipValidUntil']),
        isMember: json['isMember'] as bool,
        linkedAtUtc: DateTime.parse(json['linkedAtUtc'] as String),
      );

  final String clubId;
  final String clubName;
  final ClubLinkStatus status;
  final bool shareEmail;
  final bool shareFederationCards;
  final double? clubLevel;
  final String? membershipType;
  final DateTime? membershipValidUntil;
  final bool isMember;
  final DateTime linkedAtUtc;

  bool get isActive => status == ClubLinkStatus.active;
}

class ClubDirectoryEntry {
  const ClubDirectoryEntry(this.clubId, this.name, this.isLinked,
      {this.coverUrl, this.city, this.latitude, this.longitude, this.address, this.courts = 0, this.coveredCourts = 0});

  factory ClubDirectoryEntry.fromJson(Map<String, dynamic> json) => ClubDirectoryEntry(
        json['clubId'] as String,
        json['name'] as String,
        json['isLinked'] as bool,
        coverUrl: json['coverUrl'] as String?,
        city: json['city'] as String?,
        latitude: _toDouble(json['latitude']),
        longitude: _toDouble(json['longitude']),
        address: json['address'] as String?,
        courts: json['courts'] as int? ?? 0,
        coveredCourts: json['coveredCourts'] as int? ?? 0,
      );

  final String clubId;
  final String name;
  final bool isLinked;
  final String? coverUrl;
  final String? city;
  final double? latitude;
  final double? longitude;
  final String? address;

  /// Active courts, and how many of them are indoor or covered.
  final int courts;
  final int coveredCourts;

  bool get hasPosition => latitude != null && longitude != null;
}

enum ClubMediaKind { photo, video, videoLink }

/// One item of a club's gallery; [url] is public (server-relative in development: use assetUrl).
class ClubMedia {
  const ClubMedia(this.id, this.kind, this.url, this.caption, this.isCover);

  factory ClubMedia.fromJson(Map<String, dynamic> json) => ClubMedia(
        json['id'] as String,
        switch (json['kind']) { 'Video' => ClubMediaKind.video, 'VideoLink' => ClubMediaKind.videoLink, _ => ClubMediaKind.photo },
        json['url'] as String,
        json['caption'] as String?,
        json['isCover'] as bool,
      );

  final String id;
  final ClubMediaKind kind;
  final String url;
  final String? caption;
  final bool isCover;
}

/// A club's public card: description, where it is, gallery (cover first), how many players it has.
class ClubCard {
  const ClubCard({
    required this.clubId,
    required this.name,
    required this.media,
    required this.linkedPlayers,
    required this.members,
    required this.isLinked,
    this.description,
    this.address,
    this.city,
    this.countryName,
    this.phone,
    this.website,
    this.latitude,
    this.longitude,
  });

  factory ClubCard.fromJson(Map<String, dynamic> json) {
    final p = json['profile'] as Map<String, dynamic>;
    return ClubCard(
      clubId: p['clubId'] as String,
      name: p['clubName'] as String,
      description: p['description'] as String?,
      address: p['address'] as String?,
      city: p['city'] as String?,
      countryName: p['countryName'] as String?,
      phone: p['phone'] as String?,
      website: p['website'] as String?,
      latitude: _toDouble(p['latitude']),
      longitude: _toDouble(p['longitude']),
      media: (p['media'] as List).map((m) => ClubMedia.fromJson(m as Map<String, dynamic>)).toList(),
      linkedPlayers: json['linkedPlayers'] as int,
      members: json['members'] as int,
      isLinked: json['isLinked'] as bool,
    );
  }

  final String clubId;
  final String name;
  final String? description;
  final String? address;
  final String? city;

  /// The country in its own language ("Italia").
  final String? countryName;
  final String? phone;
  final String? website;
  final double? latitude;
  final double? longitude;
  final List<ClubMedia> media;
  final int linkedPlayers;
  final int members;
  final bool isLinked;

  bool get hasPosition => latitude != null && longitude != null;
  List<ClubMedia> get photos => media.where((m) => m.kind == ClubMediaKind.photo).toList();
}

class MyInvitation {
  const MyInvitation(this.invitationId, this.clubId, this.clubName);

  factory MyInvitation.fromJson(Map<String, dynamic> json) => MyInvitation(
        json['invitationId'] as String,
        json['clubId'] as String,
        json['clubName'] as String,
      );

  final String invitationId;
  final String clubId;
  final String clubName;
}

/// What a player writes in their profile.
class ProfileInput {
  const ProfileInput({
    required this.firstName,
    required this.lastName,
    required this.phone,
    this.nickname,
    this.contactEmail,
    this.selfLevel,
    this.gender,
    this.side,
  });

  final String firstName;
  final String lastName;
  final String? nickname;
  final String phone;
  final String? contactEmail;
  final double? selfLevel;
  final Gender? gender;
  final PlayingSide? side;

  Map<String, dynamic> toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'nickname': nickname,
        'phone': phone,
        'contactEmail': contactEmail,
        'selfLevel': selfLevel,
        'gender': gender == null ? null : genderName(gender!),
        'side': side == null ? null : sideName(side!),
      };
}

/// A match that stops the player deleting the account.
class AccountDeletionBlock {
  AccountDeletionBlock({required this.isOrganizer, required this.clubName, required this.date, required this.start});

  factory AccountDeletionBlock.fromJson(Map<String, dynamic> json) => AccountDeletionBlock(
        isOrganizer: json['kind'] == 'Organizer',
        clubName: json['clubName'] as String,
        date: json['date'] as String,
        start: json['start'] as String,
      );

  final bool isOrganizer;
  final String clubName;
  final String date;
  final String start;
}

class AccountDeletionResult {
  AccountDeletionResult({required this.deleted, required this.invalidCredentials, required this.blocks});

  factory AccountDeletionResult.fromJson(Map<String, dynamic> json) => AccountDeletionResult(
        deleted: json['deleted'] as bool,
        invalidCredentials: json['invalidCredentials'] as bool,
        blocks: (json['blocks'] as List<dynamic>)
            .map((b) => AccountDeletionBlock.fromJson(b as Map<String, dynamic>))
            .toList(),
      );

  final bool deleted;
  final bool invalidCredentials;
  final List<AccountDeletionBlock> blocks;
}
