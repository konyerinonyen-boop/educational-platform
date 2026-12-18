import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    String? bearerToken,
  }) {
    return _send('PATCH', path, body: body, bearerToken: bearerToken);
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required String fileName,
    required Uint8List fileBytes,
    String? bearerToken,
    bool spoofPatch = false,
  }) async {
    final Uri uri = Uri.parse('$_baseUrl$path');
    final http.MultipartRequest request = http.MultipartRequest('POST', uri)
      ..headers.addAll({
        'Accept': 'application/json',
        if (bearerToken != null && bearerToken.isNotEmpty)
          'Authorization': 'Bearer $bearerToken',
      })
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile.fromBytes(fileField, fileBytes, filename: fileName),
      );
    if (spoofPatch) {
      request.fields['_method'] = 'PATCH';
    }

    try {
      final http.Response response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      return _decodeJsonResponse(response);
    } on ApiException {
      rethrow;
    } on NetworkException {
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

  Future<ApiDownloadedFile> getFile(
    String path, {
    String? bearerToken,
    required String fallbackFileName,
  }) async {
    final Uri uri = Uri.parse('$_baseUrl$path');
    final http.Request request = http.Request('GET', uri)
      ..headers.addAll({
        'Accept': '*/*',
        if (bearerToken != null && bearerToken.isNotEmpty)
          'Authorization': 'Bearer $bearerToken',
      });

    try {
      final http.Response response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        Map<String, dynamic> payload = const {};
        try {
          payload = _decodePayload(response.body);
        } on FormatException {
          // Non-JSON errors still receive the standard status message.
        }
        throw _apiException(response.statusCode, payload);
      }

      final String? disposition = response.headers['content-disposition'];
      final RegExpMatch? match = disposition == null
          ? null
          : RegExp(
              r'filename="?([^";]+)"?',
              caseSensitive: false,
            ).firstMatch(disposition);
      return ApiDownloadedFile(
        bytes: response.bodyBytes,
        fileName: match?.group(1) ?? fallbackFileName,
        mimeType:
            response.headers['content-type'] ?? 'application/octet-stream',
      );
    } on ApiException {
      rethrow;
    } on NetworkException {
      rethrow;
    } on TimeoutException catch (error) {
      throw NetworkException(NetworkFailureType.timeout, cause: error);
    } on http.ClientException catch (error) {
      throw NetworkException(NetworkFailureType.connection, cause: error);
    } on Exception catch (error) {
      throw NetworkException(NetworkFailureType.unknown, cause: error);
    }
  }

  Future<Map<String, dynamic>> delete(String path, {String? bearerToken}) {
    return _send('DELETE', path, bearerToken: bearerToken);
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

      return _decodeJsonResponse(response);
    } on ApiException {
      rethrow;
    } on NetworkException {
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

  Map<String, dynamic> _decodeJsonResponse(http.Response response) {
    final Map<String, dynamic> payload;
    try {
      payload = _decodePayload(response.body);
    } on FormatException {
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _apiException(response.statusCode, const {});
      }
      throw const NetworkException(NetworkFailureType.invalidResponse);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response.statusCode, payload);
    }
    if (payload['success'] == false) {
      throw _apiException(response.statusCode, payload);
    }
    return payload;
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
              .map((message) => message.trim())
              .where(_isSafeBackendMessage)
              .toList(growable: false);

          if (messages.isNotEmpty) {
            errors[_displayField(entry.key.toString())] = messages;
          }
        } else if (value is String) {
          final String message = value.trim();

          if (_isSafeBackendMessage(message)) {
            errors[_displayField(entry.key.toString())] = [message];
          }
        }
      }
    }

    final String message = _messageForStatus(statusCode, payload);

    return ApiException(
      statusCode: statusCode,
      message: message,
      fieldErrors: errors,
    );
  }

  static String _messageForStatus(
    int statusCode,
    Map<String, dynamic> payload,
  ) {
    final String? backendMessage = _extractSafeBackendMessage(payload);

    return switch (statusCode) {
      400 => backendMessage ?? 'We couldn’t process that request. Please check your information and try again.',

      401 => 'Your sign-in details are incorrect or your session has expired. Please sign in again.',

      403 =>
        backendMessage ?? 'You don’t have permission to perform this action.',

      404 => backendMessage ?? 'We couldn’t find what you were looking for. Please check and try again.',

      409 => backendMessage ?? 'This action conflicts with your existing account. Please check your account details and try again.',

      422 => 'Some of the information you entered needs attention. Please review the highlighted fields.',

      429 =>
        'You’ve made too many requests. Please wait a moment and try again.',

      >= 500 => 'Our service is temporarily unavailable. Your information is safe. Please try again shortly.',

      _ =>
        backendMessage ??
            'We couldn’t complete your request. Please try again.',
    };
  }

  static String? _extractSafeBackendMessage(Map<String, dynamic> payload) {
    final Object? rawMessage = payload['message'];

    if (rawMessage is! String) {
      return null;
    }

    final String message = rawMessage.trim();

    if (message.isEmpty ||
        message.length > 240 ||
        !_isSafeBackendMessage(message)) {
      return null;
    }

    return message;
  }

  static bool _isSafeBackendMessage(String value) {
    final String normalized = value.toLowerCase();

    const List<String> internalMarkers = [
      'sqlstate',
      'stack trace',
      'exception',
      'database',
      'queryexception',
      '.php',
      '/var/',
      r'\app\',
      'select ',
      'insert ',
      'update ',
      'delete ',
      'syntax error',
      'connection refused',
      'access denied for user',
      'vendor/',
      'fatal error',
      'undefined method',
      'undefined variable',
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

class ApiDownloadedFile {
  const ApiDownloadedFile({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}
