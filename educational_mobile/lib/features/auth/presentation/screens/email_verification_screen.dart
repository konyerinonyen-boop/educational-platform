import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import 'login_screen.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final String email = state.user?.email ?? state.registrationEmail ?? '';
    final bool isAuthenticated = state.isAuthenticated;
    final bool isVerified = state.user?.isEmailVerified ?? false;
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Verify your email',
      showBackButton: false,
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
                Icons.mark_email_unread_outlined,
                size: 44,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                isVerified ? 'Email verified' : 'Check your inbox',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                isVerified
                    ? 'Your email address has been verified.'
                    : 'We sent a six-digit verification code to $email. Enter it below to verify your account.',
                style: theme.textTheme.bodyLarge,
              ),
              if (!isVerified) ...[
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  label: 'Six-digit verification code',
                  controller: _code,
                  keyboardType: TextInputType.number,
                  enabled: !state.isLoading,
                  validator: (value) {
                    if (value == null ||
                        !RegExp(r'^\d{6}$').hasMatch(value.trim())) {
                      return 'Enter the six-digit code from your email.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Verify email',
                  expand: true,
                  isLoading: state.isLoading,
                  onPressed: state.isLoading
                      ? null
                      : () => _verify(auth, email),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: state.isLoading || email.isEmpty
                      ? null
                      : () => auth.resendVerificationCode(email),
                  child: const Text('Resend verification code'),
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Continue',
                  expand: true,
                  onPressed: () {
                    if (isAuthenticated) {
                      Navigator.of(context).maybePop();
                    } else {
                      _goToLogin(auth);
                    }
                  },
                ),
              ],
              if (!isAuthenticated && !isVerified) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: state.isLoading ? null : () => _goToLogin(auth),
                  child: const Text('Back to sign in'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _verify(AuthController auth, String email) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final bool verified = await auth.verifyEmailCode(
      email: email,
      code: _code.text.trim(),
    );

    if (verified && mounted && !auth.state.isAuthenticated) {
      _goToLogin(auth);
    }
  }

  void _goToLogin(AuthController auth) {
    auth.clearRegistration();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }
}
