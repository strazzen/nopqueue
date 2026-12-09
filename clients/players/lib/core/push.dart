import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Firebase project values, given at build time (`--dart-define-from-file=firebase.json`, not in git):
/// without them the app works and simply receives no pushes.
abstract final class PushConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get enabled => apiKey.isNotEmpty && appId.isNotEmpty && senderId.isNotEmpty && projectId.isNotEmpty;
}

/// Where a tapped push should take the player: the data the API puts in every push.
class PushTarget {
  const PushTarget(this.kind, this.id);

  final String kind;
  final String id;

  /// The app route for this push, or null if unknown.
  String? get route => switch (kind) {
        'conversation' => '/chat/$id',
        'announcement' => '/announcement/$id',
        'booking' => '/play/booking/$id',
        'documents' => '/profile/documents',
        _ => null,
      };

  static PushTarget? fromData(Map<String, dynamic> data) {
    final kind = data['kind'];
    final id = data['id'];
    return kind is String && id is String ? PushTarget(kind, id) : null;
  }
}

/// Firebase Cloud Messaging for the signed-in player: asks permission, keeps the device token registered
/// on the API (in the app's language), refreshes data when a push arrives with the app open (no system
/// notification then: the badge and lists update) and opens the right screen when a push is tapped.
class PushService {
  PushService({required this.register, required this.onForeground, required this.onOpen});

  final Future<void> Function(String token) register;
  final void Function() onForeground;
  final void Function(PushTarget target) onOpen;

  final _subscriptions = <StreamSubscription<Object?>>[];
  static bool _firebaseReady = false;
  static String? _currentFid;

  static Future<bool> _ensureFirebase() async {
    if (!PushConfig.enabled) return false;
    if (!_firebaseReady) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: PushConfig.apiKey,
          appId: PushConfig.appId,
          messagingSenderId: PushConfig.senderId,
          projectId: PushConfig.projectId,
        ),
      );
      _firebaseReady = true;
    }
    return true;
  }

  Future<void> start() async {
    try {
      if (!await _ensureFirebase()) return;
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;

      // The Firebase Installation ID (FID) is the address of this app instance: it arrives on
      // onRegistered after register(), and again whenever it changes.
      _subscriptions
        ..add(messaging.onRegistered.listen((fid) {
          _currentFid = fid;
          register(fid);
        }))
        ..add(FirebaseMessaging.onMessage.listen((_) => onForeground()))
        ..add(FirebaseMessaging.onMessageOpenedApp.listen(_open));
      await messaging.register();

      final initial = await messaging.getInitialMessage();
      if (initial != null) _open(initial);
    } catch (e) {
      // Pushes are a convenience: a failure here must never block the app.
      debugPrint('Push not started: $e');
    }
  }

  void _open(RemoteMessage message) {
    final target = PushTarget.fromData(message.data);
    if (target != null) onOpen(target);
  }

  Future<void> stop() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
  }

  /// This device's address for pushes (to remove it on sign out), or null without Firebase.
  static Future<String?> currentToken() async => _currentFid;
}
