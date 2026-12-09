/// API address, fixed at build time:
/// `flutter run --dart-define=API_BASE_URL=https://api.example.com`.
/// In development the default works with `adb reverse tcp:7030 tcp:7030`.
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://localhost:7030');
