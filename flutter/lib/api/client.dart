import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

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
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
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

  Future<dynamic> get(String path) async {
    final headers = await _getHeaders();
    final response = await _httpClient.get(
      Uri.parse('$baseUrl$path'),
      headers: headers,
    );
    return _handleResponse(response);
  }

  Future<List<int>> getBytes(String path) async {
    final headers = await _getHeaders();
    final response = await _httpClient.get(
      Uri.parse('$baseUrl$path'),
      headers: headers,
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    throw ApiException(statusCode: response.statusCode, message: response.body);
  }

  Future<dynamic> post(String path,
      {Map<String, dynamic>? body, Future<void> Function()? beforeSend}) async {
    final headers = await _getHeaders();
    await beforeSend?.call();
    final response = await _httpClient.post(
      Uri.parse('$baseUrl$path'),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  Future<dynamic> uploadBytes(
    String path, {
    required String fieldName,
    required String filename,
    required List<int> bytes,
    Map<String, String> fields = const {},
  }) async {
    final token = await _getToken();
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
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

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    final headers = await _getHeaders();
    final response = await _httpClient.put(
      Uri.parse('$baseUrl$path'),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  Future<dynamic> putBytes(String path, List<int> bytes,
      {Future<void> Function()? beforeSend}) async {
    final headers = await _getHeaders();
    await beforeSend?.call();
    headers['Content-Type'] = 'application/octet-stream';
    final response = await _httpClient.put(
      Uri.parse('$baseUrl$path'),
      headers: headers,
      body: bytes,
    );
    return _handleResponse(response);
  }

  Future<dynamic> patch(String path, {Map<String, dynamic>? body}) async {
    final headers = await _getHeaders();
    final response = await _httpClient.patch(
      Uri.parse('$baseUrl$path'),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  Future<dynamic> delete(String path) async {
    final headers = await _getHeaders();
    final response = await _httpClient.delete(
      Uri.parse('$baseUrl$path'),
      headers: headers,
    );
    return _handleResponse(response);
  }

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

// 全局 API 客户端实例
final apiClient = ApiClient();
