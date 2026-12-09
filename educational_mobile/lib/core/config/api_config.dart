import 'package:flutter/foundation.dart';

abstract final class ApiConfig {
  static const String configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String get baseUrl {
    if (configuredBaseUrl.isNotEmpty) {
      final String configuredUrl = configuredBaseUrl.replaceFirst(
        RegExp(r'/+$'),
        '',
      );

      if (!kDebugMode && !Uri.parse(configuredUrl).isScheme('https')) {
        throw StateError('API_BASE_URL must use HTTPS outside debug builds.');
      }

      return configuredUrl;
    }

    if (!kDebugMode) {
      throw StateError(
        'Set API_BASE_URL with --dart-define for non-debug builds.',
      );
    }

    if (kIsWeb) {
      return 'http://localhost:8000';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }

    return 'http://localhost:8000';
  }
}
