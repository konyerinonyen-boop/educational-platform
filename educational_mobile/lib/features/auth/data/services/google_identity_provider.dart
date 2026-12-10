import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

abstract interface class GoogleIdentityProvider {
  Stream<String> get webIdTokens;

  Future<void> initialize();

  Future<String?> signIn();
}

class GoogleSignInIdentityProvider implements GoogleIdentityProvider {
  GoogleSignInIdentityProvider({GoogleSignIn? googleSignIn})
    : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  static const String _webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static const String _configuredServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  final GoogleSignIn _googleSignIn;
  final StreamController<String> _webTokens =
      StreamController<String>.broadcast();
  Future<void>? _initialization;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _authenticationEvents;

  String get _serverClientId => _configuredServerClientId.isNotEmpty
      ? _configuredServerClientId
      : _webClientId;

  @override
  Stream<String> get webIdTokens => _webTokens.stream;

  @override
  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    if (_serverClientId.isEmpty || (kIsWeb && _webClientId.isEmpty)) {
      throw const GoogleIdentityException(configurationMissing: true);
    }

    await _googleSignIn.initialize(
      clientId: kIsWeb ? _webClientId : null,
      serverClientId: kIsWeb ? null : _serverClientId,
    );

    _authenticationEvents ??= _googleSignIn.authenticationEvents.listen(
      (GoogleSignInAuthenticationEvent event) {
        if (event case GoogleSignInAuthenticationEventSignIn(:final user)) {
          final String? idToken = user.authentication.idToken;
          if (idToken != null && idToken.isNotEmpty) {
            _webTokens.add(idToken);
          }
        }
      },
      onError: (Object _) {
        _webTokens.addError(const GoogleIdentityException());
      },
    );
  }

  @override
  Future<String?> signIn() async {
    await initialize();

    if (!_googleSignIn.supportsAuthenticate()) {
      return null;
    }

    try {
      final GoogleSignInAccount account = await _googleSignIn.authenticate();
      final String? idToken = account.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw const GoogleIdentityException();
      }

      return idToken;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }

      throw const GoogleIdentityException();
    } on GoogleIdentityException {
      rethrow;
    } on Object {
      throw const GoogleIdentityException();
    }
  }

  Future<void> dispose() async {
    await _authenticationEvents?.cancel();
    await _webTokens.close();
  }
}

class GoogleIdentityException implements Exception {
  const GoogleIdentityException({this.configurationMissing = false});

  final bool configurationMissing;

  String get safeMessage => configurationMissing
      ? 'Google sign-in is not configured for this app. Please use email and password or contact support.'
      : 'Google sign-in could not be completed. Please try again.';
}
