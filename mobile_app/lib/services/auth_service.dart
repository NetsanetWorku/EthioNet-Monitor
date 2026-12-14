import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthService {
  static const String baseUrl = 'http://10.215.81.245:5000';

  static const FlutterSecureStorage storage = FlutterSecureStorage();

  // Get the saved authentication token.
  static Future<String?> getToken() async {
    return await storage.read(key: 'auth_token');
  }

  // Register a new mobile user.
  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': fullName,
        'email': email,
        'password': password,
      }),
    );

    return await _handleAuthResponse(response);
  }

  // Log in an existing mobile user.
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    return await _handleAuthResponse(response);
  }

  // Process registration and login responses.
  static Future<Map<String, dynamic>> _handleAuthResponse(
    http.Response response,
  ) async {
    final Map<String, dynamic> data = jsonDecode(response.body);

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        data['success'] == true) {
      final String? token = data['token'];

      if (token == null || token.isEmpty) {
        throw Exception('Authentication token was not returned.');
      }

      await storage.write(key: 'auth_token', value: token);

      return data;
    }

    throw Exception(data['message'] ?? 'Authentication failed.');
  }

  // Retrieve the logged-in user's profile.
  static Future<Map<String, dynamic>> getProfile() async {
    final token = await getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Please log in first.');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/api/profile'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final Map<String, dynamic> data = jsonDecode(response.body);

    if (response.statusCode == 200 && data['success'] == true) {
      return data['user'];
    }

    if (response.statusCode == 401) {
      await logout();
    }

    throw Exception(data['message'] ?? 'Unable to retrieve profile.');
  }

  // Log out and remove the saved token.
  static Future<void> logout() async {
    await storage.delete(key: 'auth_token');
  }
}
