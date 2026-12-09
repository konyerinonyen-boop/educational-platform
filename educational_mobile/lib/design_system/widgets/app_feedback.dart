import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_elevation.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

enum AppFeedbackType { error, success, warning, information }

class AppFeedbackMessage {
  const AppFeedbackMessage({
    required this.type,
    required this.title,
    required this.message,
  });

  final AppFeedbackType type;
  final String title;
  final String message;

  @override
  bool operator ==(Object other) {
    return other is AppFeedbackMessage &&
        other.type == type &&
        other.title == title &&
        other.message == message;
  }

  @override
  int get hashCode => Object.hash(type, title, message);
}

class AppFeedbackService extends ChangeNotifier {
  Timer? _dismissTimer;
  AppFeedbackMessage? _current;

  AppFeedbackMessage? get current => _current;

  void show({
    required AppFeedbackType type,
    required String title,
    required String message,
  }) {
    final AppFeedbackMessage next = AppFeedbackMessage(
      type: type,
      title: title,
      message: message,
    );

    if (_current == next) {
      return;
    }

    _dismissTimer?.cancel();
    _current = next;
    notifyListeners();

    if (type != AppFeedbackType.error) {
      _dismissTimer = Timer(_durationFor(type), dismiss);
    }
  }

  void showError(String title, String message) {
    show(type: AppFeedbackType.error, title: title, message: message);
  }

  void showSuccess(String title, String message) {
    show(type: AppFeedbackType.success, title: title, message: message);
  }

  void showWarning(String title, String message) {
    show(type: AppFeedbackType.warning, title: title, message: message);
  }

  void showInformation(String title, String message) {
    show(type: AppFeedbackType.information, title: title, message: message);
  }

  void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;

    if (_current == null) {
      return;
    }

    _current = null;
    notifyListeners();
  }

  static Duration _durationFor(AppFeedbackType type) {
    return switch (type) {
      AppFeedbackType.success ||
      AppFeedbackType.information => const Duration(seconds: 5),
      AppFeedbackType.warning => const Duration(seconds: 7),
      AppFeedbackType.error => Duration.zero,
    };
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }
}

class AppFeedbackScope extends InheritedWidget {
  const AppFeedbackScope({
    required this.service,
    required super.child,
    super.key,
  });

  final AppFeedbackService service;

  static AppFeedbackService of(BuildContext context) {
    final AppFeedbackScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppFeedbackScope>();

    assert(scope != null, 'AppFeedbackScope is missing from the widget tree.');
    return scope!.service;
  }

  @override
  bool updateShouldNotify(AppFeedbackScope oldWidget) {
    return oldWidget.service != service;
  }
}

class AppFeedbackNavigatorObserver extends NavigatorObserver {
  AppFeedbackNavigatorObserver(this.service);

  final AppFeedbackService service;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) {
      service.dismiss();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    service.dismiss();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    service.dismiss();
  }
}

class AppFeedbackHost extends StatelessWidget {
  const AppFeedbackHost({
    required this.service,
    required this.child,
    super.key,
  });

  final AppFeedbackService service;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: service,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final AppFeedbackMessage? feedback = service.current;

        return AppFeedbackScope(
          service: service,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(child: child!),
              if (feedback != null)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: AppFeedbackToast(
                            key: ValueKey<AppFeedbackMessage>(feedback),
                            feedback: feedback,
                            onDismiss: service.dismiss,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class AppFeedbackToast extends StatelessWidget {
  const AppFeedbackToast({
    required this.feedback,
    required this.onDismiss,
    super.key,
  });

  final AppFeedbackMessage feedback;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final (Color foreground, Color surface, IconData icon) = _styleFor(
      feedback.type,
      theme.brightness,
    );

    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: true,
      label:
          '${_typeLabel(feedback.type)}: ${feedback.title}. '
          '${feedback.message}',
      child: Material(
        key: ValueKey<String>('app-feedback-${feedback.type.name}'),
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: theme.colorScheme.outlineVariant),
            boxShadow: AppElevation.forColorScheme(theme.colorScheme),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(icon, color: foreground, semanticLabel: null),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        feedback.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        feedback.message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Dismiss notification',
                child: IconButton(
                  tooltip: null,
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static (Color, Color, IconData) _styleFor(
    AppFeedbackType type,
    Brightness brightness,
  ) {
    final bool isDark = brightness == Brightness.dark;

    return switch (type) {
      AppFeedbackType.error => (
        isDark ? AppColors.darkError : AppColors.error,
        isDark ? AppColors.darkErrorSurface : AppColors.errorSurface,
        Icons.error_outline,
      ),
      AppFeedbackType.success => (
        isDark ? AppColors.darkSuccess : AppColors.success,
        isDark ? AppColors.darkSuccessSurface : AppColors.successSurface,
        Icons.check_circle_outline,
      ),
      AppFeedbackType.warning => (
        isDark ? AppColors.darkWarning : AppColors.warning,
        isDark ? AppColors.darkWarningSurface : AppColors.warningSurface,
        Icons.warning_amber_rounded,
      ),
      AppFeedbackType.information => (
        isDark ? AppColors.darkInfo : AppColors.info,
        isDark ? AppColors.darkInfoSurface : AppColors.infoSurface,
        Icons.info_outline,
      ),
    };
  }

  static String _typeLabel(AppFeedbackType type) {
    return switch (type) {
      AppFeedbackType.error => 'Error',
      AppFeedbackType.success => 'Success',
      AppFeedbackType.warning => 'Warning',
      AppFeedbackType.information => 'Information',
    };
  }
}
