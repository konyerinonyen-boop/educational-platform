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

      final Map<String, dynamic> payload = _decodePayload(response.body);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _apiException(response.statusCode, payload);
      }

      if (payload['success'] == false) {
        throw _apiException(response.statusCode, payload);
      }

      return payload;
    } on ApiException {
      rethrow;
    } on TimeoutException catch (error) {
      throw NetworkException(
        'The server took too long to respond.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw NetworkException(
        'Could not connect to the server. Check your connection and try again.',
        cause: error,
      );
    } on FormatException catch (error) {
      throw NetworkException(
        'The server returned an invalid response.',
        cause: error,
      );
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
    final Object? rawErrors = payload['errors'];
    final Map<String, List<String>> errors = <String, List<String>>{};

    if (rawErrors is Map) {
      for (final MapEntry<Object?, Object?> entry in rawErrors.entries) {
        final Object? value = entry.value;

        if (value is List) {
          errors[_displayField(entry.key.toString())] = value
              .whereType<String>()
              .toList(growable: false);
        } else if (value is String) {
          errors[_displayField(entry.key.toString())] = [value];
        }
      }
    }

    final Object? rawMessage = payload['message'];

    return ApiException(
      statusCode: statusCode,
      message: rawMessage is String && rawMessage.isNotEmpty
          ? rawMessage
          : _messageForStatus(statusCode),
      fieldErrors: errors,
    );
  }

  static String _messageForStatus(int statusCode) {
    return switch (statusCode) {
      401 => 'Your session has expired. Please sign in again.',
      403 => 'You are not allowed to perform this action.',
      422 => 'Please check the information you entered.',
      >= 500 => 'The service is temporarily unavailable. Try again shortly.',
      _ => 'The request could not be completed.',
    };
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
