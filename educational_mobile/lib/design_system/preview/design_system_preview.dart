import 'package:material_ui/material_ui.dart';

import '../tokens/app_breakpoints.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import '../widgets/app_adaptive_scaffold.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_overlay.dart';
import '../widgets/app_responsive_content.dart';
import '../widgets/app_state_views.dart';
import '../widgets/app_status_badge.dart';
import '../widgets/app_text_field.dart';

class DesignSystemPreview extends StatefulWidget {
  const DesignSystemPreview({
    required this.isDarkMode,
    required this.onToggleTheme,
    super.key,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  State<DesignSystemPreview> createState() => _DesignSystemPreviewState();
}

class _DesignSystemPreviewState extends State<DesignSystemPreview> {
  int _selectedIndex = 0;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  static const List<NavigationDestination> _destinations = [
    NavigationDestination(
      icon: Icon(Icons.space_dashboard_outlined),
      selectedIcon: Icon(Icons.space_dashboard),
      label: 'Overview',
    ),
    NavigationDestination(
      icon: Icon(Icons.widgets_outlined),
      selectedIcon: Icon(Icons.widgets),
      label: 'Components',
    ),
    NavigationDestination(
      icon: Icon(Icons.sync_alt_outlined),
      selectedIcon: Icon(Icons.sync_alt),
      label: 'States',
    ),
  ];

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppAdaptiveScaffold(
      destinations: _destinations,
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: const Icon(
                Icons.auto_stories_rounded,
                size: 19,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('EduPlatform', style: theme.textTheme.titleLarge),
          ],
        ),
        actions: [
          IconButton(
            tooltip: widget.isDarkMode ? 'Use light theme' : 'Use dark theme',
            onPressed: widget.onToggleTheme,
            icon: Icon(
              widget.isDarkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: AppResponsiveContent(
        maxWidth: AppBreakpoints.expanded,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          children: [
            switch (_selectedIndex) {
              0 => _buildOverview(context),
              1 => _buildComponents(context),
              _ => _buildStates(context),
            },
            const SizedBox(height: AppSpacing.xxl),
            Text(
              'Shared design foundations · Android and Web',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverview(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppStatusBadge(
          label: 'DESIGN SYSTEM',
          tone: AppStatusTone.info,
          icon: Icons.check_circle_outline,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('A consistent foundation', style: theme.textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(
            'Reusable visual tokens and accessible components for every learning experience, from compact phones to full desktop browsers.',
            style: theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _sectionTitle(context, 'Brand palette', 'Blue-led, calm and focused'),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final int count = constraints.maxWidth < AppBreakpoints.compact
                ? 2
                : constraints.maxWidth < AppBreakpoints.medium
                ? 3
                : 4;

            return GridView.count(
              crossAxisCount: count,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              childAspectRatio: 1.65,
              children: const [
                _ColorSwatch(label: 'Primary', color: AppColors.primary),
                _ColorSwatch(label: 'Deep navy', color: AppColors.primaryDark),
                _ColorSwatch(label: 'Light blue', color: AppColors.lightBlue),
                _ColorSwatch(label: 'Canvas', color: AppColors.background),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xl),
        _sectionTitle(context, 'Typography', 'Manrope · Inter for dense data'),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Clear ideas. Confident learning.',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Body text is tuned for comfortable reading. Labels and captions remain clear at smaller sizes.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '0123456789 · Data typography preview',
                style: AppTypography.dataTextTheme(theme.brightness).bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _sectionTitle(context, 'Core spacing', 'A predictable 4-point rhythm'),
        const SizedBox(height: AppSpacing.md),
        const Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _SpacingChip(label: 'XS', value: AppSpacing.xs),
            _SpacingChip(label: 'SM', value: AppSpacing.sm),
            _SpacingChip(label: 'MD', value: AppSpacing.md),
            _SpacingChip(label: 'LG', value: AppSpacing.lg),
            _SpacingChip(label: 'XL', value: AppSpacing.xl),
          ],
        ),
      ],
    );
  }

  Widget _buildComponents(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Components', style: theme.textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Composed from shared theme values, with predictable interaction states.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          showShadow: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(context, 'Actions', 'Button hierarchy'),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppButton(
                    label: 'Primary action',
                    icon: Icons.arrow_forward,
                    onPressed: () => _showDialog(context),
                  ),
                  AppButton(
                    label: 'Secondary',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => _showBottomSheet(context),
                  ),
                  AppButton(
                    label: 'Outlined',
                    variant: AppButtonVariant.outlined,
                    onPressed: () => _showDialog(context),
                  ),
                  AppButton(
                    label: 'Text action',
                    variant: AppButtonVariant.text,
                    onPressed: () => _showBottomSheet(context),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(context, 'Forms', 'Accessible shared fields'),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Email address',
                hint: 'you@example.com',
                prefixIcon: Icons.alternate_email,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Password',
                hint: 'Enter a secure password',
                prefixIcon: Icons.lock_outline,
                controller: _passwordController,
                isPassword: true,
                textInputAction: TextInputAction.done,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(context, 'Status', 'Meaningful color and text'),
              const SizedBox(height: AppSpacing.md),
              const Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppStatusBadge(
                    label: 'In progress',
                    tone: AppStatusTone.info,
                  ),
                  AppStatusBadge(
                    label: 'Completed',
                    tone: AppStatusTone.success,
                  ),
                  AppStatusBadge(label: 'Pending', tone: AppStatusTone.warning),
                  AppStatusBadge(
                    label: 'Needs attention',
                    tone: AppStatusTone.error,
                  ),
                  AppStatusBadge(label: 'Draft'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStates(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Application states', style: theme.textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'State components are presentation only; features provide real data, progress and retry behavior.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(context, 'Loading', 'Skeleton placeholder'),
              const SizedBox(height: AppSpacing.lg),
              const AppLoadingSkeleton(height: 22, width: 210),
              const SizedBox(height: AppSpacing.md),
              const AppLoadingSkeleton(height: 14),
              const SizedBox(height: AppSpacing.xs),
              const AppLoadingSkeleton(height: 14, width: 270),
              const SizedBox(height: AppSpacing.lg),
              const AppLoadingSkeleton(height: 100, borderRadius: AppRadii.md),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: AppEmptyState(
            title: 'Nothing here yet',
            description: 'An empty state can guide the next useful action.',
            action: AppButton(
              label: 'Explore components',
              variant: AppButtonVariant.outlined,
              onPressed: () => setState(() {
                _selectedIndex = 1;
              }),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: AppErrorState(
            title: 'Connection interrupted',
            description: 'Feature screens can connect this state to their actual request and retry handler.',
            onRetry: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Retry behavior is supplied by the owning feature.',
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xxs),
        Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }

  Future<void> _showDialog(BuildContext context) {
    return AppOverlay.showDialog<void>(
      context: context,
      title: 'Shared dialog',
      message: 'This dialog adapts to the app theme and responsive layout.',
      confirmLabel: 'Got it',
      cancelLabel: 'Cancel',
    );
  }

  Future<void> _showBottomSheet(BuildContext context) {
    return AppOverlay.showBottomSheet<void>(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Bottom sheet', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'A shared surface for contextual actions on mobile and web.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: color.computeLuminance() > 0.45
                ? AppColors.mainText
                : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _SpacingChip extends StatelessWidget {
  const _SpacingChip({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text('$label · ${value.toInt()}'),
      avatar: Container(
        width: value.clamp(8, 24),
        height: value.clamp(8, 24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
      ),
    );
  }
}
