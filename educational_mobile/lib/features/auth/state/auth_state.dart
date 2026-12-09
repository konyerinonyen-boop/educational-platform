import '../data/models/auth_user.dart';

class AuthState {
  const AuthState({
    this.isInitialized = false,
    this.isLoading = false,
    this.user,
    this.registrationEmail,
    this.errorMessage,
    this.noticeMessage,
    this.fieldErrors = const {},
  });

  final bool isInitialized;
  final bool isLoading;
  final AuthUser? user;
  final String? registrationEmail;
  final String? errorMessage;
  final String? noticeMessage;
  final Map<String, List<String>> fieldErrors;

  bool get isAuthenticated => user != null;
  bool get registrationComplete => registrationEmail != null;

  AuthState copyWith({
    bool? isInitialized,
    bool? isLoading,
    AuthUser? user,
    bool clearUser = false,
    String? registrationEmail,
    bool clearRegistration = false,
    String? errorMessage,
    bool clearError = false,
    String? noticeMessage,
    bool clearNotice = false,
    Map<String, List<String>>? fieldErrors,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      user: clearUser ? null : user ?? this.user,
      registrationEmail: clearRegistration
          ? null
          : registrationEmail ?? this.registrationEmail,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      noticeMessage: clearNotice ? null : noticeMessage ?? this.noticeMessage,
      fieldErrors: fieldErrors ?? this.fieldErrors,
    );
  }
}
