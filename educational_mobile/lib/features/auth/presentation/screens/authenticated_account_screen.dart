import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/auth_user.dart';
import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';

class AuthenticatedAccountScreen extends StatelessWidget {
  const AuthenticatedAccountScreen({required this.user, super.key});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);
    final String accountType = _accountTypeLabel(user.roles);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your account'),
        actions: [
          TextButton.icon(
            onPressed: state.isLoading ? null : auth.logout,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: AppResponsiveContent(
        maxWidth: 720,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          children: [
            Text(
              'Hello, ${user.firstName.isEmpty ? user.name : user.firstName}',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Your authentication is connected. Role-specific dashboards are not part of this release.',
              style: theme.textTheme.bodyLarge,
            ),
            if (state.noticeMessage != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AuthMessageBanner(message: state.noticeMessage!, isError: false),
            ],
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AuthMessageBanner(message: state.errorMessage!),
            ],
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              showShadow: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Account details', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                  _AccountDetail(label: 'Name', value: user.name),
                  const SizedBox(height: AppSpacing.md),
                  _AccountDetail(label: 'Email', value: user.email),
                  const SizedBox(height: AppSpacing.md),
                  _AccountDetail(label: 'Account type', value: accountType),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Text('Email status', style: theme.textTheme.labelLarge),
                      const Spacer(),
                      AppStatusBadge(
                        label: user.isEmailVerified ? 'Verified' : 'Unverified',
                        tone: user.isEmailVerified
                            ? AppStatusTone.success
                            : AppStatusTone.warning,
                        icon: user.isEmailVerified
                            ? Icons.verified_outlined
                            : Icons.mark_email_unread_outlined,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (user.teacherProfile != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Teaching profile', style: theme.textTheme.titleLarge),
                    if (user.teacherProfile!.qualification case final value?)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(value, style: theme.textTheme.bodyMedium),
                      ),
                    if (user.teacherProfile!.subjects.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          user.teacherProfile!.subjects.join(' · '),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (user.studentProfile != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Study profile', style: theme.textTheme.titleLarge),
                    if (user.studentProfile!.schoolName case final value?)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(value, style: theme.textTheme.bodyMedium),
                      ),
                    if (user.studentProfile!.educationLevel case final value?)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(value, style: theme.textTheme.bodyMedium),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _accountTypeLabel(List<String> roles) {
    if (roles.contains('student')) {
      return 'Student';
    }

    if (roles.contains('teacher')) {
      return 'Teacher';
    }

    if (roles.contains('tutorial_owner')) {
      return 'Tutorial owner';
    }

    if (roles.contains('tutorial_staff')) {
      return 'Tutorial staff';
    }

    if (roles.contains('platform_admin')) {
      return 'Platform administrator';
    }

    return roles.isEmpty ? 'Account' : roles.first;
  }
}

class _AccountDetail extends StatelessWidget {
  const _AccountDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
