import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import 'auth_form.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.auth, this.profileUserId});

  final AuthService auth;
  final String? profileUserId;

  static Future<bool?> open(
    BuildContext context, {
    required AuthService auth,
    String? profileUserId,
  }) => Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => RegisterScreen(auth: auth, profileUserId: profileUserId),
    ),
  );

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late String? _profileUserId = widget.profileUserId;
  UserRole _role = UserRole.client;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    final profileUserId = _profileUserId;
    final name = _name.text.trim();
    final role = widget.auth.canSelectRegistrationRole
        ? _role
        : UserRole.client;

    try {
      if (profileUserId == null) {
        await widget.auth.register(
          name: name,
          email: _email.text.trim(),
          password: _password.text,
          role: role,
        );
      } else {
        await widget.auth.completeRegistration(
          userId: profileUserId,
          name: name,
          role: role,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on RegistrationProfileException catch (error) {
      if (!mounted) return;
      _password.clear();
      setState(() {
        _profileUserId = error.userId;
        _error = 'Your account was created. ${_profileError(error.cause)}';
      });
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = profileUserId != null
            ? _profileError(error)
            : _accountError(error),
      );
    } on StateError {
      if (!mounted) return;
      setState(() {
        _error = profileUserId == null
            ? 'Could not complete registration. Try signing in.'
            : 'Sign in to the original account to finish registration.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _accountError(FirebaseException error) => switch (error.code) {
    'email-already-in-use' =>
      'An account already uses this email. Try signing in.',
    'invalid-email' => 'Enter a valid email address.',
    'weak-password' => 'Choose a stronger password.',
    'network-request-failed' => 'Check your connection and try again.',
    'too-many-requests' => 'Too many attempts. Try again later.',
    _ => 'Could not create your account. Please try again.',
  };

  String _profileError(FirebaseException error) => switch (error.code) {
    'permission-denied' =>
      'The project does not allow this profile to be saved.',
    'unavailable' || 'deadline-exceeded' || 'network-request-failed' =>
      'Could not save your profile. Check your connection and try again.',
    _ => 'Could not save your profile. Please try again.',
  };

  @override
  Widget build(BuildContext context) {
    final needsProfileOnly = _profileUserId != null;
    return PopScope(
      canPop: !_submitting,
      child: AuthForm(
        title: 'Registration',
        formKey: _formKey,
        actionLabel: needsProfileOnly ? 'Save profile' : 'Create account',
        busyLabel: needsProfileOnly ? 'Saving profile…' : 'Creating account…',
        submitting: _submitting,
        onSubmit: _submit,
        error: _error,
        fields: [
          TextFormField(
            controller: _name,
            enabled: !_submitting,
            autofillHints: const [AutofillHints.name],
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Full name',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your name.'
                : null,
          ),
          if (!needsProfileOnly) ...[
            TextFormField(
              controller: _email,
              enabled: !_submitting,
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
              validator: validateEmail,
            ),
            AuthPasswordField(
              controller: _password,
              enabled: !_submitting,
              isNewPassword: true,
              onSubmitted: (_) => _submit(),
            ),
          ],
          if (widget.auth.canSelectRegistrationRole)
            DropdownButtonFormField<UserRole>(
              initialValue: _role,
              decoration: const InputDecoration(
                labelText: 'Test role',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: UserRole.client, child: Text('Client')),
                DropdownMenuItem(
                  value: UserRole.technician,
                  child: Text('Technician'),
                ),
                DropdownMenuItem(value: UserRole.admin, child: Text('Admin')),
              ],
              onChanged: _submitting
                  ? null
                  : (role) {
                      if (role != null) setState(() => _role = role);
                    },
            ),
        ],
      ),
    );
  }
}
