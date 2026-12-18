import 'dart:async';

import 'package:cash_machine_maintenance/main.dart';
import 'package:cash_machine_maintenance/models/user_model.dart';
import 'package:cash_machine_maintenance/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

const _testId = 'new-user';
const _testEmail = 'alex@example.com';

class _SignedInUser extends Fake implements User {
  @override
  String get uid => _testId;
}

class _ScreenAuth extends Fake implements AuthService {
  _ScreenAuth({this.canSelectRegistrationRole = false});

  @override
  final bool canSelectRegistrationRole;

  final sessions = StreamController<User?>();
  final loginResult = Completer<UserCredential>();
  final registrationResult = Completer<UserModel>();
  UserModel? profile;
  UserRole? requestedRole;
  int loginAttempts = 0;
  int registrationAttempts = 0;
  int roleLookups = 0;

  @override
  Stream<User?> get authStateChanges => sessions.stream;

  @override
  Future<UserCredential> login({
    required String email,
    required String password,
  }) {
    loginAttempts++;
    return loginResult.future;
  }

  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.client,
  }) async {
    registrationAttempts++;
    requestedRole = role;
    sessions.add(_SignedInUser());
    final user = await registrationResult.future;
    return profile = user;
  }

  @override
  Future<UserModel> completeRegistration({
    required String userId,
    required String name,
    UserRole role = UserRole.client,
  }) async {
    expect(userId, _testId);
    return profile = UserModel(
      id: userId,
      name: name,
      email: _testEmail,
      role: role,
    );
  }

  @override
  Future<UserModel?> fetchCurrentUser() async {
    roleLookups++;
    return profile;
  }
}

Future<void> _showLogin(WidgetTester tester, _ScreenAuth auth) async {
  addTearDown(auth.sessions.close);
  await tester.pumpWidget(MyApp(auth: auth, firestore: EmptyReportFirestore()));
  auth.sessions.add(null);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _fillRegistration(WidgetTester tester) async {
  await tester.tap(find.text('Create an account'));
  await tester.pumpAndSettle();
  await tester.enterText(_field('Full name'), 'Alex');
  await tester.enterText(_field('Email'), _testEmail);
  await tester.enterText(_field('Password'), 'test-password');
}

void main() {
  testWidgets(
    'sign-in validates, shows progress, and handles invalid credentials',
    (tester) async {
      final auth = _ScreenAuth();
      await _showLogin(tester, auth);

      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email.'), findsOneWidget);
      expect(auth.loginAttempts, 0);

      await tester.enterText(_field('Email'), _testEmail);
      await tester.enterText(_field('Password'), 'test-password');
      await tester.tap(find.text('Sign in'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      auth.loginResult.completeError(
        FirebaseAuthException(code: 'invalid-credential'),
      );
      await tester.pumpAndSettle();

      expect(find.text('The email or password is incorrect.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(auth.loginAttempts, 1);
    },
  );

  testWidgets(
    'test role survives a profile write retry and routes after completion',
    (tester) async {
      final auth = _ScreenAuth(canSelectRegistrationRole: true);
      await _showLogin(tester, auth);
      await _fillRegistration(tester);

      await tester.tap(find.byType(DropdownButtonFormField<UserRole>));
      await tester.pumpAndSettle();
      expect(find.text('Client'), findsWidgets);
      expect(find.text('Technician'), findsOneWidget);
      await tester.tap(find.text('Admin').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pump();
      expect(find.text('Creating account…'), findsOneWidget);
      expect(auth.requestedRole, UserRole.admin);
      expect(auth.roleLookups, 0);

      auth.registrationResult.completeError(
        RegistrationProfileException(
          _testId,
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Your account was created.'), findsOneWidget);
      expect(_field('Password'), findsNothing);

      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();
      expect(find.text('Admin Dashboard'), findsOneWidget);
      expect(auth.registrationAttempts, 1);
    },
  );

  testWidgets('registration defaults to Client with test roles disabled', (
    tester,
  ) async {
    final auth = _ScreenAuth();
    await _showLogin(tester, auth);
    await _fillRegistration(tester);

    expect(find.byType(DropdownButtonFormField<UserRole>), findsNothing);
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pump();
    expect(auth.requestedRole, UserRole.client);
    auth.registrationResult.complete(
      const UserModel(
        id: _testId,
        name: 'Alex',
        email: _testEmail,
        role: UserRole.client,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Client Home'), findsOneWidget);
  });
}
