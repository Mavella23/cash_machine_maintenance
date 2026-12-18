import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Client-side FCM setup. The app can send installation IDs to its backend.
class NotificationService {
  NotificationService({FirebaseMessaging? messaging})
    : _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseMessaging _messaging;

  /// Call after Firebase initialization. A mobile background handler must be
  /// top-level and annotated with `@pragma('vm:entry-point')`.
  Future<NotificationSettings> initialize({
    Future<void> Function(RemoteMessage)? backgroundHandler,
  }) async {
    if (!kIsWeb && backgroundHandler != null) {
      FirebaseMessaging.onBackgroundMessage(backgroundHandler);
    }
    return _messaging.requestPermission();
  }

  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;

  Stream<RemoteMessage> get notificationOpens =>
      FirebaseMessaging.onMessageOpenedApp;

  Future<RemoteMessage?> getInitialMessage() => _messaging.getInitialMessage();

  Stream<String> get installationIds => _messaging.onRegistered;

  /// Subscribe to [installationIds] before calling this after permission is granted.
  /// On Apple platforms, retry once an APNs token is available.
  Future<void> registerDevice({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    final usesApns =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    if (usesApns && await _messaging.getAPNSToken() == null) {
      throw StateError(
        'Apple push registration is still waiting for an APNs token.',
      );
    }
    await _messaging.register(
      vapidKey: vapidKey,
      serviceWorkerScriptPath: serviceWorkerScriptPath,
    );
  }
}
