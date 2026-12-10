import 'package:educational_mobile/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../state/auth_state.dart';
import '../widgets/auth_page_scaffold.dart';
import '../widgets/google_identity_button.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.of(context);
    final AuthState state = auth.state;
    final ThemeData theme = Theme.of(context);

    return AuthPageScaffold(
      title: 'Sign in',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Welcome back', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Sign in with the email address and password for your account.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              label: 'Email address',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              prefixIcon: Icons.alternate_email,
              enabled: !state.isLoading,
              validator: _emailValidator,
            ),
            if (state.fieldErrors['email']?.firstOrNull case final error?)
              _fieldError(context, error),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Password',
              controller: _password,
              isPassword: true,
              textInputAction: TextInputAction.done,
              enabled: !state.isLoading,
              onFieldSubmitted: (_) => _submit(auth),
              validator: (value) => value == null || value.isEmpty
                  ? 'Enter your password.'
                  : null,
            ),
            if (state.fieldErrors['password']?.firstOrNull case final error?)
              _fieldError(context, error),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: state.isLoading
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ForgotPasswordScreen(),
                        ),
                      ),
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Sign in',
              icon: Icons.login,
              expand: true,
              isLoading: state.isLoading,
              onPressed: state.isLoading ? null : () => _submit(auth),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text('OR'),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            GoogleIdentityButton(
              label: 'Continue with Google',
              onIdToken: (String idToken) async {
                final NavigatorState navigator = Navigator.of(context);
                final bool signedIn = await auth.loginWithGoogle(idToken);
                if (!signedIn || !navigator.mounted) {
                  return;
                }

                navigator.popUntil((route) => route.isFirst);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Your Google identity is verified by EduPlatform before an account is created or linked.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  String? _emailValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your email address.';
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
      return 'Enter a valid email address.';
    }

    return null;
  }

  Widget _fieldError(BuildContext context, String error) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        error,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final bool signedIn = await auth.login(
      email: _email.text.trim(),
      password: _password.text,
    );

    if (signedIn && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }
}
