import 'dart:async';

import 'package:educational_mobile/design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/auth_controller.dart';
import '../../state/auth_scope.dart';
import '../../data/services/google_identity_provider.dart';
import 'google_identity_button_stub.dart'
    if (dart.library.js_interop) 'google_identity_button_web.dart'
    as platform;

class GoogleIdentityButton extends StatefulWidget {
  const GoogleIdentityButton({
    required this.onIdToken,
    required this.label,
    super.key,
  });

  final Future<void> Function(String idToken) onIdToken;
  final String label;

  @override
  State<GoogleIdentityButton> createState() => _GoogleIdentityButtonState();
}

class _GoogleIdentityButtonState extends State<GoogleIdentityButton> {
  late final AuthController _auth;
  StreamSubscription<String>? _tokens;
  bool _isListening = false;
  bool _isInitialized = false;
  bool _initializationFailed = false;
  bool _isStartingSignIn = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isListening) {
      return;
    }

    _isListening = true;
    _auth = AuthScope.of(context);
    if (kIsWeb) {
      _tokens = _auth.webGoogleIdTokens.listen(
        (String token) => unawaited(widget.onIdToken(token)),
        onError: (Object _) => _showError(
          'Google sign-in could not be completed. Please try again.',
        ),
      );
      unawaited(_initialize());
    } else {
      _isInitialized = true;
    }
  }

  Future<void> _initialize() async {
    try {
      await _auth.initializeGoogleIdentity();
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } on Object catch (error) {
      final String message = error is GoogleIdentityException
          ? error.safeMessage
          : 'Google sign-in could not be initialized. Please try again.';
      _showError(message);
      if (mounted) {
        setState(() {
          _initializationFailed = true;
        });
      }
    }
  }

  Future<void> _startNativeSignIn() async {
    if (_isStartingSignIn || _auth.state.isLoading) {
      return;
    }

    setState(() {
      _isStartingSignIn = true;
    });

    try {
      final String? idToken = await _auth.authenticateWithGoogle();
      if (idToken != null) {
        await widget.onIdToken(idToken);
      }
    } on Object catch (error) {
      final String message = error is GoogleIdentityException
          ? error.safeMessage
          : 'Google sign-in could not be completed. Please try again.';
      _showError(message);
    } finally {
      if (mounted) {
        setState(() {
          _isStartingSignIn = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      _auth.showError(message);
      setState(() {
        _isInitialized = false;
        _initializationFailed = true;
      });
    }
  }

  @override
  void dispose() {
    unawaited(_tokens?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _auth,
      builder: (BuildContext context, Widget? child) {
        final bool isLoading = _isStartingSignIn || _auth.state.isLoading;

        if (kIsWeb) {
          if (_initializationFailed) {
            return const Text('Google sign-in is currently unavailable.');
          }

          if (!_isInitialized) {
            return const Center(child: CircularProgressIndicator());
          }

          return Stack(
            alignment: Alignment.center,
            children: [
              IgnorePointer(
                ignoring: isLoading,
                child: platform.buildGoogleIdentityButton(),
              ),
              if (isLoading) const CircularProgressIndicator(),
            ],
          );
        }

        return AppButton(
          label: widget.label,
          variant: AppButtonVariant.outlined,
          icon: Icons.g_mobiledata,
          expand: true,
          isLoading: isLoading,
          onPressed: isLoading ? null : _startNativeSignIn,
        );
      },
    );
  }
}
