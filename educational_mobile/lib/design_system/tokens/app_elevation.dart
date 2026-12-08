import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppElevation {
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x080F172A), blurRadius: 16, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> floating = [
    BoxShadow(color: Color(0x140B2E59), blurRadius: 24, offset: Offset(0, 10)),
  ];

  static List<BoxShadow> forColorScheme(ColorScheme colorScheme) => [
    BoxShadow(
      color: colorScheme.brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.24)
          : AppColors.mainText.withValues(alpha: 0.06),
      blurRadius: 18,
      offset: const Offset(0, 5),
    ),
  ];
}
