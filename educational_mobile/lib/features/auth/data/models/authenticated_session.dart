import 'auth_user.dart';

class AuthenticatedSession {
  const AuthenticatedSession({required this.user, required this.token});

  final AuthUser user;
  final String token;
}
