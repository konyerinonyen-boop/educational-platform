import 'package:educational_mobile/design_system/design_system.dart';
import 'package:educational_mobile/features/auth/data/models/auth_profile.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:material_ui/material_ui.dart';

import 'dashboard_hero.dart';

typedef DashboardContext = ({int id, String label});

class RoleDashboardScreen extends StatelessWidget {
  const RoleDashboardScreen({
    required this.user,
    required this.role,
    required this.roleChoices,
    required this.contextChoices,
    required this.selectedContextId,
    required this.onRoleChanged,
    required this.onContextChanged,
    required this.onBrowseCentres,
    required this.onBrowseJobs,
    required this.onManageCentres,
    required this.onManageHiring,
    super.key,
  });

  final AuthUser user;
  final String? role;
  final List<String> roleChoices;
  final List<DashboardContext> contextChoices;
  final int? selectedContextId;
  final ValueChanged<String> onRoleChanged;
  final ValueChanged<int> onContextChanged;
  final VoidCallback onBrowseCentres;
  final VoidCallback onBrowseJobs;
  final VoidCallback onManageCentres;
  final VoidCallback onManageHiring;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String name = user.firstName.isEmpty ? user.name : user.firstName;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text('Welcome back, $name', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(_dashboardSubtitle, style: theme.textTheme.bodyMedium),
        if (roleChoices.length > 1) ...[
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            initialValue: role,
            decoration: const InputDecoration(
              labelText: 'Current experience',
              prefixIcon: Icon(Icons.switch_account_outlined),
            ),
            items: roleChoices
                .map(
                  (value) => DropdownMenuItem(
                    value: value,
                    child: Text(_roleLabel(value)),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) {
                onRoleChanged(value);
              }
            },
          ),
        ],
        if (contextChoices.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<int>(
            initialValue: selectedContextId,
            decoration: const InputDecoration(
              labelText: 'Current tutorial centre',
              prefixIcon: Icon(Icons.apartment_outlined),
            ),
            items: contextChoices
                .map(
                  (context) => DropdownMenuItem(
                    value: context.id,
                    child: Text(context.label),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value != null) {
                onContextChanged(value);
              }
            },
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        DashboardHero(
          imageAsset: _imageForRole(role),
          title: _heroTitle,
          subtitle: _heroSubtitle,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (role == 'tutorial_owner') ...[
          _ownerOverview(theme),
        ] else if (role == 'student') ...[
          _studentOverview(theme),
        ] else if (role == 'profession') ...[
          _professionOverview(theme),
        ] else if (role == 'tutorial_staff') ...[
          _staffOverview(theme),
        ] else ...[
          _unavailableOverview(theme),
        ],
      ],
    );
  }

