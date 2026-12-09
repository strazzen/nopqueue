import 'dart:io';

import '../config.dart';

/// Files served by the API (local storage in development: "/tenants/…") come back as server-relative
/// paths: make them absolute against the API. Absolute URLs (S3, YouTube) pass through.
String? assetUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  return url.startsWith('/') ? '${AppConfig.apiBaseUrl}$url' : url;
}

/// Local storage (no S3) presigns uploads as "local://upload/{token}": the API receives them on
/// /local-upload/{token}. S3 URLs pass through.
String uploadUrl(String url) {
  const local = 'local://upload/';
  return url.startsWith(local) ? '${AppConfig.apiBaseUrl}/local-upload/${url.substring(local.length)}' : url;
}

/// Google Maps on a point (opens the app when installed, otherwise the browser).
Uri googleMapsUri(double latitude, double longitude) =>
    Uri.parse('https://www.google.com/maps/search/?api=1&query=$latitude,$longitude');

/// Development only: images and uploads go to the local API with the ASP.NET self-signed certificate,
/// outside the API client (Image.network, presigned PUT). Same hosts the API client trusts.
class DevHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)
    ..badCertificateCallback = (cert, host, port) => host == 'localhost' || host == '10.0.2.2';
}
