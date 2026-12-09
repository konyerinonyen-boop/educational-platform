import 'package:material_ui/material_ui.dart';

import 'core/network/api_client.dart';
import 'core/storage/secure_token_storage.dart';
import 'design_system/app_theme.dart';
import 'features/auth/data/repositories/authentication_repository.dart';
import 'features/auth/data/services/auth_api_service.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/auth/state/auth_controller.dart';
import 'features/auth/state/auth_scope.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({this.controller, super.key});

  final AuthController? controller;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AuthController _controller;
  late final ApiClient? _ownedApiClient;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();

    _ownsController = widget.controller == null;

    if (_ownsController) {
      final ApiClient apiClient = ApiClient.configured();
      _ownedApiClient = apiClient;

      _controller = AuthController(
        ApiAuthenticationRepository(
          AuthApiService(apiClient),
          SecureTokenStorage(),
        ),
      );
    } else {
      _ownedApiClient = null;
      _controller = widget.controller!;
    }
  }

  @override
  void dispose() {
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
      child: MaterialApp(
        title: 'Educational Platform',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        home: const AuthGate(),
      ),
    );
  }
}