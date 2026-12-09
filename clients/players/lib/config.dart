import 'package:flutter/foundation.dart';

/// Build-time configuration (`--dart-define`).
///
/// In development the emulator reaches the API on the PC through `adb reverse tcp:7030 tcp:7030`,
/// so `https://localhost:7030` works on the device as well; the ASP.NET development certificate is
/// accepted only in debug builds and only for localhost (see `ApiClient`).
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://localhost:7030');

  /// Every player account lives in this platform tenant (see MembersConstants on the API).
  static const playersTenant = 'players';

  /// Accept the self-signed development certificate of the local API.
  static bool get allowDevCertificate => kDebugMode;
}
