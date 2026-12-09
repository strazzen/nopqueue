import 'package:dio/dio.dart';

/// A failed API call, with the message to show (the API's ProblemDetails `detail`, or the
/// validation errors). [message] is null for network failures: the UI shows its own text.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message, {this.codes = const []});

  final int? statusCode;
  final String? message;

  /// The API's machine codes (ProblemDetails `errors` as a list), e.g. `documents.required`.
  final List<String> codes;

  bool hasCode(String code) => codes.contains(code);

  bool get isNotFound => statusCode == 404;
  bool get isNetwork => statusCode == null;

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final response = error.response;
      if (response == null) return ApiException(null, null);
      final data = response.data;
      final errors = data is Map ? data['errors'] : null;
      return ApiException(response.statusCode, _problemMessage(data),
          codes: errors is List ? errors.map((e) => '$e').toList() : const []);
    }
    return ApiException(-1, null);
  }

  /// `errors` may be a map (field → messages) or a list; otherwise `detail`, then `title`.
  static String? _problemMessage(Object? data) {
    if (data is! Map) return null;
    final errors = data['errors'];
    final lines = <String>[];
    if (errors is Map) {
      for (final value in errors.values) {
        if (value is List) {
          lines.addAll(value.map((e) => '$e'));
        } else if (value != null) {
          lines.add('$value');
        }
      }
    } else if (errors is List) {
      lines.addAll(errors.map((e) => '$e'));
    }
    if (lines.isNotEmpty) return lines.join('\n');
    final detail = data['detail'];
    if (detail is String && detail.isNotEmpty) return detail;
    final title = data['title'];
    return title is String && title.isNotEmpty ? title : null;
  }

  @override
  String toString() => 'ApiException($statusCode, $message)';
}
