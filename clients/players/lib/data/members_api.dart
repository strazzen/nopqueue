import '../core/api_client.dart';
import '../core/assets.dart';
import 'models.dart';

/// Player self-service of the Members module (/members/me…, players tenant).
class MembersApi {
  MembersApi(this._api);

  final ApiClient _api;

  Future<PlayerProfile> getMyProfile() async =>
      PlayerProfile.fromJson(await _api.get<Map<String, dynamic>>('/members/me'));

  /// Deletes the account for good, unless the password is wrong or matches stand in the way.
  Future<AccountDeletionResult> deleteMyAccount(String password) async => AccountDeletionResult.fromJson(
      await _api.post<Map<String, dynamic>>('/members/me/delete-account', data: {'password': password}));

  Future<void> upsertMyProfile(ProfileInput input) => _api.put<dynamic>('/members/me', data: input.toJson());

  Future<void> setFederationCards(List<FederationCard> cards) =>
      _api.put<dynamic>('/members/me/federation-cards', data: {'cards': cards.map((c) => c.toJson()).toList()});

  Future<List<MyClub>> listMyClubs() async => (await _api.get<List<dynamic>>('/members/me/clubs'))
      .map((c) => MyClub.fromJson(c as Map<String, dynamic>))
      .toList();

  Future<List<ClubDirectoryEntry>> searchClubs(String? search) async =>
      (await _api.get<List<dynamic>>('/members/clubs', query: {if (search != null && search.isNotEmpty) 'search': search}))
          .map((c) => ClubDirectoryEntry.fromJson(c as Map<String, dynamic>))
          .toList();

  Future<void> joinClub(String clubId, {required bool shareEmail, required bool shareCards}) => _api.post<dynamic>(
        '/members/me/clubs/${Uri.encodeComponent(clubId)}',
        data: {'shareEmail': shareEmail, 'shareFederationCards': shareCards},
      );

  Future<void> updateConsents(String clubId, {required bool shareEmail, required bool shareCards}) => _api.put<dynamic>(
        '/members/me/clubs/${Uri.encodeComponent(clubId)}/consents',
        data: {'shareEmail': shareEmail, 'shareFederationCards': shareCards},
      );

  Future<void> leaveClub(String clubId) => _api.delete<dynamic>('/members/me/clubs/${Uri.encodeComponent(clubId)}');

  Future<List<MyInvitation>> listMyInvitations() async => (await _api.get<List<dynamic>>('/members/me/invitations'))
      .map((i) => MyInvitation.fromJson(i as Map<String, dynamic>))
      .toList();

  Future<void> acceptInvitation(String invitationId, {required bool shareEmail, required bool shareCards}) =>
      _api.post<dynamic>(
        '/members/me/invitations/$invitationId/accept',
        data: {'shareEmail': shareEmail, 'shareFederationCards': shareCards},
      );

  Future<void> declineInvitation(String invitationId) =>
      _api.post<dynamic>('/members/me/invitations/$invitationId/decline');

  /// A club's public card (any club, linked or not).
  Future<ClubCard> getClubCard(String clubId) async =>
      ClubCard.fromJson(await _api.get<Map<String, dynamic>>('/members/clubs/${Uri.encodeComponent(clubId)}/profile'));

  /// Uploads [bytes] as my photo: presigned URL from Members, PUT, finalize in Files, then set it.
  Future<void> uploadMyPhoto(List<int> bytes, String fileName, String contentType) async {
    final pre = await _api.post<Map<String, dynamic>>('/members/me/photo/upload-url',
        data: {'fileName': fileName, 'contentType': contentType, 'sizeBytes': bytes.length});
    final headers = (pre['requiredHeaders'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));
    await _api.putBytes(uploadUrl(pre['uploadUrl'] as String), bytes, headers);
    final fileId = pre['fileAssetId'] as String;
    await _api.post<dynamic>('/files/$fileId/finalize');
    await _api.put<dynamic>('/members/me/photo', data: {'fileId': fileId});
  }

  Future<void> removeMyPhoto() => _api.put<dynamic>('/members/me/photo', data: {'fileId': null});

  /// My opinion of a player of a shared club (level 1.0–7.0, optional comment); replaces the previous one.
  Future<void> ratePlayer(String playerId, double level, String? comment) => _api.put<dynamic>(
        '/members/me/ratings/$playerId',
        data: {'level': level, 'comment': (comment == null || comment.isEmpty) ? null : comment},
      );

  Future<void> removeMyRating(String playerId) => _api.delete<dynamic>('/members/me/ratings/$playerId');

  Future<List<PlayerRating>> listReceivedRatings() async =>
      (await _api.get<List<dynamic>>('/members/me/ratings/received'))
          .map((r) => PlayerRating.fromJson(r as Map<String, dynamic>))
          .toList();
}
