// Documents module (/api/v1/documents/me…): the player's documents and what the clubs ask for.
import 'package:dio/dio.dart';

import '../core/api_client.dart';

enum DocumentType { medicalCertificate, competitiveMedicalCertificate, identityDocument, other }

enum RequirementLevel { notRequested, optional, required }

enum ReviewStatus { pending, approved, rejected }

enum ComplianceState { missing, expired, rejected, pending, approved }

const _types = {
  'MedicalCertificate': DocumentType.medicalCertificate,
  'CompetitiveMedicalCertificate': DocumentType.competitiveMedicalCertificate,
  'IdentityDocument': DocumentType.identityDocument,
  'Other': DocumentType.other,
};

DocumentType _type(Object? v) => _types[v] ?? DocumentType.other;
String documentTypeName(DocumentType type) => _types.entries.firstWhere((e) => e.value == type).key;

T _enum<T extends Enum>(List<T> values, Object? v, T fallback) =>
    values.firstWhere((e) => e.name.toLowerCase() == '$v'.toLowerCase(), orElse: () => fallback);

DateTime? _date(Object? v) => v is String ? DateTime.parse(v) : null;

/// Medical certificates are health data: uploading one needs the player's consent.
bool isMedical(DocumentType type) =>
    type == DocumentType.medicalCertificate || type == DocumentType.competitiveMedicalCertificate;

class DocumentClubReview {
  const DocumentClubReview(this.clubId, this.clubName, this.status, this.reason);

  factory DocumentClubReview.fromJson(Map<String, dynamic> json) => DocumentClubReview(
        json['clubId'] as String,
        json['clubName'] as String,
        _enum(ReviewStatus.values, json['status'], ReviewStatus.pending),
        json['reason'] as String?,
      );

  final String clubId;
  final String clubName;
  final ReviewStatus status;
  final String? reason;
}

class MyDocument {
  const MyDocument({
    required this.id,
    required this.type,
    required this.description,
    required this.expiresOn,
    required this.fileName,
    required this.contentType,
    required this.uploadedAt,
    required this.reviews,
  });

  factory MyDocument.fromJson(Map<String, dynamic> json) => MyDocument(
        id: json['id'] as String,
        type: _type(json['type']),
        description: json['description'] as String?,
        expiresOn: _date(json['expiresOn']),
        fileName: json['fileName'] as String,
        contentType: json['contentType'] as String,
        uploadedAt: DateTime.parse(json['uploadedAtUtc'] as String).toLocal(),
        reviews: (json['reviews'] as List).map((e) => DocumentClubReview.fromJson(e as Map<String, dynamic>)).toList(),
      );

  final String id;
  final DocumentType type;
  final String? description;
  final DateTime? expiresOn;
  final String fileName;
  final String contentType;
  final DateTime uploadedAt;
  final List<DocumentClubReview> reviews;

  bool get isImage => contentType.startsWith('image/');

  bool isExpiredOn(DateTime day) => expiresOn != null && expiresOn!.isBefore(DateTime(day.year, day.month, day.day));
}

class RequirementStatus {
  const RequirementStatus(this.type, this.level, this.state, this.documentId, this.expiresOn, this.reason);

  factory RequirementStatus.fromJson(Map<String, dynamic> json) => RequirementStatus(
        _type(json['type']),
        _enum(RequirementLevel.values, json['level'], RequirementLevel.notRequested),
        _enum(ComplianceState.values, json['state'], ComplianceState.missing),
        json['documentId'] as String?,
        _date(json['expiresOn']),
        json['reason'] as String?,
      );

  final DocumentType type;
  final RequirementLevel level;
  final ComplianceState state;
  final String? documentId;
  final DateTime? expiresOn;
  final String? reason;

  bool get blocks =>
      state == ComplianceState.missing || state == ComplianceState.expired || state == ComplianceState.rejected;

  /// A required document that stops bookings at the club.
  bool get isProblem => level == RequirementLevel.required && blocks;
}

class MyClubDocuments {
  const MyClubDocuments(this.clubId, this.clubName, this.requirements);

  factory MyClubDocuments.fromJson(Map<String, dynamic> json) => MyClubDocuments(
        json['clubId'] as String,
        json['clubName'] as String,
        (json['requirements'] as List).map((e) => RequirementStatus.fromJson(e as Map<String, dynamic>)).toList(),
      );

  final String clubId;
  final String clubName;
  final List<RequirementStatus> requirements;

  bool get isBlocked => requirements.any((r) => r.isProblem);
}

class DocumentsApi {
  DocumentsApi(this._api);

  final ApiClient _api;

  Future<List<MyDocument>> listMine() async => (await _api.get<List<dynamic>>('/documents/me'))
      .map((e) => MyDocument.fromJson(e as Map<String, dynamic>))
      .toList();

  Future<List<MyClubDocuments>> myClubs() async => (await _api.get<List<dynamic>>('/documents/me/clubs'))
      .map((e) => MyClubDocuments.fromJson(e as Map<String, dynamic>))
      .toList();

  /// Uploads a document; for every type but Other it replaces the one already there.
  Future<void> upload({
    required DocumentType type,
    required List<int> bytes,
    required String fileName,
    DateTime? expiresOn,
    String? description,
    bool healthDataConsent = false,
  }) =>
      _api.postForm<dynamic>(
          '/documents/me',
          FormData.fromMap({
            'type': documentTypeName(type),
            if (expiresOn != null) 'expiresOn': _isoDate(expiresOn),
            if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
            'healthDataConsent': healthDataConsent.toString(),
            'file': MultipartFile.fromBytes(bytes, filename: fileName),
          }));

  Future<void> update(String id, {DateTime? expiresOn, String? description}) => _api.put<dynamic>('/documents/me/$id',
      data: {'expiresOn': expiresOn == null ? null : _isoDate(expiresOn), 'description': description});

  Future<void> delete(String id) => _api.delete<dynamic>('/documents/me/$id');

  Future<List<int>> download(String id) => _api.getBytes('/documents/me/$id/file');

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
