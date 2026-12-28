import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/account_storage_scope.dart';
import '../services/session_credential_store.dart';

import 'endpoints.dart';

class ApiClient {
  final String baseUrl;
  final http.Client _httpClient;
  final Future<String?> Function()? _tokenProvider;

  ApiClient({
    this.baseUrl = hayPetApiBaseUrl,
    http.Client? httpClient,
    Future<String?> Function()? tokenProvider,
  })  : _httpClient = httpClient ?? http.Client(),
        _tokenProvider = tokenProvider;

  Future<String?> _getToken() async {
    if (_tokenProvider != null) {
      return _tokenProvider();
    }
    final credential = await SessionCredentialStore().read(baseUrl,
        allowLegacy: normalizeAccountBackend(baseUrl) ==
            normalizeAccountBackend(hayPetApiBaseUrl));
    return credential.token;
  }

  Future<bool> hasToken() async {
    final token = await _getToken();
    return token != null &&
        token.isNotEmpty &&
        token != 'demo-token' &&
        !token.startsWith('dev-mock-');
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await _getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // Never follow a redirect with account credentials to another deployment.
  Future<http.Response> _send(
      String method, String path, Map<String, String> headers,
      {String? body, List<int>? bytes}) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..followRedirects = false
      ..headers.addAll(headers);
    if (body != null) request.body = body;
    if (bytes != null) request.bodyBytes = bytes;
    return http.Response.fromStream(await _httpClient.send(request));
  }

  Future<dynamic> get(String path) async =>
      _handleResponse(await _send('GET', path, await _getHeaders()));

  Future<List<int>> getBytes(String path) async {
    final response = await _send('GET', path, await _getHeaders());
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    throw ApiException(statusCode: response.statusCode, message: response.body);
  }

  Future<dynamic> post(String path,
      {Map<String, dynamic>? body, Future<void> Function()? beforeSend}) async {
    final headers = await _getHeaders();
    await beforeSend?.call();
    return _handleResponse(await _send('POST', path, headers,
        body: body != null ? jsonEncode(body) : null));
  }

  Future<dynamic> uploadBytes(
    String path, {
    required String fieldName,
    required String filename,
    required List<int> bytes,
    Map<String, String> fields = const {},
  }) async {
    final token = await _getToken();
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
      ..followRedirects = false;
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.files.add(http.MultipartFile.fromBytes(
      fieldName,
      bytes,
      filename: filename,
    ));
    request.fields.addAll(fields);
    final streamed = await _httpClient.send(request);
    final response = await http.Response.fromStream(streamed);
    return _handleResponse(response);
  }

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) async =>
      _handleResponse(await _send('PUT', path, await _getHeaders(),
          body: body != null ? jsonEncode(body) : null));

  Future<dynamic> putBytes(String path, List<int> bytes,
      {Future<void> Function()? beforeSend}) async {
    final headers = await _getHeaders();
    await beforeSend?.call();
    headers['Content-Type'] = 'application/octet-stream';
    return _handleResponse(await _send('PUT', path, headers, bytes: bytes));
  }

  Future<dynamic> patch(String path, {Map<String, dynamic>? body}) async =>
      _handleResponse(await _send('PATCH', path, await _getHeaders(),
          body: body != null ? jsonEncode(body) : null));

  Future<dynamic> delete(String path) async =>
      _handleResponse(await _send('DELETE', path, await _getHeaders()));

  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: response.body,
      );
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  ApiException({required this.statusCode, required this.message});

  @override
  String toString() => 'ApiException: $statusCode - $message';
}
