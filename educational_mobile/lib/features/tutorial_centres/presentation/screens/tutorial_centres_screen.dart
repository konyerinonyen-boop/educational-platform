import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/data/models/auth_user.dart';
import '../../../auth/state/auth_scope.dart';
import '../../../auth/state/auth_state.dart';
import '../../data/models/tutorial_centre.dart';
import '../../state/tutorial_centre_scope.dart';
import 'tutorial_centre_details_screen.dart';
import 'tutorial_centre_form_screen.dart';

class TutorialOwnerCentresScreen extends StatelessWidget {
  const TutorialOwnerCentresScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthUser? user = AuthScope.of(context).state.user;

    if (user == null || !user.roles.contains('tutorial_owner')) {
      return const Scaffold(
        body: AppErrorState(
          title: 'Owner access required',
          description: 'Only tutorial owners can manage centres.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your tutorial centres'),
      ),
      floatingActionButton: TutorialCentreScope.maybeOf(context) == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _createCentre(context),
              icon: const Icon(Icons.add),
              label: const Text('Create centre'),
            ),
      body: user.ownedTutorials.isEmpty
          ? AppEmptyState(
              title: 'No centres yet',
              description:
                  'Create a tutorial centre to begin managing your learning community.',
              icon: Icons.school_outlined,
              action: TutorialCentreScope.maybeOf(context) == null
                  ? null
                  : AppButton(
                      label: 'Create a centre',
                      icon: Icons.add,
                      onPressed: () => _createCentre(context),
                    ),
            )
          : AppResponsiveContent(
              maxWidth: 900,
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: user.ownedTutorials.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final OwnedTutorial tutorial =
                      user.ownedTutorials[index];

                  return AppCard(
                    child: ListTile(
                      title: Text(tutorial.name),
                      subtitle: AppStatusBadge(
                        label: tutorial.status,
                        tone: tutorial.status == 'active'
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<String>(
                            tooltip: 'Centre actions',
                            onSelected: (value) {
                              if (value == 'delete') {
                                _deleteCentre(
                                  context,
                                  tutorial.id,
                                  tutorial.name,
                                );
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem<String>(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                    const SizedBox(
                                      width: AppSpacing.sm,
                                    ),
                                    const Text('Delete centre'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              TutorialCentreDetailsScreen(
                            tutorialId: tutorial.id,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Future<void> _deleteCentre(
    BuildContext context,
    int tutorialId,
    String tutorialName,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete tutorial centre?'),
            content: Text(
              '$tutorialName will be removed from your active centres. '
              'Existing memberships, subscriptions, payments and employment '
              'records will be retained. A parent centre with branches cannot '
              'be deleted until those branches are moved or removed.',
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      Theme.of(dialogContext).colorScheme.error,
                ),
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: const Text('Delete centre'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed || !context.mounted) {
      return;
    }

    final controller = TutorialCentreScope.maybeOf(context);

    if (controller == null) {
      AuthScope.of(context).showNotice(
        'Tutorial centre management is unavailable.',
        type: AuthNoticeType.warning,
      );
      return;
    }

    final bool deleted =
        await controller.deleteCentre(tutorialId);

    if (!context.mounted) {
      return;
    }

    if (deleted) {
      AuthScope.of(context).showNotice(
        '$tutorialName was deleted. Historical records were retained.',
        type: AuthNoticeType.success,
      );
    } else {
      final String? message = controller.state.errorMessage;

      AuthScope.of(context).showNotice(
        message ?? 'The tutorial centre could not be deleted.',
        type: AuthNoticeType.warning,
      );
    }
  }

  Future<void> _createCentre(BuildContext context) async {
    final TutorialCentre? created =
        await Navigator.of(context).push<TutorialCentre>(
      MaterialPageRoute<TutorialCentre>(
        builder: (_) => const TutorialCentreFormScreen(),
      ),
    );

    if (created != null && context.mounted) {
      AuthScope.of(context).showNotice(
        '${created.name} was created.',
        type: AuthNoticeType.success,
      );
    }
  }
}
