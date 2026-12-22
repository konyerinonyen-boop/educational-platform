import 'package:educational_mobile/design_system/design_system.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/auth_user.dart';
import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/google_identity_button.dart';
import '../../../tutorial_centres/presentation/screens/tutorial_centres_screen.dart'
    hide TutorialOwnerCentresScreen;
import '../../../tutorial_centres/presentation/screens/tutorial_owner_centres_screen.dart';
import '../../../recruitment/state/recruitment_controller.dart';
import '../../../recruitment/state/recruitment_scope.dart';

class AuthenticatedAccountScreen extends StatelessWidget {
  const AuthenticatedAccountScreen({required this.user, super.key});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);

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
              'Manage your profile, linked accounts and tutorial-centre memberships.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tutorial centres', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Discover learning communities and manage your memberships.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Browse tutorial centres',
                    icon: Icons.search,
                    variant: AppButtonVariant.outlined,
                    expand: true,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TutorialCentresScreen(),
                      ),
                    ),
                  ),
                  if (user.roles.contains('tutorial_owner')) ...[
                    const SizedBox(height: AppSpacing.sm),
                    AppButton(
                      label: 'Manage your centres',
                      icon: Icons.manage_accounts_outlined,
                      expand: true,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TutorialOwnerCentresScreen(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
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
                  _AccountDetail(
                    label: 'Capabilities',
                    value: user.roles.isEmpty
                        ? 'None assigned'
                        : user.roles.map(_roleLabel).join(' · '),
                  ),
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
                  if (!user.isActive) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppStatusBadge(
                      label: 'Account ${user.status}',
                      tone: AppStatusTone.warning,
                      icon: Icons.warning_amber_outlined,
                    ),
                  ],
                ],
              ),
            ),
            if (user.professionProfile != null ||
                user.roles.contains('profession')) ...[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Professional profile',
                      style: theme.textTheme.titleLarge,
                    ),
                    if (user.professionProfile?.headline case final value?)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(value, style: theme.textTheme.bodyMedium),
                      ),
                    if (user.professionProfile?.skills.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          user.professionProfile!.skills.join(' · '),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      user.professionProfile?.hasCv == true
                          ? 'A CV is attached to your professional profile.'
                          : 'Attach a PDF, DOC or DOCX CV (maximum 5 MB).',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        OutlinedButton.icon(
                          onPressed: state.isLoading
                              ? null
                              : () => _pickAndUploadCv(context, auth),
                          icon: const Icon(Icons.upload_file_outlined),
                          label: const Text('Upload CV'),
                        ),
                        if (user.professionProfile?.hasCv == true)
                          OutlinedButton.icon(
                            onPressed: () => _downloadMyCv(context),
                            icon: const Icon(Icons.download_outlined),
                            label: const Text('Download CV'),
                          ),
                      ],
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
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Linked accounts', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    user.linkedProviders.contains('google')
                        ? 'Google is linked to this account.'
                        : 'Link Google to sign in with it next time.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (!user.linkedProviders.contains('google')) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Link Google account',
                      variant: AppButtonVariant.outlined,
                      expand: true,
                      onPressed: state.isLoading
                          ? null
                          : () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              builder: (BuildContext sheetContext) => Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Link a Google account',
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    GoogleIdentityButton(
                                      label: 'Continue with Google',
                                      onIdToken: (String idToken) async {
                                        final bool linked = await auth
                                            .linkGoogleAccount(idToken);
                                        if (linked && sheetContext.mounted) {
                                          Navigator.of(sheetContext).pop();
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
            if (user.ownedTutorials.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tutorials you own',
                      style: theme.textTheme.titleLarge,
                    ),
                    for (final tutorial in user.ownedTutorials) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AccountDetail(
                        label: tutorial.name,
                        value: tutorial.status,
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (user.tutorialMemberships.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tutorial memberships',
                      style: theme.textTheme.titleLarge,
                    ),
                    for (final membership in user.tutorialMemberships) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AccountDetail(
                        label: membership.tutorialName ?? 'Tutorial',
                        value:
                            '${_roleLabel(membership.role)} · ${membership.status}',
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndUploadCv(
    BuildContext context,
    AuthController auth,
  ) async {
    final RecruitmentController? recruitment = RecruitmentScope.maybeOf(
      context,
    );
    if (recruitment == null) {
      auth.showError('CV services are currently unavailable.');
      return;
    }
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'doc', 'docx'],
    );
    if (file == null) {
      return;
    }
    final int? size = await file.length();
    if (size == null || size > 5 * 1024 * 1024) {
      auth.showError('Choose a CV file no larger than 5 MB.');
      return;
    }
    final bool uploaded = await recruitment.uploadProfessionCv(
      file.name,
      await file.readAsBytes(),
    );
    if (uploaded) {
      await auth.refreshUser();
      auth.showNotice('Your CV has been uploaded.');
    } else if (recruitment.state.errorMessage case final message?) {
      auth.showError(message);
    }
  }

  Future<void> _downloadMyCv(BuildContext context) async {
    final RecruitmentController? recruitment = RecruitmentScope.maybeOf(
      context,
    );
    if (recruitment == null) {
      AuthScope.of(context).showError('CV services are currently unavailable.');
      return;
    }
    final file = await recruitment.downloadProfessionCv();
    if (file == null || !context.mounted) {
      final String? message = recruitment.state.errorMessage;
      if (context.mounted && message != null) {
        AuthScope.of(context).showError(message);
      }
      return;
    }
    try {
      await FilePicker.saveFile(
        fileName: file.fileName,
        bytes: file.bytes,
        mimeType: file.mimeType,
      );
    } on Object {
      if (context.mounted) {
        AuthScope.of(context)
            .showError('The CV could not be saved to this device.');
      }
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
