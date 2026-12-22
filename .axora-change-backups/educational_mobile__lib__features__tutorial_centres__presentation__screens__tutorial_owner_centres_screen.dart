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
      appBar: AppBar(title: const Text('Your tutorial centres')),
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
              description: 'Create a tutorial centre to begin managing your learning community.',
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
                  final OwnedTutorial tutorial = user.ownedTutorials[index];
                  return AppCard(
                    child: ListTile(
                      title: Text(tutorial.name),
                      subtitle: AppStatusBadge(
                        label: tutorial.status,
                        tone: tutorial.status == 'active'
                            ? AppStatusTone.success
                            : AppStatusTone.neutral,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TutorialCentreDetailsScreen(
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

  Future<void> _createCentre(BuildContext context) async {
    final TutorialCentre? created = await Navigator.of(context)
        .push<TutorialCentre>(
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
