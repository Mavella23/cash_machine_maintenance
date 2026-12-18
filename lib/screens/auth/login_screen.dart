import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import 'auth_form.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth, required this.onRegister});

  final AuthService auth;
  final VoidCallback onRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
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
    try {
      await widget.auth.login(
        email: _email.text.trim(),
        password: _password.text,
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.code) {
          'invalid-credential' ||
          'user-not-found' ||
          'wrong-password' => 'The email or password is incorrect.',
          'invalid-email' => 'Enter a valid email address.',
          'network-request-failed' => 'Check your connection and try again.',
          'too-many-requests' => 'Too many attempts. Try again later.',
          'user-disabled' => 'This account has been disabled.',
          _ => 'Could not sign in. Please try again.',
        };
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthForm(
    title: 'Cash Machine Maintenance',
    formKey: _formKey,
    actionLabel: 'Sign in',
    busyLabel: 'Signing in…',
    submitting: _submitting,
    onSubmit: _submit,
    error: _error,
    fields: [
      TextFormField(
        controller: _email,
        enabled: !_submitting,
        autofillHints: const [AutofillHints.username],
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
        isNewPassword: false,
        onSubmitted: (_) => _submit(),
      ),
    ],
    secondaryAction: TextButton(
      onPressed: _submitting ? null : widget.onRegister,
      child: const Text('Create an account'),
    ),
  );
}
