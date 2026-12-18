import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import '../auth_gate.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({
    required this.email,
    super.key,
  });

  final String email;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirmation = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Choose a new password',
      centerContent: true,
      child: AppCard(
        showShadow: true,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lock_reset_outlined,
                size: 40,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Set a new password', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Enter the six-digit code sent to ${widget.email}, then choose a new password.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Six-digit reset code',
                controller: _code,
                keyboardType: TextInputType.number,
                enabled: !state.isLoading,
                validator: (String? value) =>
                    value == null || !RegExp(r'^\d{6}$').hasMatch(value.trim())
                    ? 'Enter the six-digit code from your email.'
                    : null,
              ),
              if (state.fieldErrors['code']?.firstOrNull case final error?)
                _fieldError(context, error),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'New password',
                controller: _password,
                isPassword: true,
                enabled: !state.isLoading,
                validator: _validatePassword,
              ),
              if (state.fieldErrors['password']?.firstOrNull case final error?)
                _fieldError(context, error),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Confirm new password',
                controller: _confirmation,
                isPassword: true,
                enabled: !state.isLoading,
                validator: (String? value) =>
                    value != _password.text ? 'Passwords do not match.' : null,
              ),
              if (state.fieldErrors['password_confirmation']?.firstOrNull
                  case final error?)
                _fieldError(context, error),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Reset password',
                expand: true,
                isLoading: state.isLoading,
                onPressed: state.isLoading ? null : () => _submit(auth),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldError(BuildContext context, String message) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Use at least 8 characters.';
    }

    return null;
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final bool reset = await auth.resetPassword(
      email: widget.email,
      code: _code.text.trim(),
      password: _password.text,
      passwordConfirmation: _confirmation.text,
    );

    if (reset && mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const AuthGate()),
        (route) => false,
      );
    }
  }
}
