import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

/// The token is unknown or revoked: register again and show a new pairing code.
class DeviceUnauthorized implements Exception {}

/// Registered but not paired yet.
class DeviceNotPaired implements Exception {}

class ApiFailure implements Exception {
  ApiFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class BoardApi {
  BoardApi({http.Client? client}) : _client = client ?? http.Client();

  static const tokenHeader = 'X-Device-Token';
  static const _timeout = Duration(seconds: 15);
  final http.Client _client;

  Uri _uri(String path) => Uri.parse('$apiBaseUrl/api/v1/queues/devices$path');

  Future<DeviceRegistration> register() async {
    final res = await _client
        .post(_uri('/register'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'kind': 'Board'}))
        .timeout(_timeout);
    return DeviceRegistration.fromJson(_decode(res));
  }

  Future<DeviceStatus> status(String token) async =>
      DeviceStatus.fromJson(_decode(await _client.get(_uri('/status'), headers: {tokenHeader: token}).timeout(_timeout)));

  Future<BoardState> board(String token) async =>
      BoardState.fromJson(_decode(await _client.get(_uri('/board'), headers: {tokenHeader: token}).timeout(_timeout)));

  /// Hub of the paired devices; the token goes in the query string (WebSockets have no headers).
  static String hubUrl(String token) => '$apiBaseUrl/api/v1/queues/devices/hub?device=${Uri.encodeQueryComponent(token)}';

  Map<String, dynamic> _decode(http.Response res) {
    if (res.statusCode == 401) throw DeviceUnauthorized();
    if (res.statusCode == 409) throw DeviceNotPaired();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiFailure('HTTP ${res.statusCode}');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }
}
