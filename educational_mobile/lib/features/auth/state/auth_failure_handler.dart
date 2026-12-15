import '../../../core/network/api_exception.dart';

/// Maps authentication failures into user-safe messages, field errors and
/// session-expiry decisions without duplicating that logic in every operation.
class AuthFailureHandler {
  const AuthFailureHandler();

  /// Returns true when the failure represents an expired session that must
  /// clear the locally stored token.
  bool isExpiredSession(Object error) {
    if (error is! ApiException) {
      return false;
    }

    return error.isUnauthorized;
  }

  String message(Object error) {
    if (error is String) {
      return error;
    }

    if (error is ApiException) {
      return error.safeMessage;
    }

    if (error is NetworkException) {
      return error.message;
    }

    return 'Something went wrong. Please try again.';
  }

  Map<String, List<String>> fieldErrors(Object error) {
    if (error is ApiException) {
      return error.fieldErrors;
    }

    return const {};
  }
}
