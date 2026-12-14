import 'package:flutter/widgets.dart';

import 'tutorial_centre_controller.dart';

class TutorialCentreScope extends InheritedWidget {
  const TutorialCentreScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final TutorialCentreController? controller;

  static TutorialCentreController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TutorialCentreScope>()
        ?.controller;
  }

  static TutorialCentreController of(BuildContext context) {
    final TutorialCentreController? controller = maybeOf(context);
    if (controller == null) {
      throw StateError('Tutorial centre management is not configured.');
    }

    return controller;
  }

  @override
  bool updateShouldNotify(TutorialCentreScope oldWidget) {
    return controller != oldWidget.controller;
  }
}
