import 'package:material_ui/material_ui.dart';

import '../state/auth_controller.dart';
import '../state/auth_scope.dart';
import '../state/auth_state.dart';
import 'screens/authenticated_account_screen.dart';
import 'screens/email_verification_screen.dart';
import 'screens/google_onboarding_screen.dart';
import 'screens/welcome_screen.dart';
import '../../dashboard/presentation/authenticated_app_shell.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AuthScope.of(context).initialize();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;

    if (state.isLoading && !state.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (state.isAuthenticated) {
      final user = state.user!;

      if (!user.isEmailVerified) {
        return const EmailVerificationScreen();
      }

      if (user.onboardingRequired) {
        return const GoogleOnboardingScreen();
      }

      return AuthenticatedAppShell(user: user);
    }

    if (state.registrationComplete) {
      return const EmailVerificationScreen();
    }

    return const WelcomeScreen();
  }
}
