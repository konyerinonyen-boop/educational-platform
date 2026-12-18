import 'package:material_ui/material_ui.dart';

import 'core/network/api_client.dart';
import 'core/storage/secure_token_storage.dart';
import 'design_system/app_theme.dart';
import 'design_system/widgets/app_feedback.dart';
import 'features/auth/data/repositories/authentication_repository.dart';
import 'features/auth/data/repositories/tutorial_invitation_repository.dart';
import 'features/auth/data/services/auth_api_service.dart';
import 'features/auth/data/services/tutorial_invitation_api_service.dart';
import 'features/auth/presentation/app_link_entry_point.dart';
import 'features/auth/state/auth_controller.dart';
import 'features/auth/state/auth_scope.dart';
import 'features/auth/state/auth_state.dart';
import 'features/tutorial_centres/data/repositories/tutorial_centre_repository.dart';
import 'features/tutorial_centres/data/services/tutorial_centre_api_service.dart';
import 'features/tutorial_centres/state/tutorial_centre_controller.dart';
import 'features/tutorial_centres/state/tutorial_centre_scope.dart';
import 'features/recruitment/data/repositories/recruitment_repository.dart';
import 'features/recruitment/data/services/recruitment_api_service.dart';
import 'features/recruitment/state/recruitment_controller.dart';
import 'features/recruitment/state/recruitment_scope.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({
    this.controller,
    this.tutorialCentreController,
    this.recruitmentController,
    super.key,
  });

  final AuthController? controller;
  final TutorialCentreController? tutorialCentreController;
  final RecruitmentController? recruitmentController;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AuthController _controller;
  late final TutorialCentreController? _tutorialCentreController;
  late final ApiClient? _ownedApiClient;
  late final bool _ownsController;
  late final bool _ownsTutorialCentreController;
  late final RecruitmentController? _recruitmentController;
  late final bool _ownsRecruitmentController;
  late final AppFeedbackService _feedbackService;
  late AuthState _lastAuthState;

  @override
  void initState() {
    super.initState();

    _ownsController = widget.controller == null;
    _feedbackService = AppFeedbackService();

    if (_ownsController) {
      final ApiClient apiClient = ApiClient.configured();
      _ownedApiClient = apiClient;
      final SecureTokenStorage tokenStorage = SecureTokenStorage();

      final AuthController authController = AuthController(
        ApiAuthenticationRepository(AuthApiService(apiClient), tokenStorage),
        tutorialInvitationRepository: ApiTutorialInvitationRepository(
          TutorialInvitationApiService(apiClient),
          tokenStorage,
        ),
      );
      _controller = authController;
      _ownsTutorialCentreController = widget.tutorialCentreController == null;
      _tutorialCentreController =
          widget.tutorialCentreController ??
          TutorialCentreController(
            ApiTutorialCentreRepository(
              TutorialCentreApiService(apiClient),
              tokenStorage,
            ),
            onSessionExpired: authController.refreshUser,
            refreshAuthenticatedUser: authController.refreshUser,
          );
      _ownsRecruitmentController = widget.recruitmentController == null;
      _recruitmentController =
          widget.recruitmentController ??
          RecruitmentController(
            ApiRecruitmentRepository(
              RecruitmentApiService(apiClient),
              tokenStorage,
            ),
            onSessionExpired: authController.refreshUser,
          );
    } else {
      _ownedApiClient = null;
      _controller = widget.controller!;
      _tutorialCentreController = widget.tutorialCentreController;
      _ownsTutorialCentreController = false;
      _recruitmentController = widget.recruitmentController;
      _ownsRecruitmentController = false;
    }

    _lastAuthState = _controller.state;
    _controller.addListener(_presentAuthFeedback);
  }

  void _presentAuthFeedback() {
    final AuthState state = _controller.state;
    final AuthState previous = _lastAuthState;
    _lastAuthState = state;

    final bool errorChanged =
        state.errorMessage != null &&
        (state.errorMessage != previous.errorMessage ||
            !_sameFieldErrors(state.fieldErrors, previous.fieldErrors));

    if (errorChanged) {
      final bool hasFieldErrors = state.fieldErrors.isNotEmpty;
      _feedbackService.showError(
        hasFieldErrors
            ? 'Check your details'
            : 'Request could not be completed',
        hasFieldErrors
            ? 'Please review the highlighted fields.'
            : state.errorMessage!,
      );
      return;
    }

    if (state.noticeMessage != null &&
        state.noticeMessage != previous.noticeMessage) {
      switch (state.noticeType) {
        case AuthNoticeType.success:
          _feedbackService.showSuccess('Success', state.noticeMessage!);
        case AuthNoticeType.warning:
          _feedbackService.showWarning('Please note', state.noticeMessage!);
        case AuthNoticeType.information:
          _feedbackService.showInformation('Information', state.noticeMessage!);
      }
    }
  }

  static bool _sameFieldErrors(
    Map<String, List<String>> first,
    Map<String, List<String>> second,
  ) {
    if (first.length != second.length) {
      return false;
    }

    for (final MapEntry<String, List<String>> entry in first.entries) {
      final List<String>? other = second[entry.key];
      if (other == null || other.length != entry.value.length) {
        return false;
      }

      for (int index = 0; index < other.length; index++) {
        if (other[index] != entry.value[index]) {
          return false;
        }
      }
    }

    return true;
  }

  @override
  void dispose() {
    _controller.removeListener(_presentAuthFeedback);
    _feedbackService.dispose();
    if (_ownsTutorialCentreController) {
      _tutorialCentreController?.dispose();
    }
    if (_ownsRecruitmentController) {
      _recruitmentController?.dispose();
    }
    if (_ownsController) {
      _controller.dispose();
      _ownedApiClient?.close();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      controller: _controller,
      child: RecruitmentScope(
        controller: _recruitmentController,
        child: TutorialCentreScope(
          controller: _tutorialCentreController,
          child: MaterialApp(
            title: 'AXORA',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.system,
            navigatorObservers: [
              AppFeedbackNavigatorObserver(_feedbackService),
            ],
            home: const AppLinkEntryPoint(),
            onGenerateRoute: AppLinkEntryPoint.routeFor,
            builder: (BuildContext context, Widget? child) {
              return AppFeedbackHost(
                service: _feedbackService,
                child: child ?? const SizedBox.shrink(),
              );
            },
          ),
        ),
      ),
    );
  }
}
