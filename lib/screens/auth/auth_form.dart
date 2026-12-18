import 'package:flutter/material.dart';

class AuthForm extends StatelessWidget {
  const AuthForm({
    super.key,
    required this.title,
    required this.formKey,
    required this.fields,
    required this.actionLabel,
    required this.busyLabel,
    required this.submitting,
    required this.onSubmit,
    this.error,
    this.secondaryAction,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> fields;
  final String actionLabel;
  final String busyLabel;
  final bool submitting;
  final VoidCallback onSubmit;
  final String? error;
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AutofillGroup(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, field) in fields.indexed) ...[
                            if (index > 0) const SizedBox(height: 16),
                            field,
                          ],
                          if (error case final message?) ...[
                            const SizedBox(height: 16),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                message,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: submitting ? null : onSubmit,
                            child: submitting
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Flexible(child: Text(busyLabel)),
                                    ],
                                  )
                                : Text(actionLabel),
                          ),
                          if (secondaryAction case final action?) ...[
                            const SizedBox(height: 8),
                            action,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthPasswordField extends StatefulWidget {
  const AuthPasswordField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.isNewPassword,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool isNewPassword;
  final ValueChanged<String> onSubmitted;

  @override
  State<AuthPasswordField> createState() => _AuthPasswordFieldState();
}

class _AuthPasswordFieldState extends State<AuthPasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    autofillHints: [
      widget.isNewPassword ? AutofillHints.newPassword : AutofillHints.password,
    ],
    obscureText: _obscured,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: TextInputAction.done,
    onFieldSubmitted: widget.onSubmitted,
    decoration: InputDecoration(
      labelText: 'Password',
      border: const OutlineInputBorder(),
      suffixIcon: IconButton(
        onPressed: widget.enabled
            ? () => setState(() => _obscured = !_obscured)
            : null,
        tooltip: _obscured ? 'Show password' : 'Hide password',
        icon: Icon(
          _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
    validator: (value) =>
        value == null || value.isEmpty ? 'Enter your password.' : null,
  );
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Enter your email.';
  return RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(email)
      ? null
      : 'Enter a valid email address.';
}
