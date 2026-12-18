import 'package:flutter/widgets.dart';

import 'recruitment_controller.dart';

class RecruitmentScope extends InheritedWidget {
  const RecruitmentScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final RecruitmentController? controller;

  static RecruitmentController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<RecruitmentScope>()
        ?.controller;
  }

  static RecruitmentController of(BuildContext context) {
    final RecruitmentController? controller = maybeOf(context);
    if (controller == null) {
      throw StateError('Recruitment is not configured.');
    }

    return controller;
  }

  @override
  bool updateShouldNotify(RecruitmentScope oldWidget) =>
      controller != oldWidget.controller;
}
