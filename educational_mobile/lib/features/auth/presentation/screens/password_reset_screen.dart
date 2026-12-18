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
    required this.resetToken,
    super.key,
  });

  final String email;
  final String resetToken;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirmation = TextEditingController();

  @override
  void dispose() {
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
      title: 'Create a new password',
      centerContent: true,
      child: AppCard(
        showShadow: true,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_reset_rounded,
                size: 44,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Create a new password',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Your email has been verified. Choose a strong new password for your AXORA account.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'New password',
                controller: _password,
                isPassword: true,
                enabled: !state.isLoading,
                validator: _validatePassword,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Confirm new password',
                controller: _confirmation,
                isPassword: true,
                enabled: !state.isLoading,
                validator: (value) {
                  if (value != _password.text) {
                    return 'Your passwords do not match.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Update password',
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

  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Use at least eight characters.';
    }

    return null;
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) return;

    final bool completed = await auth.completePasswordReset(
      email: widget.email,
      resetToken: widget.resetToken,
      password: _password.text,
      passwordConfirmation: _confirmation.text,
    );

    if (completed && mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const AuthGate()),
        (route) => false,
      );
    }
  }
}
