import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Tokens {
  const Tokens(this.accessToken, this.refreshToken);

  final String accessToken;
  final String refreshToken;
}

/// Access and refresh tokens, in the platform's secure storage (Android Keystore).
class TokenStore {
  TokenStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'nopqueue.accessToken';
  static const _refreshKey = 'nopqueue.refreshToken';

  final FlutterSecureStorage _storage;
  Tokens? _cached;

  Future<Tokens?> read() async {
    if (_cached != null) return _cached;
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    if (access == null || refresh == null) return null;
    return _cached = Tokens(access, refresh);
  }

  Future<void> write(Tokens tokens) async {
    _cached = tokens;
    await _storage.write(key: _accessKey, value: tokens.accessToken);
    await _storage.write(key: _refreshKey, value: tokens.refreshToken);
  }

  Future<void> clear() async {
    _cached = null;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}
