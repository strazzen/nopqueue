import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../config.dart';
import 'api_exception.dart';
import 'token_store.dart';

/// HTTP access to the NopQueue API as a player: always the players tenant, bearer token when signed
/// in, one transparent token refresh on 401. When the refresh fails [onSessionExpired] runs.
class ApiClient {
  ApiClient(this._tokens, {required this.onSessionExpired, this.language}) {
    _dio = _newDio();
    _dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onRequest: (options, handler) async {
          final tokens = await _tokens.read();
          if (tokens != null && options.extra['anonymous'] != true) {
            options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
          }
          // The API writes emails and pushes in this language (e.g. the registration confirmation).
          final lang = language?.call();
          if (lang != null) options.headers['Accept-Language'] = lang;
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          final canRefresh = error.response?.statusCode == 401
              && request.extra['anonymous'] != true
              && request.extra['retried'] != true;
          if (!canRefresh) return handler.next(error);

          final refreshed = await _refresh();
          if (!refreshed) {
            await _tokens.clear();
            onSessionExpired();
            return handler.next(error);
          }
          try {
            request.extra['retried'] = true;
            final tokens = await _tokens.read();
            request.headers['Authorization'] = 'Bearer ${tokens!.accessToken}';
            handler.resolve(await _dio.fetch(request));
          } on DioException catch (retryError) {
            handler.next(retryError);
          }
        },
      ),
    );
  }

  final TokenStore _tokens;
  final void Function() onSessionExpired;

  /// The app language ("it", "en"), sent as Accept-Language.
  final String Function()? language;
  late final Dio _dio;

  static Dio _newDio() {
    final dio = Dio(BaseOptions(
      baseUrl: '${AppConfig.apiBaseUrl}/api/v1',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'tenant': AppConfig.playersTenant},
      contentType: Headers.jsonContentType,
    ));
    if (AppConfig.allowDevCertificate) {
      (dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
        final client = HttpClient();
        // Development only: the local API uses the ASP.NET self-signed certificate.
        client.badCertificateCallback = (cert, host, port) => host == 'localhost' || host == '10.0.2.2';
        return client;
      };
    }
    return dio;
  }

  Future<bool> _refresh() async {
    final tokens = await _tokens.read();
    if (tokens == null) return false;
    try {
      final response = await _newDio().post<Map<String, dynamic>>(
        '/identity/token/refresh',
        data: {'token': tokens.accessToken, 'refreshToken': tokens.refreshToken},
      );
      final data = response.data!;
      await _tokens.write(Tokens(data['token'] as String, data['refreshToken'] as String));
      return true;
    } on DioException {
      return false;
    }
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _call(() => _dio.get<T>(path, queryParameters: query));

  Future<T> post<T>(String path, {Object? data, bool anonymous = false}) =>
      _call(() => _dio.post<T>(path, data: data, options: Options(extra: {'anonymous': anonymous})));

  Future<T> put<T>(String path, {Object? data}) => _call(() => _dio.put<T>(path, data: data));

  Future<T> delete<T>(String path) => _call(() => _dio.delete<T>(path));

  /// POST a multipart form (file uploads that go through the API, like the documents).
  Future<T> postForm<T>(String path, FormData form) => _call(() => _dio.post<T>(path,
      data: form, options: Options(contentType: 'multipart/form-data', sendTimeout: const Duration(minutes: 2))));

  /// GET a protected file as bytes.
  Future<List<int>> getBytes(String path) =>
      _call(() => _dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes)));

  /// PUT raw bytes to a presigned upload URL (S3, or the local API in development): no API base, no token.
  Future<void> putBytes(String url, List<int> bytes, Map<String, String> headers) => _call(() {
        final dio = _newDio()..options.baseUrl = '';
        dio.options.headers.remove('tenant');
        return dio.put<dynamic>(url,
            data: Stream.fromIterable([bytes]),
            options: Options(headers: {...headers, Headers.contentLengthHeader: bytes.length}, contentType: headers['Content-Type']));
      });

  Future<T> _call<T>(Future<Response<T>> Function() send) async {
    try {
      final response = await send();
      return response.data as T;
    } catch (error) {
      throw ApiException.from(error);
    }
  }
}
