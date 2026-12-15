import '../data/services/google_identity_provider.dart';

/// Google identity lifecycle: lazy initialization, sign-in and web token
/// stream, kept separate from session/state concerns.
class GoogleIdentityCoordinator {
  GoogleIdentityCoordinator({GoogleIdentityProvider? provider})
    : _provider = provider ?? GoogleSignInIdentityProvider();

  final GoogleIdentityProvider _provider;

  Stream<String> get webIdTokens => _provider.webIdTokens;

  Future<void> initialize() => _provider.initialize();

  Future<String?> signIn() => _provider.signIn();

  Future<void> dispose() async {
    if (_provider case GoogleSignInIdentityProvider implementation) {
      await implementation.dispose();
    }
  }
}
