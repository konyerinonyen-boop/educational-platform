class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.fieldErrors = const {},
    this.isMissingSession = false,
  });

  final int statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;
  final bool isMissingSession;

  bool get isUnauthorized => statusCode == 401;

  String get safeMessage {
    return switch (statusCode) {
      401 =>
        'Email or password is incorrect. Check your details and try again.',
      403 => 'Your account cannot access this feature. Check your account status or contact support.',
      409 => 'This request conflicts with the current account state. Sign in to the existing account or check whether it is already linked.',
      422 => 'Please check the highlighted fields and try again.',
      >= 500 =>
        'The service is temporarily unavailable. Please try again shortly.',
      _ => 'We could not complete that request. Please try again.',
    };
  }

  @override
  String toString() => safeMessage;
}

enum NetworkFailureType {
  connection,
  timeout,
  invalidResponse,
  secureStorage,
  unknown,
}

class NetworkException implements Exception {
  const NetworkException(this.type, {this.cause});

  final NetworkFailureType type;
  final Object? cause;

  String get message {
    return switch (type) {
      NetworkFailureType.connection => 'Could not connect to the service. Check your connection and try again.',
      NetworkFailureType.timeout =>
        'The request timed out. Check your connection and try again.',
      NetworkFailureType.invalidResponse =>
        'The service returned an invalid response. Please try again.',
      NetworkFailureType.secureStorage =>
        'Could not securely save your session. Please try signing in again.',
      NetworkFailureType.unknown =>
        'Something went wrong while contacting the service. Please try again.',
    };
  }

  @override
  String toString() => message;
}
