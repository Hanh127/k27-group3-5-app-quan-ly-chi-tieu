import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_manager_app/Backend/Models/notification_model.dart';

class NotificationService {
  static const String _notifKey = 'expense_app_notifications';

  Future<List<AppNotification>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notifKey);
    if (raw == null) return [];
    final List<dynamic> decoded = jsonDecode(raw);
    return decoded.map((e) => AppNotification.fromJson(e)).toList();
  }

  Future<List<AppNotification>> getForUser(String username) async {
    final all = await getAll();
    return all.where((n) => n.toUsername == username).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<int> unreadCount(String username) async {
    final list = await getForUser(username);
    return list.where((n) => !n.isRead).length;
  }

  Future<void> sendNotification(AppNotification notification) async {
    final all = await getAll();
    all.insert(0, notification);
    await _save(all);
  }

  Future<void> markAsRead(String id) async {
    final all = await getAll();
    for (final n in all) {
      if (n.id == id) n.isRead = true;
    }
    await _save(all);
  }

  Future<void> markAllReadForUser(String username) async {
    final all = await getAll();
    for (final n in all) {
      if (n.toUsername == username) n.isRead = true;
    }
    await _save(all);
  }

  Future<void> deleteNotification(String id) async {
    final all = await getAll();
    all.removeWhere((n) => n.id == id);
    await _save(all);
  }

  Future<void> _save(List<AppNotification> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notifKey, jsonEncode(list.map((n) => n.toJson()).toList()));
  }
}
