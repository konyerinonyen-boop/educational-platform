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

  String get safeMessage => message;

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
      NetworkFailureType.connection => 'We couldn’t connect to the server. Please check your internet connection and try again.',
      NetworkFailureType.timeout =>
        'The request is taking longer than expected. Please try again.',
      NetworkFailureType.invalidResponse =>
        'We received an unexpected response. Please try again shortly.',
      NetworkFailureType.secureStorage =>
        'We couldn’t securely save your login session. Please sign in again.',
      NetworkFailureType.unknown => 'Something went wrong. Please try again.',
    };
  }

  @override
  String toString() => message;
}
