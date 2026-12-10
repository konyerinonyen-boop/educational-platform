import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import 'login_screen.dart';

class EmailVerificationScreen extends StatelessWidget {
  const EmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final bool hasSession = state.isAuthenticated;
    final bool isVerified = state.user?.isEmailVerified ?? false;
    final String email = state.user?.email ?? state.registrationEmail ?? '';
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Verify your email',
      showBackButton: false,
      centerContent: true,
      child: AppCard(
        showShadow: true,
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
                  : email.isEmpty
                  ? 'Follow the signed verification link sent to your email address.'
                  : 'Follow the signed verification link sent to $email.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            const SizedBox(height: AppSpacing.lg),
            if (hasSession && isVerified) ...[
              AppButton(
                label: 'Continue',
                expand: true,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ] else if (hasSession) ...[
              AppButton(
                label: 'Resend verification email',
                icon: Icons.forward_to_inbox_outlined,
                expand: true,
                isLoading: state.isLoading,
                onPressed: state.isLoading
                    ? null
                    : auth.resendVerificationNotification,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'I verified my email',
                variant: AppButtonVariant.outlined,
                expand: true,
                isLoading: state.isLoading,
                onPressed: state.isLoading
                    ? null
                    : () => _refreshVerification(context, auth),
              ),
            ] else ...[
              Text(
                'Your account was created. Sign in after opening the link to check its current verification status or request another email.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Continue to sign in',
                expand: true,
                onPressed: () {
                  auth.clearRegistration();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(
                      builder: (_) => const LoginScreen(),
                    ),
                    (route) => route.isFirst,
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _refreshVerification(
    BuildContext context,
    AuthController auth,
  ) async {
    await auth.refreshUser();

    if (!context.mounted) {
      return;
    }

    if (auth.state.user?.isEmailVerified != true) {
      auth.showNotice(
        'The API still reports this email as unverified. Open the signed link, then check again.',
        type: AuthNoticeType.warning,
      );
    }
  }
}
