import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    required String baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _baseUrl = _normalizeBaseUrl(baseUrl),
       _client = client ?? http.Client();

  factory ApiClient.configured({http.Client? client}) {
    return ApiClient(baseUrl: ApiConfig.baseUrl, client: client);
  }

  final String _baseUrl;
  final http.Client _client;
  final Duration timeout;

  Future<Map<String, dynamic>> get(String path, {String? bearerToken}) {
    return _send('GET', path, bearerToken: bearerToken);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? bearerToken,
  }) {
    return _send('POST', path, body: body, bearerToken: bearerToken);
  }

  void close() {
    _client.close();
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? bearerToken,
  }) async {
    final Uri uri = Uri.parse('$_baseUrl$path');
    final Map<String, String> headers = {
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (bearerToken != null && bearerToken.isNotEmpty)
        'Authorization': 'Bearer $bearerToken',
    };

    try {
      final http.Response response = await _client
          .send(
            http.Request(method, uri)
              ..headers.addAll(headers)
              ..body = body == null ? '' : jsonEncode(body),
          )
          .then(http.Response.fromStream)
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final Map<String, dynamic> payload;
        if (response.statusCode == 422) {
          try {
            payload = _decodePayload(response.body);
          } on FormatException {
            throw _apiException(response.statusCode, const {});
          }
        } else {
          payload = const {};
        }

        throw _apiException(response.statusCode, payload);
      }

      final Map<String, dynamic> payload = _decodePayload(response.body);

      if (payload['success'] == false) {
        throw _apiException(response.statusCode, payload);
      }

      return payload;
    } on ApiException {
      rethrow;
    } on TimeoutException catch (error) {
      throw NetworkException(NetworkFailureType.timeout, cause: error);
    } on http.ClientException catch (error) {
      throw NetworkException(NetworkFailureType.connection, cause: error);
    } on FormatException catch (error) {
      throw NetworkException(NetworkFailureType.invalidResponse, cause: error);
    } on Exception catch (error) {
      throw NetworkException(NetworkFailureType.unknown, cause: error);
    }
  }

  static Map<String, dynamic> _decodePayload(String responseBody) {
    if (responseBody.isEmpty) {
      return <String, dynamic>{};
    }

    final Object? decoded = jsonDecode(responseBody);

    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    throw const FormatException('The response must be a JSON object.');
  }

  static ApiException _apiException(
    int statusCode,
    Map<String, dynamic> payload,
  ) {
    final Map<String, List<String>> errors = <String, List<String>>{};

    final Object? rawErrors = payload['errors'];

    if (statusCode == 422 && rawErrors is Map) {
      for (final MapEntry<Object?, Object?> entry in rawErrors.entries) {
        final Object? value = entry.value;

        if (value is List) {
          final List<String> messages = value
              .whereType<String>()
              .where(_isSafeValidationMessage)
              .toList(growable: false);

          if (messages.isNotEmpty) {
            errors[_displayField(entry.key.toString())] = messages;
          }
        } else if (value is String) {
          if (_isSafeValidationMessage(value)) {
            errors[_displayField(entry.key.toString())] = [value];
          }
        }
      }
    }

    return ApiException(
      statusCode: statusCode,
      message: _messageForStatus(statusCode),
      fieldErrors: errors,
    );
  }

  static String _messageForStatus(int statusCode) {
    return switch (statusCode) {
      401 =>
        'Email or password is incorrect. Check your details and try again.',
      403 => 'Your account cannot access this feature. Check your account status or contact support.',
      409 => 'This request conflicts with the current account state. Sign in to the existing account or check whether it is already linked.',
      422 => 'Please check the information you entered.',
      >= 500 =>
        'The service is temporarily unavailable. Please try again shortly.',
      _ => 'We could not complete that request. Please try again.',
    };
  }

  static bool _isSafeValidationMessage(String value) {
    final String normalized = value.toLowerCase();
    const List<String> internalMarkers = [
      'sqlstate',
      'stack trace',
      'exception',
      'database',
      '.php',
      '/var/',
      r'\app\',
      'select ',
      'insert ',
      'update ',
      'delete ',
    ];

    return !internalMarkers.any(normalized.contains);
  }

  static String _displayField(String field) {
    return field.startsWith('subjects.') ? 'subjects' : field;
  }

  static String _normalizeBaseUrl(String baseUrl) {
    final Uri? uri = Uri.tryParse(baseUrl);

    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        uri.path.isNotEmpty && uri.path != '/') {
      throw ArgumentError.value(
        baseUrl,
        'baseUrl',
        'Must be an absolute URL containing only the scheme and host.',
      );
    }

    return baseUrl.replaceFirst(RegExp(r'/+$'), '');
  }
}
