import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/auth_page_scaffold.dart';
import 'account_type_selection_screen.dart';
import 'login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({this.errorMessage, super.key});

  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Welcome',
      showBackButton: false,
      centerContent: true,
      maxWidth: 620,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AuthBrandMark(),
          const SizedBox(height: AppSpacing.xxl),
          const AppStatusBadge(
            label: 'LEARN WITH CONFIDENCE',
            tone: AppStatusTone.info,
            icon: Icons.auto_awesome_outlined,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Build your next\nbig achievement.',
            style: theme.textTheme.displaySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'A focused learning space for students, teachers and tutorial centres.',
            style: theme.textTheme.bodyLarge,
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AuthMessageBanner(message: errorMessage!),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Create an account',
            icon: Icons.arrow_forward,
            expand: true,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AccountTypeSelectionScreen(),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'I already have an account',
            variant: AppButtonVariant.outlined,
            expand: true,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Your account and learning profile are managed securely.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
