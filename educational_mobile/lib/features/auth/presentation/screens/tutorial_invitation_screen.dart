import 'package:educational_mobile/core/network/api_exception.dart';
import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/tutorial_invitation.dart';
import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import 'account_type_selection_screen.dart';
import '../auth_gate.dart';
import 'email_verification_screen.dart';
import 'login_screen.dart';

class TutorialInvitationScreen extends StatefulWidget {
  const TutorialInvitationScreen({required this.token, super.key});

  final String token;

  @override
  State<TutorialInvitationScreen> createState() =>
      _TutorialInvitationScreenState();
}

class _TutorialInvitationScreenState extends State<TutorialInvitationScreen> {
  bool _started = false;
  late Future<TutorialInvitation> _invitation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _invitation = AuthScope.of(context).previewInvitation(widget.token);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);

    return AnimatedBuilder(
      animation: auth,
      builder: (BuildContext context, Widget? child) {
        return AuthPageScaffold(
          title: 'Tutorial invitation',
          centerContent: true,
          child: FutureBuilder<TutorialInvitation>(
            future: _invitation,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<TutorialInvitation> snapshot,
                ) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError || !snapshot.hasData) {
                    return _invitationError(snapshot.error);
                  }

                  return _invitationDetails(auth, snapshot.data!);
                },
          ),
        );
      },
    );
  }

  Widget _invitationDetails(
    AuthController auth,
    TutorialInvitation invitation,
  ) {
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);
    final String role = _roleLabel(invitation.role);

    return AppCard(
      showShadow: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.group_add_outlined,
            size: 42,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'You are invited to ${invitation.tutorialName}',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Invitation role: $role', style: theme.textTheme.bodyLarge),
          if (invitation.expiresAt != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Expires ${invitation.expiresAt!.toLocal().toString().split('.').first}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (!state.isAuthenticated) ...[
            Text(
              'Sign in to your existing account to accept this invitation. Memberships and roles remain connected to that account.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Sign in to accept',
              expand: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Create an account first',
              variant: AppButtonVariant.outlined,
              expand: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AccountTypeSelectionScreen(),
                ),
              ),
            ),
          ] else if (!state.user!.isEmailVerified) ...[
            Text(
              'Verify your email before joining this tutorial.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Verify email',
              expand: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const EmailVerificationScreen(),
                ),
              ),
            ),
          ] else if (state.isLoading) ...[
            const Center(child: CircularProgressIndicator()),
          ] else ...[
            AppButton(
              label: 'Accept invitation',
              expand: true,
              onPressed: () => _accept(auth),
            ),
          ],
        ],
      ),
    );
  }

  Widget _invitationError(Object? error) {
    final String message = switch (error) {
      ApiException exception =>
        exception.fieldErrors['invitation']?.first ?? exception.safeMessage,
      NetworkException exception => exception.message,
      _ => 'This invitation is no longer available. Ask the tutorial owner for a new link.',
    };

    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.link_off_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Future<void> _accept(AuthController auth) async {
    final bool accepted = await auth.acceptInvitation(widget.token);
    if (accepted && mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const AuthGate()),
        (route) => false,
      );
    }
  }

  static String _roleLabel(String role) {
    return role
        .split('_')
        .map((String part) {
          if (part.isEmpty) {
            return part;
          }

          return '${part[0].toUpperCase()}${part.substring(1)}';
        })
        .join(' ');
  }
}