  Widget _ownerOverview(ThemeData theme) {
    final tutorials = selectedContextId == null
        ? user.ownedTutorials
        : user.ownedTutorials
              .where((tutorial) => tutorial.id == selectedContextId)
              .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your education business', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.apartment_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Tutorial centres you own',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    '${user.ownedTutorials.length}',
                    style: theme.textTheme.titleLarge,
                  ),
                ],
              ),
              if (user.ownedTutorials.isEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Create your first centre to start building your business on AXORA.',
                  style: theme.textTheme.bodyMedium,
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.md),
                for (final tutorial in tutorials)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tutorial.name,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        AppStatusBadge(
                          label: tutorial.status,
                          tone: tutorial.status == 'active'
                              ? AppStatusTone.success
                              : AppStatusTone.neutral,
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: user.ownedTutorials.isEmpty
                    ? 'Create a tutorial centre'
                    : 'Manage tutorial centres',
                icon: Icons.manage_accounts_outlined,
                expand: true,
                onPressed: onManageCentres,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _unavailableOverview(theme),
      ],
    );
  }

  Widget _studentOverview(ThemeData theme) {
    final List<AuthTutorialMembership> memberships = user.tutorialMemberships
        .where(
          (membership) =>
              membership.role == 'student' &&
              (selectedContextId == null ||
                  membership.tutorialId == selectedContextId),
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your learning communities', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        if (memberships.isEmpty)
          AppEmptyState(
            title: 'No tutorial centres yet',
            description: 'Explore learning communities and join a centre that fits your goals.',
            icon: Icons.groups_outlined,
            action: AppButton(
              label: 'Discover tutorial centres',
              icon: Icons.search,
              onPressed: onBrowseCentres,
            ),
          )
        else
          AppCard(
            child: Column(
              children: [
                for (int index = 0; index < memberships.length; index++) ...[
                  if (index > 0) const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      child: Icon(Icons.school_outlined),
                    ),
                    title: Text(
                      memberships[index].tutorialName ?? 'Tutorial centre',
                    ),
                    subtitle: Text(_membershipStatus(memberships[index])),
                    trailing: AppStatusBadge(
                      label: _statusLabel(memberships[index].status),
                      tone: _statusTone(memberships[index].status),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Discover more centres',
                  icon: Icons.search,
                  variant: AppButtonVariant.outlined,
                  expand: true,
                  onPressed: onBrowseCentres,
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        _unavailableOverview(theme),
      ],
    );
  }

  Widget _professionOverview(ThemeData theme) {
    final List<AuthTutorialEmployment> affiliations = user.tutorialEmployments
        .where((employment) => employment.status == 'active')
        .where(
          (employment) =>
              selectedContextId == null ||
              employment.tutorialId == selectedContextId,
        )
        .toList(growable: false);
    final AuthProfile? profile = user.professionProfile;
    final String? qualification = profile?.qualifications.firstOrNull;
    final List<String> skills = profile?.skills ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Professional profile', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (profile?.headline case final headline?)
                Text(headline, style: theme.textTheme.titleMedium),
              if (profile?.primaryProfession case final occupation?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(occupation, style: theme.textTheme.bodyMedium),
              ],
              if (qualification != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(qualification, style: theme.textTheme.bodyMedium),
              ],
              if (skills.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(skills.join(' · '), style: theme.textTheme.bodyMedium),
              ],
              if (profile == null)
                Text(
                  'Complete your Profession profile to get matched with relevant vacancies.',
                  style: theme.textTheme.bodyMedium,
                ),
              if (profile != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  profile.hasCv
                      ? 'CV uploaded'
                      : 'Add a CV to apply for vacancies.',
                  style: theme.textTheme.bodySmall,
                ),
                if (profile.isJobSeeking == false)
                  const SizedBox(height: AppSpacing.xs),
                if (profile.isJobSeeking == false)
                  const Text('Job seeking is currently turned off.'),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                affiliations.isEmpty
                    ? 'You are not currently employed by a tutorial centre.'
                    : 'Current employment: ${affiliations.map((employment) => '${employment.role} at ${employment.tutorialName}').join(', ')}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              if (user.roles.contains('tutorial_owner') &&
                  user.ownedTutorials.isNotEmpty) ...[
                AppButton(
                  label: 'Manage hiring',
                  icon: Icons.work_outline,
                  variant: AppButtonVariant.outlined,
                  expand: true,
                  onPressed: onManageHiring,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppButton(
                label: 'Browse tutorial centres',
                icon: Icons.search,
                variant: AppButtonVariant.outlined,
                expand: true,
                onPressed: onBrowseCentres,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Browse job vacancies',
                icon: Icons.work_outline,
                expand: true,
                onPressed: onBrowseJobs,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _unavailableOverview(theme),
      ],
    );
  }

  Widget _staffOverview(ThemeData theme) {
    final List<AuthTutorialMembership> affiliations = user.tutorialMemberships
        .where(
          (membership) =>
              membership.role == 'tutorial_staff' &&
              (selectedContextId == null ||
                  membership.tutorialId == selectedContextId),
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your centre affiliations', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (affiliations.isEmpty)
                Text(
                  'No staff memberships are linked to this account yet.',
                  style: theme.textTheme.bodyMedium,
                )
              else
                for (final membership in affiliations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.business_outlined),
                    title: Text(membership.tutorialName ?? 'Tutorial centre'),
                    subtitle: Text(_statusLabel(membership.status)),
                  ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Centre management access is provided by your tutorial owner. AXORA does not yet expose staff permission scopes in this dashboard.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _unavailableOverview(theme),
      ],
    );
  }

  Widget _unavailableOverview(ThemeData theme) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.insights_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'More insights are on the way',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Live enrolment, class, attendance, finance and activity data are not currently available from the API. No figures are estimated or fabricated.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _heroTitle => switch (role) {
    'tutorial_owner' => 'Grow your education business',
    'profession' => 'Build your career in education',
    'tutorial_staff' => 'Support your learning community',
    'student' => 'Keep moving toward your goals',
    _ => 'One ecosystem. Endless possibilities.',
  };

  String get _heroSubtitle => switch (role) {
    'tutorial_owner' =>
      'Bring your learning community and business journey together.',
    'profession' =>
      'Find meaningful work across the tutorial-business industry.',
    'tutorial_staff' => 'Stay connected with the centres you support.',
    'student' => 'Find the right learning community for your next step.',
    _ => 'The business ecosystem for education.',
  };

  String get _dashboardSubtitle => switch (role) {
    'tutorial_owner' => 'A clearer view of your education business.',
    'profession' => 'Your professional profile, opportunities and employment.',
    'tutorial_staff' => 'Your work with tutorial centres.',
    'student' => 'Your learning journey starts here.',
    _ => 'Your AXORA account overview.',
  };

  static String _imageForRole(String? role) => switch (role) {
    'tutorial_owner' => 'assets/images/dashboard/tutorial-owner.webp',
    'profession' => 'assets/images/dashboard/teacher-classroom.webp',
    'tutorial_staff' => 'assets/images/dashboard/tutorial-staff.webp',
    'student' => 'assets/images/dashboard/student-learning.webp',
    _ => 'assets/images/dashboard/exam-preparation.webp',
  };

  static String _roleLabel(String role) => role
      .split('_')
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  static String _membershipStatus(AuthTutorialMembership membership) {
    return membership.status == 'pending'
        ? 'Your request is waiting for centre approval.'
        : 'Membership · ${_statusLabel(membership.status)}';
  }

  static String _statusLabel(String status) {
    if (status.isEmpty) {
      return 'Unknown';
    }

    return '${status[0].toUpperCase()}${status.substring(1)}';
  }

  static AppStatusTone _statusTone(String status) => switch (status) {
    'active' => AppStatusTone.success,
    'pending' => AppStatusTone.warning,
    'rejected' => AppStatusTone.error,
    _ => AppStatusTone.neutral,
  };
}
