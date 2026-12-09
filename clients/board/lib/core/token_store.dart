import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The device token (a secret: whoever has it sees the board) and when it was registered.
class TokenStore {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'device_token';
  static const _registeredKey = 'device_registered_at';

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<DateTime?> readRegisteredAt() async {
    final v = await _storage.read(key: _registeredKey);
    return v == null ? null : DateTime.tryParse(v);
  }

  Future<void> save(String token) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _registeredKey, value: DateTime.now().toUtc().toIso8601String());
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _registeredKey);
  }
}
