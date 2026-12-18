import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'models/user_model.dart';
import 'screens/admin/admin_dashboard.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/client/client_home.dart';
import 'screens/technician/tech_dashboard.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (kDebugMode &&
        (kIsWeb || isAndroid) &&
        const bool.fromEnvironment('USE_FIREBASE_EMULATORS')) {
      const projectId = 'demo-cash-machine';
      const host = String.fromEnvironment(
        'FIREBASE_EMULATOR_HOST',
        defaultValue: kIsWeb ? '127.0.0.1' : '10.0.2.2',
      );
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'ADemoProjectApiKey000000000000000000000',
          appId: kIsWeb ? '1:1:web:1' : '1:1:android:1',
          messagingSenderId: '1',
          projectId: projectId,
          storageBucket: '$projectId.appspot.com',
        ),
      );
      await FirebaseAuth.instance.useAuthEmulator(
        host,
        9099,
        automaticHostMapping: false,
      );
      FirebaseFirestore.instance.useFirestoreEmulator(
        host,
        8080,
        automaticHostMapping: false,
      );
      await FirebaseStorage.instance.useStorageEmulator(
        host,
        9199,
        automaticHostMapping: false,
      );
    } else {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } on FirebaseException catch (error) {
    debugPrint('Firebase startup failed (${error.code}).');
    runApp(
      const _StartupError(
        'Firebase could not start. Check the app configuration.',
      ),
    );
    return;
  } on StateError catch (error) {
    runApp(_StartupError(error.message));
    return;
  } on UnsupportedError catch (error) {
    runApp(
      _StartupError(
        error.message ?? 'Firebase is unavailable on this platform.',
      ),
    );
    return;
  }

  runApp(MyApp(auth: AuthService()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.auth, this.firestore});

  final AuthService auth;
  final FirestoreService? firestore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cash Machine Maintenance',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: _AuthGate(auth: auth, firestore: firestore),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.auth, required this.firestore});

  final AuthService auth;
  final FirestoreService? firestore;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late Stream<User?> _authState = widget.auth.authStateChanges;
  bool _registrationOpen = false;

  Future<void> _openRegistration() async {
    if (_registrationOpen) return;
    setState(() => _registrationOpen = true);
    try {
      await RegisterScreen.open(context, auth: widget.auth);
    } finally {
      if (mounted) setState(() => _registrationOpen = false);
    }
  }

  @override
  void didUpdateWidget(covariant _AuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      _authState = widget.auth.authStateChanges;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authState,
      builder: (context, snapshot) {
        // Firebase signs the user in before registration writes their profile.
        if (_registrationOpen) {
          return LoginScreen(auth: widget.auth, onRegister: _openRegistration);
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen(label: 'Checking sign-in');
        }
        if (snapshot.hasError) {
          return _SessionScreen(
            title: 'Sign-in unavailable',
            message: 'Could not check your sign-in status.',
            onRetry: () =>
                setState(() => _authState = widget.auth.authStateChanges),
          );
        }
        final user = snapshot.data;
        if (user == null) {
          return LoginScreen(auth: widget.auth, onRegister: _openRegistration);
        }
        return _RoleGate(
          key: ValueKey(user.uid),
          auth: widget.auth,
          userId: user.uid,
          firestore: widget.firestore,
        );
      },
    );
  }
}

class _RoleGate extends StatefulWidget {
  const _RoleGate({
    super.key,
    required this.auth,
    required this.userId,
    required this.firestore,
  });

  final AuthService auth;
  final String userId;
  final FirestoreService? firestore;

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  Future<UserModel?>? _profile;

  @override
  void didUpdateWidget(covariant _RoleGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      _profile = null;
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.auth.signOut();
    } on FirebaseAuthException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    }
  }

  Future<void> _finishRegistration() async {
    final saved = await RegisterScreen.open(
      context,
      auth: widget.auth,
      profileUserId: widget.userId,
    );
    if (mounted && saved == true) setState(() => _profile = null);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      future: _profile ??= widget.auth.fetchCurrentUser(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LoadingScreen(label: 'Loading account role');
        }
        final profile = snapshot.data;
        if (profile == null || profile.id != widget.userId) {
          return _SessionScreen(
            title: 'Account unavailable',
            message: snapshot.hasError
                ? 'Could not load your account role.'
                : 'Your account does not have a role yet.',
            onRetry: () => setState(() => _profile = null),
            onSignOut: _signOut,
            onFinishRegistration: snapshot.hasError
                ? null
                : _finishRegistration,
          );
        }
        if (profile.role == UserRole.client) {
          return ClientHome(
            client: profile,
            firestore: widget.firestore,
            onSignOut: _signOut,
          );
        }
        if (profile.role == UserRole.admin) {
          return AdminDashboard(
            admin: profile,
            firestore: widget.firestore,
            onSignOut: _signOut,
          );
        }

        return TechDashboard(
          technician: profile,
          firestore: widget.firestore,
          onSignOut: _signOut,
        );
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: CircularProgressIndicator(semanticsLabel: label)),
  );
}

class _SessionScreen extends StatelessWidget {
  const _SessionScreen({
    required this.title,
    this.message,
    this.onRetry,
    this.onSignOut,
    this.onFinishRegistration,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final VoidCallback? onSignOut;
  final VoidCallback? onFinishRegistration;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        if (onSignOut != null)
          IconButton(
            tooltip: 'Sign out',
            onPressed: onSignOut,
            icon: const Icon(Icons.logout),
          ),
      ],
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message != null) Text(message!, textAlign: TextAlign.center),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Try again')),
            if (onFinishRegistration != null)
              TextButton(
                onPressed: onFinishRegistration,
                child: const Text('Finish registration'),
              ),
          ],
        ),
      ),
    ),
  );
}

class _StartupError extends StatelessWidget {
  const _StartupError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: _SessionScreen(title: 'App unavailable', message: message),
  );
}
