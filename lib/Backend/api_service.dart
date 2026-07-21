import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/money_transaction.dart';

class ApiService {
  // Đường dẫn API local Django REST Framework
  final String baseUrl = 'http://127.0.0.1:8000/api';

  // --- API gọi GET ---
  Future<dynamic> get(String endpoint) async {
    try {
      final formattedEndpoint = _formatEndpoint(endpoint);
      final response = await http.get(Uri.parse('$baseUrl$formattedEndpoint'));
      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi GET $endpoint: $e');
    }
  }

  // --- API gọi POST ---
  Future<dynamic> post(String endpoint, Map<String, dynamic> body) async {
    try {
      final formattedEndpoint = _formatEndpoint(endpoint);
      final response = await http.post(
        Uri.parse('$baseUrl$formattedEndpoint'),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode(body),
      );
      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi POST $endpoint: $e');
    }
  }

  // --- API gọi DELETE ---
  Future<dynamic> delete(String endpoint) async {
    try {
      final formattedEndpoint = _formatEndpoint(endpoint);
      final response = await http.delete(Uri.parse('$baseUrl$formattedEndpoint'));
      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi DELETE $endpoint: $e');
    }
  }

  String _formatEndpoint(String endpoint) {
    if (!endpoint.startsWith('/')) {
      endpoint = '/$endpoint';
    }
    if (!endpoint.endsWith('/')) {
      endpoint = '$endpoint/';
    }
    return endpoint;
  }

  // --- Xác thực & Người dùng ---
  Future<AppUser?> getUser(String username) async {
    try {
      final data = await get('/users/${Uri.encodeComponent(username)}');
      if (data == null || data['error'] != null) return null;
      return AppUser.fromJson(data);
    } catch (e) {
      return null;
    }
  }

  Future<bool> saveUserOnServer(AppUser user) async {
    try {
      final body = user.toJson();
      final res = await post('/users', body);
      return res['success'] == true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteUserOnServer(String username) async {
    try {
      final res = await delete('/users/${Uri.encodeComponent(username)}');
      return res['success'] == true;
    } catch (e) {
      return false;
    }
  }

  // --- Giao dịch (Transactions) ---
  Future<List<MoneyTransaction>> getTransactionsFromServer(String username) async {
    try {
      final data = await get('/transactions/${Uri.encodeComponent(username)}');
      if (data is List) {
        return data.map((json) => MoneyTransaction.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<bool> syncTransactionsToServer(String username, List<MoneyTransaction> list) async {
    try {
      final txListJson = list.map((tx) {
        return {
          'id': tx.id,
          'title': tx.title,
          'amount': tx.amount,
          'category': tx.category,
          'date': tx.date.toIso8601String(),
          'type': tx.type.name,
          'color': tx.color,
        };
      }).toList();

      final body = {
        'username': username,
        'transactions': txListJson,
      };

      final res = await post('/transactions', body);
      return res['success'] == true;
    } catch (e) {
      return false;
    }
  }

  // --- Xử lý phản hồi từ Server ---
  dynamic _handleResponse(http.Response response) {
    final bodyStr = utf8.decode(response.bodyBytes);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (bodyStr.trim().isEmpty) return null;
      return jsonDecode(bodyStr);
    } else {
      try {
        final errJson = jsonDecode(bodyStr);
        return errJson;
      } catch (_) {
        throw Exception('HTTP Error: ${response.statusCode} - $bodyStr');
      }
    }
  }
}
