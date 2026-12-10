import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_gate.dart';
import 'screens/password_reset_screen.dart';
import 'screens/tutorial_invitation_screen.dart';

class AppLinkEntryPoint extends StatelessWidget {
  const AppLinkEntryPoint({super.key});

  @override
  Widget build(BuildContext context) {
    final Uri? link = _initialLink();

    if (link != null) {
      final List<String> segments = link.pathSegments
          .where((String segment) => segment.isNotEmpty)
          .toList(growable: false);

      if ((segments.isNotEmpty && segments.last == 'reset-password') ||
          (link.scheme == 'eduplatform' && link.host == 'reset-password')) {
        final String? email = link.queryParameters['email'];
        final String? token = link.queryParameters['token'];
        if (email != null &&
            email.isNotEmpty &&
            token != null &&
            token.isNotEmpty) {
          return PasswordResetScreen(email: email, token: token);
        }
      }

      if ((segments.length >= 2 && segments[segments.length - 2] == 'invite') ||
          (link.scheme == 'eduplatform' && link.host == 'invite')) {
        final String? token = segments.isEmpty
            ? link.queryParameters['token']
            : segments.last;
        if (token != null && token.isNotEmpty) {
          return TutorialInvitationScreen(token: token);
        }
      }

      if (segments.lastOrNull == 'sign-in' ||
          (link.scheme == 'eduplatform' && link.host == 'sign-in')) {
        return const AuthGate();
      }
    }

    return const AuthGate();
  }

  static Uri? _initialLink() {
    if (kIsWeb) {
      return Uri.base;
    }

    final Uri? route = Uri.tryParse(
      WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    );
    if (route != null &&
        (route.scheme == 'eduplatform' ||
            route.path.endsWith('/reset-password') ||
            route.pathSegments.contains('invite'))) {
      return route;
    }

    final Uri uri = Uri.base;
    if (uri.scheme == 'eduplatform' &&
        (uri.host == 'reset-password' || uri.host == 'invite')) {
      return uri;
    }

    return null;
  }

  static Route<dynamic>? routeFor(RouteSettings settings) {
    final Uri? link = Uri.tryParse(settings.name ?? '');
    if (link == null) {
      return null;
    }

    final List<String> segments = link.pathSegments
        .where((String segment) => segment.isNotEmpty)
        .toList(growable: false);

    if ((segments.isNotEmpty && segments.last == 'reset-password') ||
        (link.scheme == 'eduplatform' && link.host == 'reset-password')) {
      final String? email = link.queryParameters['email'];
      final String? token = link.queryParameters['token'];
      if (email != null &&
          email.isNotEmpty &&
          token != null &&
          token.isNotEmpty) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => PasswordResetScreen(email: email, token: token),
        );
      }
    }

    if ((segments.length >= 2 && segments[segments.length - 2] == 'invite') ||
        (link.scheme == 'eduplatform' && link.host == 'invite')) {
      final String? token = segments.isEmpty
          ? link.queryParameters['token']
          : segments.last;
      if (token != null && token.isNotEmpty) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => TutorialInvitationScreen(token: token),
        );
      }
    }

    if (segments.lastOrNull == 'sign-in' ||
        (link.scheme == 'eduplatform' && link.host == 'sign-in')) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const AuthGate(),
      );
    }

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => const AppLinkEntryPoint(),
    );
  }
}
