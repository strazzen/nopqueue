import 'dart:io';

/// Debug builds only: accept the ASP.NET development certificate for the local API
/// (`localhost` through `adb reverse`, `10.0.2.2` from the emulator).
class DevHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)
    ..badCertificateCallback = (cert, host, port) => host == 'localhost' || host == '10.0.2.2';
}
