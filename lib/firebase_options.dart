import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Supply the settings for the target Firebase app through `--dart-define`
/// or `--dart-define-from-file`. FlutterFire CLI output can replace this file.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (!kIsWeb) {
      if (defaultTargetPlatform == TargetPlatform.linux) {
        throw UnsupportedError(
          'This app runs on Linux through Chrome. Fill in firebase.web.json '
          'as described in the README, then run '
          'flutter run -d chrome --dart-define-from-file=firebase.web.json.',
        );
      }
      if (defaultTargetPlatform == TargetPlatform.fuchsia) {
        throw UnsupportedError('Firebase is unavailable on Fuchsia.');
      }
    }

    const requiredSettings = {
      'FIREBASE_API_KEY': String.fromEnvironment('FIREBASE_API_KEY'),
      'FIREBASE_APP_ID': String.fromEnvironment('FIREBASE_APP_ID'),
      'FIREBASE_MESSAGING_SENDER_ID': String.fromEnvironment(
        'FIREBASE_MESSAGING_SENDER_ID',
      ),
      'FIREBASE_PROJECT_ID': String.fromEnvironment('FIREBASE_PROJECT_ID'),
    };
    final missingSettings = requiredSettings.entries
        .where((entry) => entry.value.trim().isEmpty)
        .map((entry) => entry.key)
        .toList();
    if (missingSettings.isNotEmpty) {
      throw StateError(
        'Missing Firebase settings. Supply ${missingSettings.join(', ')}.'
        '${kIsWeb ? '\nFill in firebase.web.json using the README, then restart the app.' : ''}',
      );
    }

    const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    const iosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
    return FirebaseOptions(
      apiKey: requiredSettings['FIREBASE_API_KEY']!,
      appId: requiredSettings['FIREBASE_APP_ID']!,
      messagingSenderId: requiredSettings['FIREBASE_MESSAGING_SENDER_ID']!,
      projectId: requiredSettings['FIREBASE_PROJECT_ID']!,
      authDomain: authDomain.isEmpty ? null : authDomain,
      storageBucket: storageBucket.isEmpty ? null : storageBucket,
      iosBundleId: iosBundleId.isEmpty ? null : iosBundleId,
    );
  }
}
