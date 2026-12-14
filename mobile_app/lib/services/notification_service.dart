import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

class NotificationService {
  static const String baseUrl = 'http://10.215.81.245:5000';

  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Please log in to view notifications.');
    }

    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Retrieve notifications.
  static Future<List<dynamic>> getNotifications() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/notifications'),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200 && data['success'] == true) {
      return data['notifications'] ?? [];
    }

    throw Exception(data['message'] ?? 'Unable to load notifications.');
  }

  // Retrieve unread notification count.
  static Future<int> getUnreadCount() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/notifications/unread-count'),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200 && data['success'] == true) {
      return data['unread_count'] ?? 0;
    }

    throw Exception(data['message'] ?? 'Unable to load unread count.');
  }

  // Mark one notification as read.
  static Future<void> markAsRead(int notificationId) async {
    final response = await http.put(
      Uri.parse('$baseUrl/api/notifications/$notificationId/read'),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data['success'] != true) {
      throw Exception(data['message'] ?? 'Unable to update notification.');
    }
  }

  // Mark all notifications as read.
  static Future<void> markAllAsRead() async {
    final response = await http.put(
      Uri.parse('$baseUrl/api/notifications/read-all'),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data['success'] != true) {
      throw Exception(data['message'] ?? 'Unable to update notifications.');
    }
  }
}
