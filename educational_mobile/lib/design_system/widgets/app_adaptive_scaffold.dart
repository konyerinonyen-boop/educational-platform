import 'package:material_ui/material_ui.dart';

import '../tokens/app_breakpoints.dart';

class AppAdaptiveScaffold extends StatelessWidget {
  const AppAdaptiveScaffold({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    super.key,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isCompact = AppBreakpoints.isCompact(constraints.maxWidth);
        final bool isExpanded = AppBreakpoints.isExpanded(constraints.maxWidth);

        return Scaffold(
          appBar: appBar,
          body: isCompact
              ? body
              : Row(
                  children: [
                    NavigationRail(
                      selectedIndex: selectedIndex,
                      onDestinationSelected: onDestinationSelected,
                      extended: isExpanded,
                      labelType: isExpanded
                          ? null
                          : NavigationRailLabelType.all,
                      destinations: destinations
                          .map(
                            (destination) => NavigationRailDestination(
                              icon: destination.icon,
                              selectedIcon:
                                  destination.selectedIcon ?? destination.icon,
                              label: Text(destination.label),
                              disabled: !destination.enabled,
                            ),
                          )
                          .toList(),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                ),
          bottomNavigationBar: isCompact
              ? NavigationBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  destinations: destinations,
                )
              : null,
          floatingActionButton: floatingActionButton,
        );
      },
    );
  }
}
