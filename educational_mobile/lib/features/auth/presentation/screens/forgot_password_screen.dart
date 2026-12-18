import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import 'password_reset_otp_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Reset your password',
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
                'Forgot your password?',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Enter the email address associated with your AXORA account. We will send you a six-digit verification code.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Email address',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                prefixIcon: Icons.alternate_email,
                enabled: !state.isLoading,
                validator: _validateEmail,
                onFieldSubmitted: (_) => _submit(auth),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Send verification code',
                expand: true,
                isLoading: state.isLoading,
                onPressed: state.isLoading ? null : () => _submit(auth),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Back to sign in',
                variant: AppButtonVariant.outlined,
                expand: true,
                onPressed: state.isLoading
                    ? null
                    : () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your email address.';
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
      return 'Enter a valid email address.';
    }

    return null;
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) return;

    final String email = _email.text.trim();

    final bool requested = await auth.requestPasswordReset(email);

    if (requested && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PasswordResetOtpScreen(email: email),
        ),
      );
    }
  }
}
