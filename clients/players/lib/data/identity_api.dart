import '../core/api_client.dart';
import '../core/token_store.dart';

/// Account endpoints of the Identity module, always for the players tenant.
class IdentityApi {
  IdentityApi(this._api);

  final ApiClient _api;

  Future<Tokens> signIn(String email, String password) async {
    final data = await _api.post<Map<String, dynamic>>(
      '/identity/token/issue',
      data: {'email': email, 'password': password},
      anonymous: true,
    );
    return Tokens(data['accessToken'] as String, data['refreshToken'] as String);
  }

  /// The email doubles as user name: players never need to invent one.
  Future<void> register({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
  }) =>
      _api.post<dynamic>(
        '/identity/self-register',
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'email': email,
          'userName': email,
          'password': password,
          'confirmPassword': password,
          'phoneNumber': phone,
        },
        anonymous: true,
      );

  /// The account's own data (first/last name, phone) — used to prefill the player profile.
  Future<Map<String, dynamic>> getAccount() => _api.get<Map<String, dynamic>>('/identity/profile');

  Future<void> forgotPassword(String email) =>
      _api.post<dynamic>('/identity/forgot-password', data: {'email': email}, anonymous: true);

  Future<void> resetPassword({required String email, required String token, required String password}) =>
      _api.post<dynamic>(
        '/identity/reset-password',
        data: {'email': email, 'token': token, 'password': password},
        anonymous: true,
      );
}
