# Cash Machine Maintenance

## Run on Linux

Run the Flutter web app in Chrome on Linux. The Firebase plugins used by the app support web. [Flutter web setup](https://docs.flutter.dev/platform-integration/web/setup) · [FlutterFire platform support](https://firebase.google.com/docs/flutter/setup#available-plugins)

1. In the Firebase console, open **Project settings → Your apps** and select or register a **Web** app. Use the web app’s Firebase configuration. [Firebase web setup](https://firebase.google.com/docs/web/setup)
2. If `firebase.web.json` is missing, copy `firebase.web.example.json` to `firebase.web.json` in the folder containing `pubspec.yaml`. Fill in the values from your Web app.

   | `firebase.web.json` field | Firebase Web config field |
   | --- | --- |
   | `FIREBASE_API_KEY` | `apiKey` |
   | `FIREBASE_APP_ID` | `appId` |
   | `FIREBASE_MESSAGING_SENDER_ID` | `messagingSenderId` |
   | `FIREBASE_PROJECT_ID` | `projectId` |
   | `FIREBASE_AUTH_DOMAIN` | `authDomain` |
   | `FIREBASE_STORAGE_BUCKET` | `storageBucket` |

3. Enable the **Email/Password** sign-in provider and configure Cloud Firestore and Cloud Storage with access rules for your project. Account profiles and fault reports use Firestore. Fault photos use Cloud Storage. [Firebase Authentication setup](https://firebase.google.com/docs/auth/flutter/password-auth) · [Firestore rules](https://firebase.google.com/docs/firestore/security/get-started) · [Cloud Storage setup](https://firebase.google.com/docs/storage/flutter/start)
4. From the folder containing `pubspec.yaml`, run the app.

   ```sh
   flutter pub get
   flutter run -d chrome --dart-define-from-file=firebase.web.json
   ```

In VS Code, open the folder containing `pubspec.yaml` and select **Cash Machine Maintenance (Chrome)** under **Run and Debug**. The launch configuration selects Chrome and loads `firebase.web.json`. [Dart Code launch configuration](https://dartcode.org/docs/launch-configuration/)

## Try the app without a Firebase project

For local testing, start the Auth, Firestore, and Storage emulators with the demo project ID. The emulator configuration and rules are for local testing. [Firebase Local Emulator Suite](https://firebase.google.com/docs/emulator-suite/install_and_configure)

```sh
firebase emulators:start --config firebase.emulators.json --project demo-cash-machine --only auth,firestore,storage
```

From a second terminal, start the web server and open [localhost:33265](http://localhost:33265) in Chrome. Use **Create an account** to register a local test user and choose a role.

```sh
flutter run -d web-server --web-port=33265 --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=ENABLE_TEST_ROLE_REGISTRATION=true
```

### Test camera and location on Android

Keep the Firebase emulators running. Start your Android emulator, find its device ID with `flutter devices`, and run the debug app.

```sh
flutter run -d <android-device-id> --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=ENABLE_TEST_ROLE_REGISTRATION=true
```

For a physical Android phone connected by USB with USB debugging enabled, use `adb reverse` to reach the local Firebase emulators from the phone.

```sh
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080
adb reverse tcp:9199 tcp:9199
flutter run -d <android-device-id> --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 --dart-define=ENABLE_TEST_ROLE_REGISTRATION=true
```
