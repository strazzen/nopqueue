import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nopqueue_players/core/api_exception.dart';
import 'package:nopqueue_players/data/documents_api.dart';

void main() {
  test('A refused booking for a missing document carries its code', () {
    final e = ApiException.from(DioException(
      requestOptions: RequestOptions(path: '/x'),
      response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: 409, data: {
        'title': 'BookingRuleException',
        'detail': 'A document the club requires is missing, rejected or expired by the date of the match.',
        'errors': ['documents.required'],
      }),
    ));
    expect(e.hasCode('documents.required'), isTrue);
    expect(e.hasCode('documents.required.player'), isFalse);
  });

  test('A club blocks bookings only for a required document that is not in order', () {
    final club = MyClubDocuments.fromJson({
      'clubId': 'acme',
      'clubName': 'Acme',
      'requirements': [
        {'type': 'MedicalCertificate', 'level': 'Required', 'state': 'Pending', 'documentId': 'd1', 'expiresOn': '2027-06-12'},
        {'type': 'IdentityDocument', 'level': 'Optional', 'state': 'Missing'},
      ],
    });
    expect(club.isBlocked, isFalse); // pending counts as valid, a missing optional one does not block
    expect(club.requirements.first.type, DocumentType.medicalCertificate);
    expect(club.requirements.first.expiresOn, DateTime(2027, 6, 12));

    final rejected = MyClubDocuments.fromJson({
      'clubId': 'acme',
      'clubName': 'Acme',
      'requirements': [
        {'type': 'MedicalCertificate', 'level': 'Required', 'state': 'Rejected', 'reason': 'Illeggibile'},
      ],
    });
    expect(rejected.isBlocked, isTrue);
    expect(rejected.requirements.single.reason, 'Illeggibile');
  });

  test('Medical certificates need the consent; type names match the API', () {
    expect(isMedical(DocumentType.competitiveMedicalCertificate), isTrue);
    expect(isMedical(DocumentType.identityDocument), isFalse);
    expect(documentTypeName(DocumentType.competitiveMedicalCertificate), 'CompetitiveMedicalCertificate');
  });

  test('A document has expired from the day after its expiry date', () {
    final doc = MyDocument.fromJson({
      'id': 'd1',
      'type': 'IdentityDocument',
      'expiresOn': '2026-12-10',
      'fileName': 'ci.jpg',
      'contentType': 'image/jpeg',
      'uploadedAtUtc': '2026-11-24T10:00:00Z',
      'reviews': [
        {'clubId': 'acme', 'clubName': 'Acme', 'status': 'Approved'},
      ],
    });
    expect(doc.isImage, isTrue);
    expect(doc.isExpiredOn(DateTime(2026, 12, 10, 23)), isFalse);
    expect(doc.isExpiredOn(DateTime(2026, 12, 11)), isTrue);
    expect(doc.reviews.single.status, ReviewStatus.approved);
  });
}
