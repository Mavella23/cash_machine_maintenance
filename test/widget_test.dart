import 'dart:async';

import 'package:cash_machine_maintenance/main.dart';
import 'package:cash_machine_maintenance/models/user_model.dart';
import 'package:cash_machine_maintenance/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

class _TestUser extends Fake implements User {
  _TestUser(this.uid);

  @override
  final String uid;
}

class _TestAuthService extends Fake implements AuthService {
  final sessions = StreamController<User?>();
  late Future<UserRole?> Function() loadRole;
  String? _userId;

  @override
  Stream<User?> get authStateChanges => sessions.stream.map((user) {
    _userId = user?.uid;
    return user;
  });

  @override
  Future<UserModel?> fetchCurrentUser() async {
    final userId = _userId;
    final role = await loadRole();
    if (userId == null || role == null) return null;
    return UserModel(
      id: userId,
      name: 'Test',
      email: 'test@example.com',
      role: role,
    );
  }

  @override
  Future<void> signOut() async => sessions.add(null);
}

void main() {
  testWidgets('routes signed-out users and each signed-in role', (
    tester,
  ) async {
    final auth = _TestAuthService();
    addTearDown(auth.sessions.close);
    await tester.pumpWidget(
      MyApp(auth: auth, firestore: EmptyReportFirestore()),
    );

    expect(find.bySemanticsLabel('Checking sign-in'), findsOneWidget);
    auth.sessions.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);

    for (final (role, title) in [
      (UserRole.client, 'Client Home'),
      (UserRole.technician, 'Technician Dashboard'),
      (UserRole.admin, 'Admin Dashboard'),
    ]) {
      auth.loadRole = () async => role;
      auth.sessions.add(_TestUser(role.name));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);

      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text(title), findsNothing);
    }
  });

  testWidgets('a missing role blocks routing until a retry succeeds', (
    tester,
  ) async {
    final auth = _TestAuthService()..loadRole = () async => null;
    addTearDown(auth.sessions.close);
    await tester.pumpWidget(
      MyApp(auth: auth, firestore: EmptyReportFirestore()),
    );

    auth.sessions.add(_TestUser('user'));
    await tester.pumpAndSettle();
    expect(find.text('Your account does not have a role yet.'), findsOneWidget);
    expect(find.text('Client Home'), findsNothing);

    auth.loadRole = () async => throw StateError('Lookup failed');
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load your account role.'), findsOneWidget);

    auth.loadRole = () async => UserRole.technician;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Technician Dashboard'), findsOneWidget);
  });

  testWidgets('switching accounts discards a previous session’s role lookup', (
    tester,
  ) async {
    final previousRole = Completer<UserRole?>();
    final auth = _TestAuthService()..loadRole = () => previousRole.future;
    addTearDown(auth.sessions.close);
    await tester.pumpWidget(
      MyApp(auth: auth, firestore: EmptyReportFirestore()),
    );

    auth.sessions.add(_TestUser('first'));
    await tester.pump();
    expect(find.bySemanticsLabel('Loading account role'), findsOneWidget);

    auth.loadRole = () async => UserRole.client;
    auth.sessions.add(_TestUser('second'));
    await tester.pumpAndSettle();
    previousRole.complete(UserRole.admin);
    await tester.pumpAndSettle();

    expect(find.text('Client Home'), findsOneWidget);
    expect(find.text('Admin Dashboard'), findsNothing);
  });
}
