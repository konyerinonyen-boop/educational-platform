class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.fieldErrors = const {},
  });

  final int statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class NetworkException implements Exception {
  const NetworkException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}
