import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/data/models/auth_user.dart';
import '../../../auth/state/auth_scope.dart';
import '../../../auth/state/auth_state.dart';
import '../../data/models/tutorial_centre.dart';
import '../../data/models/tutorial_membership.dart';
import '../../state/tutorial_centre_controller.dart';
import '../../state/tutorial_centre_scope.dart';
import 'tutorial_centre_form_screen.dart';

class TutorialCentreDetailsScreen extends StatefulWidget {
  const TutorialCentreDetailsScreen({required this.tutorialId, super.key});

  final int tutorialId;

  @override
  State<TutorialCentreDetailsScreen> createState() =>
      _TutorialCentreDetailsScreenState();
}

class _TutorialCentreDetailsScreenState
    extends State<TutorialCentreDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final TutorialCentreController controller = TutorialCentreScope.of(
          context,
        );
        controller.loadDetails(widget.tutorialId);
        if (_isOwner(AuthScope.of(context).state.user, widget.tutorialId)) {
          controller.loadMemberships(widget.tutorialId);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final TutorialCentreController controller = TutorialCentreScope.of(context);
    final AuthUser? user = AuthScope.of(context).state.user;

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final state = controller.state;
        final TutorialCentre? centre = state.detail;
        final bool isOwner = _isOwner(user, widget.tutorialId);
        final AuthTutorialMembership? membership = _membershipFor(
          user,
          widget.tutorialId,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(centre?.name ?? 'Tutorial centre'),
            actions: [
              if (isOwner && centre != null)
                IconButton(
                  tooltip: 'Edit centre details',
                  onPressed: state.isSubmitting
                      ? null
                      : () async {
                          final TutorialCentre? updated =
                              await Navigator.of(context).push<TutorialCentre>(
                                MaterialPageRoute<TutorialCentre>(
                                  builder: (_) =>
                                      TutorialCentreFormScreen(centre: centre),
                                ),
                              );
                          if (updated != null && mounted) {
                            await controller.loadDetails(widget.tutorialId);
                          }
                        },
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          body: state.isLoadingDetails && centre == null
              ? const Center(child: CircularProgressIndicator())
              : centre == null
              ? AppErrorState(
                  title: 'Centre details unavailable',
                  description:
                      state.errorMessage ??
                      'We could not load this tutorial centre.',
                  onRetry: () => controller.loadDetails(widget.tutorialId),
                )
              : AppResponsiveContent(
                  maxWidth: 880,
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      if (state.errorMessage != null)
                        _InlineError(message: state.errorMessage!),
                      AppCard(
                        showShadow: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              centre.name,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            if (centre.description?.isNotEmpty ?? false) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                centre.description!,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            AppStatusBadge(
                              label: centre.requiresApproval
                                  ? 'Owner approval required'
                                  : 'Automatic admission',
                              tone: centre.requiresApproval
                                  ? AppStatusTone.warning
                                  : AppStatusTone.success,
                              icon: centre.requiresApproval
                                  ? Icons.hourglass_bottom
                                  : Icons.bolt,
                            ),
                            if (centre.owner != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              _CentreFact(
                                icon: Icons.person_outline,
                                text: 'Owner: ${centre.owner!.name}',
                              ),
                            ],
                            if (centre.membersCount != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _CentreFact(
                                icon: Icons.groups_outlined,
                                text: '${centre.membersCount} active members',
                              ),
                            ],
                            if (centre.address?.isNotEmpty ?? false) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _CentreFact(
                                icon: Icons.location_on_outlined,
                                text: centre.address!,
                              ),
                            ],
                            if (centre.contactEmail?.isNotEmpty ?? false) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _CentreFact(
                                icon: Icons.email_outlined,
                                text: centre.contactEmail!,
                              ),
                            ],
                            if (centre.contactPhone?.isNotEmpty ?? false) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _CentreFact(
                                icon: Icons.phone_outlined,
                                text: centre.contactPhone!,
                              ),
                            ],
                            if (membership != null) ...[
                              const SizedBox(height: AppSpacing.lg),
                              _MembershipStatus(membership: membership),
                            ],
                            if ((user?.roles.contains('student') ?? false) &&
                                membership?.status != 'active' &&
                                membership?.status != 'pending') ...[
                              const SizedBox(height: AppSpacing.lg),
                              AppButton(
                                label: centre.requiresApproval
                                    ? 'Request to join'
                                    : 'Join this centre',
                                icon: Icons.school_outlined,
                                isLoading: state.isSubmitting,
                                expand: true,
                                onPressed: state.isSubmitting
                                    ? null
                                    : () async {
                                        final TutorialMembership? result =
                                            await controller.joinCentre(
                                              centre.id,
                                            );
                                        if (!context.mounted ||
                                            result == null) {
                                          return;
                                        }
                                        AuthScope.of(context).showNotice(
                                          result.status == 'active'
                                              ? 'You have joined ${centre.name}.'
                                              : 'Your request to join ${centre.name} is awaiting owner approval.',
                                          type: result.status == 'active'
                                              ? AuthNoticeType.success
                                              : AuthNoticeType.information,
                                        );
                                      },
                              ),
                            ],
                            if (user?.roles.contains('student') != true &&
                                !isOwner)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.md,
                                ),
                                child: Text(
                                  'Student accounts can request membership in a tutorial centre.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (isOwner) ...[
                        const SizedBox(height: AppSpacing.lg),
                        _MembershipManagement(
                          controller: controller,
                          tutorialId: centre.id,
                        ),
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }

  static bool _isOwner(AuthUser? user, int tutorialId) {
    return user != null &&
        user.roles.contains('tutorial_owner') &&
        user.ownedTutorials.any(
          (OwnedTutorial tutorial) => tutorial.id == tutorialId,
        );
  }

  static AuthTutorialMembership? _membershipFor(
    AuthUser? user,
    int tutorialId,
  ) {
    if (user == null) {
      return null;
    }

    for (final AuthTutorialMembership membership in user.tutorialMemberships) {
      if (membership.tutorialId == tutorialId) {
        return membership;
      }
    }

    return null;
  }
}

class _MembershipStatus extends StatelessWidget {
  const _MembershipStatus({required this.membership});

  final AuthTutorialMembership membership;

  @override
  Widget build(BuildContext context) {
    final (
      String label,
      AppStatusTone tone,
      IconData icon,
    ) = switch (membership.status) {
      'active' => ('Active membership', AppStatusTone.success, Icons.verified),
      'pending' => (
        'Request pending approval',
        AppStatusTone.warning,
        Icons.hourglass_bottom,
      ),
      'rejected' => (
        'Previous request was rejected',
        AppStatusTone.error,
        Icons.cancel_outlined,
      ),
      _ => (
        'Membership: ${membership.status}',
        AppStatusTone.neutral,
        Icons.info_outline,
      ),
    };

    return AppStatusBadge(label: label, tone: tone, icon: icon);
  }
}

class _MembershipManagement extends StatelessWidget {
  const _MembershipManagement({
    required this.controller,
    required this.tutorialId,
  });

  final TutorialCentreController controller;
  final int tutorialId;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final List<TutorialMembership> pending = state.memberships
        .where(
          (TutorialMembership membership) =>
              membership.role == 'student' && membership.status == 'pending',
        )
        .toList(growable: false);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Membership requests',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Review students waiting to join your centre.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.isLoadingMemberships && state.memberships.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (pending.isEmpty)
            const AppEmptyState(
              title: 'No pending requests',
              description: 'New student requests will appear here.',
              icon: Icons.inbox_outlined,
            )
          else
            for (final TutorialMembership membership in pending)
              _PendingMembershipTile(
                membership: membership,
                isSubmitting: state.isSubmitting,
                onApprove: () => _review(context, membership, 'active'),
                onReject: () => _confirmReject(context, membership),
              ),
          if (state.errorMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _InlineError(message: state.errorMessage!),
          ],
          if (state.hasMoreMemberships) ...[
            const SizedBox(height: AppSpacing.md),
            Center(
              child: AppButton(
                label: 'Load more memberships',
                variant: AppButtonVariant.outlined,
                isLoading: state.isLoadingMemberships,
                onPressed: state.isLoadingMemberships
                    ? null
                    : () => controller.loadMemberships(
                        tutorialId,
                        loadMore: true,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmReject(
    BuildContext context,
    TutorialMembership membership,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject membership request?'),
        content: Text(
          'Reject ${membership.userName ?? 'this student'}’s request to join? '
          'They may submit a new request later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reject request'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await _review(context, membership, 'rejected');
    }
  }

  Future<void> _review(
    BuildContext context,
    TutorialMembership membership,
    String status,
  ) async {
    final TutorialMembership? result = await controller.reviewMembership(
      tutorialId: tutorialId,
      membershipId: membership.id,
      status: status,
    );
    if (result != null && context.mounted) {
      AuthScope.of(context).showNotice(
        status == 'active'
            ? '${membership.userName ?? 'Student'} was approved.'
            : 'Membership request rejected.',
        type: status == 'active'
            ? AuthNoticeType.success
            : AuthNoticeType.information,
      );
    }
  }
}

class _PendingMembershipTile extends StatelessWidget {
  const _PendingMembershipTile({
    required this.membership,
    required this.isSubmitting,
    required this.onApprove,
    required this.onReject,
  });

  final TutorialMembership membership;
  final bool isSubmitting;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
      title: Text(membership.userName ?? 'Student'),
      subtitle: Text(
        [
          membership.email,
          membership.phone,
        ].whereType<String>().where((value) => value.isNotEmpty).join(' · '),
      ),
      trailing: Wrap(
        spacing: AppSpacing.xs,
        children: [
          IconButton(
            tooltip: 'Approve request',
            onPressed: isSubmitting ? null : onApprove,
            icon: const Icon(Icons.check_circle_outline),
            color: Theme.of(context).colorScheme.primary,
          ),
          IconButton(
            tooltip: 'Reject request',
            onPressed: isSubmitting ? null : onReject,
            icon: const Icon(Icons.cancel_outlined),
            color: Theme.of(context).colorScheme.error,
          ),
        ],
      ),
    );
  }
}

class _CentreFact extends StatelessWidget {
  const _CentreFact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text)),
      ],
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}
