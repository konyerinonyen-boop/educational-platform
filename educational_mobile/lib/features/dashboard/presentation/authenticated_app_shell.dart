import 'package:educational_mobile/design_system/design_system.dart';
import 'package:educational_mobile/features/auth/data/models/auth_user.dart';
import 'package:educational_mobile/features/auth/presentation/screens/authenticated_account_screen.dart';
import 'package:educational_mobile/features/auth/state/auth_scope.dart';
import 'package:educational_mobile/features/tutorial_centres/presentation/screens/tutorial_centres_screen.dart'
    hide TutorialOwnerCentresScreen;
import 'package:educational_mobile/features/tutorial_centres/presentation/screens/tutorial_owner_centres_screen.dart';
import 'package:educational_mobile/features/recruitment/presentation/screens/profession_jobs_screen.dart';
import 'package:educational_mobile/features/recruitment/presentation/screens/tutorial_hiring_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'role_dashboard_screen.dart';

class AuthenticatedAppShell extends StatefulWidget {
  const AuthenticatedAppShell({required this.user, super.key});

  final AuthUser user;

  @override
  State<AuthenticatedAppShell> createState() => _AuthenticatedAppShellState();
}

class _AuthenticatedAppShellState extends State<AuthenticatedAppShell> {
  static const List<String> _supportedRoles = [
    'tutorial_owner',
    'student',
    'profession',
    'tutorial_staff',
  ];

  String? _selectedRole;
  int? _selectedContextId;
  int _selectedDestination = 0;

  List<String> get _availableRoles =>
      _supportedRoles.where(widget.user.roles.contains).toList(growable: false);

  bool get _hasOwnerAccess => widget.user.roles.contains('tutorial_owner');

  @override
  void initState() {
    super.initState();
    _selectedRole = _initialRole;
    _selectedContextId = _firstContextFor(_selectedRole);
  }

  @override
  void didUpdateWidget(covariant AuthenticatedAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id ||
        !_sameRoles(oldWidget.user.roles, widget.user.roles) ||
        !_availableRoles.contains(_selectedRole)) {
      _selectedRole = _initialRole;
      _selectedContextId = _firstContextFor(_selectedRole);
      _selectedDestination = 0;
    }
  }

  bool _sameRoles(List<String> first, List<String> second) {
    return first.length == second.length && first.toSet().containsAll(second);
  }

  String? get _initialRole {
    for (final String role in _supportedRoles) {
      if (widget.user.roles.contains(role)) {
        return role;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AuthUser user = widget.user;
    final List<NavigationDestination> destinations = [
      const NavigationDestination(
        icon: Icon(Icons.space_dashboard_outlined),
        selectedIcon: Icon(Icons.space_dashboard),
        label: 'Overview',
      ),
      const NavigationDestination(icon: Icon(Icons.search), label: 'Discover'),
      if (_hasOwnerAccess)
        const NavigationDestination(
          icon: Icon(Icons.apartment_outlined),
          selectedIcon: Icon(Icons.apartment),
          label: 'My centres',
        ),
      if (_hasOwnerAccess)
        const NavigationDestination(
          icon: Icon(Icons.work_outline),
          selectedIcon: Icon(Icons.work),
          label: 'Hiring',
        ),
      if (widget.user.roles.contains('profession'))
        const NavigationDestination(
          icon: Icon(Icons.work_history_outlined),
          selectedIcon: Icon(Icons.work_history),
          label: 'Career opportunities',
        ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Account',
      ),
    ];
    final int accountIndex = destinations.length - 1;
    final bool isOverview = _selectedDestination == 0;
    final auth = AuthScope.of(context);

    return AppAdaptiveScaffold(
      destinations: destinations,
      selectedIndex: _selectedDestination,
      onDestinationSelected: (index) {
        setState(() => _selectedDestination = index);
      },
      appBar: isOverview
          ? AppBar(
              title: const Text('AXORA'),
              actions: [
                IconButton(
                  tooltip: 'Your account',
                  onPressed: () =>
                      setState(() => _selectedDestination = accountIndex),
                  icon: const Icon(Icons.person_outline),
                ),
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: auth.state.isLoading ? null : auth.logout,
                  icon: const Icon(Icons.logout),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
            )
          : null,
      body: _pageForDestination(user, destinations),
    );
  }

  Widget _pageForDestination(
    AuthUser user,
    List<NavigationDestination> destinations,
  ) {
    if (_selectedDestination == 0) {
      return RoleDashboardScreen(
        user: user,
        role: _selectedRole,
        roleChoices: _availableRoles,
        contextChoices: _contextsForRole(_selectedRole),
        selectedContextId: _currentContextId,
        onRoleChanged: (role) {
          setState(() {
            _selectedRole = role;
            _selectedContextId = _firstContextFor(role);
          });
        },
        onContextChanged: (id) => setState(() => _selectedContextId = id),
        onBrowseCentres: () => _selectDestination(1),
        onBrowseJobs: () {
          final int jobsIndex = destinations.indexWhere(
            (destination) => destination.label == 'Career opportunities',
          );
          if (jobsIndex >= 0) {
            _selectDestination(jobsIndex);
          }
        },
        onManageCentres: () {
          final int ownerIndex = destinations.indexWhere(
            (destination) => destination.label == 'My centres',
          );
          if (ownerIndex >= 0) {
            _selectDestination(ownerIndex);
          }
        },
        onManageHiring: () {
          final int hiringIndex = destinations.indexWhere(
            (destination) => destination.label == 'Hiring',
          );
          if (hiringIndex >= 0) {
            _selectDestination(hiringIndex);
          }
        },
      );
    }

    final String selectedLabel = destinations[_selectedDestination].label;
    return switch (selectedLabel) {
      'Discover' => const TutorialCentresScreen(),
      'My centres' => const TutorialOwnerCentresScreen(),
      'Hiring' => const TutorialHiringScreen(),
      'Career opportunities' => const ProfessionJobsScreen(),
      'Account' => AuthenticatedAccountScreen(user: user),
      _ => const SizedBox.shrink(),
    };
  }

  void _selectDestination(int index) {
    setState(() => _selectedDestination = index);
  }

  List<DashboardContext> _contextsForRole(String? role) {
    if (role == 'tutorial_owner') {
      return widget.user.ownedTutorials
          .map((tutorial) => (id: tutorial.id, label: tutorial.name))
          .toList(growable: false);
    }

    if (role == 'profession') {
      return widget.user.tutorialEmployments
          .where((employment) => employment.status == 'active')
          .map(
            (employment) =>
                (id: employment.tutorialId, label: employment.tutorialName),
          )
          .toList(growable: false);
    }

    return widget.user.tutorialMemberships
        .where((membership) => membership.role == role)
        .map(
          (membership) => (
            id: membership.tutorialId,
            label: membership.tutorialName ?? 'Tutorial centre',
          ),
        )
        .toList(growable: false);
  }

  int? _firstContextFor(String? role) {
    final List<DashboardContext> contexts = _contextsForRole(role);
    return contexts.isEmpty ? null : contexts.first.id;
  }

  int? get _currentContextId {
    final List<DashboardContext> contexts = _contextsForRole(_selectedRole);
    if (contexts.any((context) => context.id == _selectedContextId)) {
      return _selectedContextId;
    }

    return contexts.isEmpty ? null : contexts.first.id;
  }
}
