import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({required String baseUrl}) : baseUrl = _normalize(baseUrl);

  final String baseUrl;
  String? _token;

  static String _normalize(String value) {
    final trimmed = value.trim();
    return trimmed.endsWith('/') ? trimmed.substring(0, trimmed.length - 1) : trimmed;
  }

  set token(String? value) => _token = value;

  Future<Map<String, dynamic>> login({required String email, required String password}) async {
    final data = await post('/auth/login', body: {'email': email, 'password': password}, authenticated: false);
    final token = data['token']?.toString();
    if (token == null || token.isEmpty) {
      throw ApiException('Token absent dans la reponse du serveur');
    }
    _token = token;
    return data;
  }

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);

  Future<Map<String, dynamic>> post(String path, {Object? body, bool authenticated = true}) {
    return _send('POST', path, body: body, authenticated: authenticated);
  }

  Future<Map<String, dynamic>> patch(String path, {Object? body}) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> put(String path, {Object? body}) => _send('PUT', path, body: body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (authenticated && _token != null) headers['Authorization'] = 'Bearer $_token';

    final encodedBody = body == null ? null : jsonEncode(body);
    final response = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'POST' => await http.post(uri, headers: headers, body: encodedBody),
      'PATCH' => await http.patch(uri, headers: headers, body: encodedBody),
      'PUT' => await http.put(uri, headers: headers, body: encodedBody),
      _ => throw ApiException('Methode HTTP inconnue')
    };

    if (response.statusCode == 204) return <String, dynamic>{};

    final payload = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw ApiException(payload['message']?.toString() ?? 'Erreur serveur', statusCode: response.statusCode);
    }
    return payload;
  }
}