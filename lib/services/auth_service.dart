import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';

class RegistrationProfileException implements Exception {
  const RegistrationProfileException(this.userId, this.cause);

  final String userId;
  final FirebaseException cause;
}

/// Create after the app has initialized Firebase.
class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  bool get canSelectRegistrationRole =>
      kDebugMode && const bool.fromEnvironment('ENABLE_TEST_ROLE_REGISTRATION');

  Future<UserCredential> login({
    required String email,
    required String password,
  }) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  /// Roles other than Client are available in opted-in debug builds.
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.client,
  }) async {
    final displayName = _validateRegistration(name, role);
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('Registration did not return a Firebase user.');
    }
    try {
      return await _createProfile(user, displayName, role);
    } on FirebaseException catch (error) {
      throw RegistrationProfileException(user.uid, error);
    }
  }

  /// Retry profile setup after Auth succeeded and the profile write failed.
  Future<UserModel> completeClientRegistration({required String name}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to finish registration.');
    }
    return completeRegistration(userId: user.uid, name: name);
  }

  Future<UserModel> completeRegistration({
    required String userId,
    required String name,
    UserRole role = UserRole.client,
  }) async {
    final displayName = _validateRegistration(name, role);
    final user = _auth.currentUser;
    if (user == null || user.uid != userId) {
      throw StateError(
        'Sign in to the original account to finish registration.',
      );
    }
    return _createProfile(user, displayName, role);
  }

  String _validateRegistration(String name, UserRole role) {
    if (role != UserRole.client && !canSelectRegistrationRole) {
      throw ArgumentError.value(
        role,
        'role',
        'Public registration is for clients.',
      );
    }
    final displayName = name.trim();
    if (displayName.isEmpty) throw ArgumentError('Name is required.');
    return displayName;
  }

  Future<UserModel> _createProfile(User user, String name, UserRole role) {
    final email = user.email;
    if (email == null) {
      throw StateError('An email account is required for client registration.');
    }
    final profile = UserModel(
      id: user.uid,
      name: name,
      email: email,
      role: role,
    );
    final reference = _users.doc(user.uid);
    return _firestore.runTransaction((transaction) async {
      final existing = (await transaction.get(reference)).data();
      if (existing != null) {
        return UserModel.fromMap(existing, documentId: user.uid);
      }
      transaction.set(reference, profile.toMap());
      return profile;
    });
  }

  /// Returns null when signed out or when profile setup is still pending.
  Future<UserModel?> fetchCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final snapshot = await _users
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));
    final data = snapshot.data();
    if (data == null || _auth.currentUser?.uid != user.uid) return null;

    return UserModel.fromMap(data, documentId: snapshot.id);
  }

  Future<UserRole?> fetchUserRole() async => (await fetchCurrentUser())?.role;

  Future<void> signOut() => _auth.signOut();
}
