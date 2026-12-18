import 'dart:async';

import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import '../widgets/otp_code_field.dart';
import 'password_reset_screen.dart';

class PasswordResetOtpScreen extends StatefulWidget {
  const PasswordResetOtpScreen({required this.email, super.key});

  final String email;

  @override
  State<PasswordResetOtpScreen> createState() => _PasswordResetOtpScreenState();
}

class _PasswordResetOtpScreenState extends State<PasswordResetOtpScreen> {
  final TextEditingController _code = TextEditingController();

  Timer? _timer;
  int _secondsRemaining = 60;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();

    setState(() {
      _secondsRemaining = 60;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Verify your email',
      centerContent: true,
      child: AppCard(
        showShadow: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(
                  Icons.mark_email_read_rounded,
                  size: 36,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: Text(
                'Check your inbox',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Enter the six-digit code we sent to:',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: Text(
                widget.email,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            OtpCodeField(controller: _code, enabled: !state.isLoading),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                state.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Verify code',
              expand: true,
              isLoading: state.isLoading,
              onPressed: state.isLoading ? null : () => _verify(auth),
            ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: _secondsRemaining > 0
                  ? Text(
                      'Resend code in ${_secondsRemaining}s',
                      style: theme.textTheme.bodySmall,
                    )
                  : TextButton(
                      onPressed: state.isLoading ? null : () => _resend(auth),
                      child: const Text('Resend verification code'),
                    ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: TextButton(
                onPressed: state.isLoading
                    ? null
                    : () => Navigator.of(context).maybePop(),
                child: const Text('Change email address'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _verify(AuthController auth) async {
    if (!RegExp(r'^\d{6}$').hasMatch(_code.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter all six digits.')),
      );
      return;
    }

    final String? resetToken = await auth.verifyPasswordResetCode(
      email: widget.email,
      code: _code.text,
    );

    if (resetToken != null && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              PasswordResetScreen(email: widget.email, resetToken: resetToken),
        ),
      );
    }
  }

  Future<void> _resend(AuthController auth) async {
    final bool requested = await auth.requestPasswordReset(widget.email);

    if (requested && mounted) {
      _code.clear();
      _startCountdown();
    }
  }
}
