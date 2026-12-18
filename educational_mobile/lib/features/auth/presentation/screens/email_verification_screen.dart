import 'dart:async';

import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import '../widgets/otp_code_field.dart';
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

  Timer? _countdownTimer;
  int _remainingSeconds = 60;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();

    setState(() {
      _remainingSeconds = 60;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        return;
      }

      setState(() => _remainingSeconds--);
    });
  }

  String get _countdownLabel {
    final String seconds = _remainingSeconds.toString().padLeft(2, '0');
    return '00:$seconds';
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
                    : 'We sent a six-digit verification code to $email. Enter the code below.',
                style: theme.textTheme.bodyLarge,
              ),
              if (!isVerified) ...[
                const SizedBox(height: AppSpacing.lg),
                OtpCodeField(controller: _code, enabled: !state.isLoading),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Enter all six digits. You can also paste the code.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (state.fieldErrors['code']?.firstOrNull case final error?)
                  _fieldError(context, error),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Verify email',
                  expand: true,
                  isLoading: state.isLoading,
                  onPressed: state.isLoading
                      ? null
                      : () => _verify(auth, email),
                ),
                const SizedBox(height: AppSpacing.md),
                Center(
                  child: _remainingSeconds > 0
                      ? Text(
                          'Resend code in $_countdownLabel',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      : TextButton(
                          onPressed: state.isLoading || email.isEmpty
                              ? null
                              : () => _resend(auth, email),
                          child: const Text('Resend verification code'),
                        ),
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

  Future<void> _resend(AuthController auth, String email) async {
    if (_remainingSeconds > 0 || auth.state.isLoading) {
      return;
    }

    await auth.resendVerificationCode(email);

    if (!mounted) {
      return;
    }

    if (auth.state.errorMessage == null) {
      _code.clear();
      _startCountdown();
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
