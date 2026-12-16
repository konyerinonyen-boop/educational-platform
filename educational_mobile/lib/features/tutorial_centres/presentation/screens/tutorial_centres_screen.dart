import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/data/models/auth_user.dart';
import '../../../auth/state/auth_scope.dart';
import '../../../dashboard/presentation/dashboard_hero.dart';
import '../../data/models/tutorial_centre.dart';
import '../../state/tutorial_centre_controller.dart';
import '../../state/tutorial_centre_scope.dart';
import 'tutorial_centre_details_screen.dart';
import 'tutorial_owner_centres_screen.dart';

class TutorialCentresScreen extends StatefulWidget {
  const TutorialCentresScreen({super.key});

  @override
  State<TutorialCentresScreen> createState() => _TutorialCentresScreenState();
}

class _TutorialCentresScreenState extends State<TutorialCentresScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _policyFilter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        TutorialCentreScope.of(context).loadCentres();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TutorialCentreController controller = TutorialCentreScope.of(context);
    final AuthUser? user = AuthScope.of(context).state.user;
    final bool isOwner = user?.roles.contains('tutorial_owner') ?? false;
    final TutorialCentreController stateListener = controller;

    return AnimatedBuilder(
      animation: stateListener,
      builder: (BuildContext context, Widget? child) {
        final state = controller.state;
        final List<TutorialCentre> centres = state.centres
            .where((centre) {
              final bool matchesQuery =
                  _search.isEmpty ||
                  centre.name.toLowerCase().contains(_search.toLowerCase()) ||
                  (centre.address?.toLowerCase().contains(
                        _search.toLowerCase(),
                      ) ??
                      false);
              final bool matchesPolicy =
                  _policyFilter == 'all' ||
                  centre.joiningPolicy == _policyFilter;
              return matchesQuery && matchesPolicy;
            })
            .toList(growable: false);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Tutorial centres'),
            actions: [
              if (isOwner)
                IconButton(
                  tooltip: 'Manage your centres',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TutorialOwnerCentresScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.manage_accounts_outlined),
                ),
              IconButton(
                tooltip: 'Refresh centres',
                onPressed: state.isLoadingCentres
                    ? null
                    : controller.refreshCentres,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: AppResponsiveContent(
            maxWidth: 920,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    children: [
                      const DashboardHero(
                        imageAsset:
                            'assets/images/dashboard/tutorial-discovery.webp',
                        title: 'Find your learning community',
                        subtitle: 'Explore tutorial centres and choose the joining option that works for you.',
                        height: 180,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _search = value),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          labelText: 'Search loaded centres',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<String>(
                        initialValue: _policyFilter,
                        decoration: const InputDecoration(
                          labelText: 'Joining policy',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('All policies'),
                          ),
                          DropdownMenuItem(
                            value: 'approval',
                            child: Text('Owner approval'),
                          ),
                          DropdownMenuItem(
                            value: 'automatic',
                            child: Text('Automatic admission'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _policyFilter = value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (state.errorMessage != null && state.centres.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: _ErrorNotice(message: state.errorMessage!),
                  ),
                Expanded(
                  child: state.isLoadingCentres && state.centres.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : state.centres.isEmpty && state.errorMessage != null
                      ? AppErrorState(
                          title: 'Centres could not be loaded',
                          description: state.errorMessage!,
                          onRetry: controller.refreshCentres,
                        )
                      : centres.isEmpty
                      ? AppEmptyState(
                          title: state.centres.isEmpty
                              ? 'No tutorial centres yet'
                              : 'No matching centres',
                          description: state.centres.isEmpty
                              ? 'Try again later to discover active learning centres.'
                              : 'Adjust your search or joining-policy filter.',
                          icon: Icons.school_outlined,
                        )
                      : RefreshIndicator(
                          onRefresh: controller.refreshCentres,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount:
                                centres.length + (state.hasMoreCentres ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (context, index) {
                              if (index == centres.length) {
                                return Center(
                                  child: AppButton(
                                    label: state.isLoadingCentres
                                        ? 'Loading'
                                        : 'Load more centres',
                                    variant: AppButtonVariant.outlined,
                                    isLoading: state.isLoadingCentres,
                                    onPressed: state.isLoadingCentres
                                        ? null
                                        : () => controller.loadCentres(
                                            loadMore: true,
                                          ),
                                  ),
                                );
                              }

                              final TutorialCentre centre = centres[index];
                              return _CentreCard(
                                centre: centre,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => TutorialCentreDetailsScreen(
                                      tutorialId: centre.id,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CentreCard extends StatelessWidget {
  const _CentreCard({required this.centre, required this.onTap});

  final TutorialCentre centre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppCard(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      centre.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              if (centre.description?.isNotEmpty ?? false) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  centre.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  AppStatusBadge(
                    label: centre.requiresApproval
                        ? 'Approval required'
                        : 'Automatic admission',
                    tone: centre.requiresApproval
                        ? AppStatusTone.warning
                        : AppStatusTone.success,
                    icon: centre.requiresApproval
                        ? Icons.hourglass_bottom
                        : Icons.bolt,
                  ),
                  if (centre.membersCount != null)
                    Chip(
                      avatar: const Icon(Icons.groups_outlined, size: 18),
                      label: Text('${centre.membersCount} members'),
                    ),
                ],
              ),
              if (centre.owner != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Managed by ${centre.owner!.name}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              Icon(
                Icons.error_outline,
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
  }
}
