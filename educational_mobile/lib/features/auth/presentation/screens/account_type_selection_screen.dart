import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/account_type.dart';
import '../widgets/auth_page_scaffold.dart';
import 'registration_screen.dart';

class AccountTypeSelectionScreen extends StatelessWidget {
  const AccountTypeSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Create an account',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How will you use EduPlatform?',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Choose an account type to see the relevant registration details.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.xl),
          for (final AccountType accountType in AccountType.values) ...[
            _AccountTypeCard(
              accountType: accountType,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RegistrationScreen(accountType: accountType),
                ),
              ),
            ),
            if (accountType != AccountType.values.last)
              const SizedBox(height: AppSpacing.md),
          ],
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Account access is assigned by the server. Tutorial staff join through a server-issued invitation.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AccountTypeCard extends StatelessWidget {
  const _AccountTypeCard({required this.accountType, required this.onTap});

  final AccountType accountType;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final IconData icon = switch (accountType) {
      AccountType.student => Icons.school_outlined,
      AccountType.teacher => Icons.cast_for_education_outlined,
      AccountType.tutorialOwner => Icons.apartment_outlined,
    };

    return AppCard(
      onTap: onTap,
      showShadow: true,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(icon, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(accountType.label, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  accountType.description,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(Icons.arrow_forward_ios, size: 16),
        ],
      ),
    );
  }
}
