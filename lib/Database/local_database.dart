import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/money_transaction.dart';

class LocalDatabase {
  static const String currentUserStorageKey = 'expense_app_current_user';
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'expense_app.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        username TEXT PRIMARY KEY,
        password TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        gender TEXT,
        role TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        username TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        color TEXT,
        FOREIGN KEY (username) REFERENCES users (username) ON DELETE CASCADE
      )
    ''');
  }

  // --- User Operations ---

  Future<List<AppUser>> getUsers() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = prefs.getString('web_users');
      if (usersJson == null) return [];
      final List<dynamic> decoded = jsonDecode(usersJson);
      return decoded.map((json) => AppUser.fromJson(json)).toList();
    }
    final db = await database;
    final result = await db.query('users');
    return result.map((json) => AppUser.fromJson(json)).toList();
  }

  Future<void> saveUsers(List<AppUser> users) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = jsonEncode(users.map((u) => u.toJson()).toList());
      await prefs.setString('web_users', usersJson);
      return;
    }
    final db = await database;
    final batch = db.batch();
    for (var user in users) {
      batch.insert(
        'users',
        user.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> saveUser(AppUser user) async {
    if (kIsWeb) {
      final users = await getUsers();
      final index = users.indexWhere((u) => u.username == user.username);
      if (index != -1) {
        users[index] = user;
      } else {
        users.add(user);
      }
      await saveUsers(users);
      return;
    }
    final db = await database;
    await db.insert(
      'users',
      user.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteUser(String username) async {
    if (kIsWeb) {
      final users = await getUsers();
      users.removeWhere((u) => u.username == username);
      await saveUsers(users);

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('web_transactions_$username');
      return;
    }
    final db = await database;
    await db.delete('users', where: 'username = ?', whereArgs: [username]);
    // Cascade delete transactions if configured, or manual delete
    await db.delete('transactions', where: 'username = ?', whereArgs: [username]);
  }

  // --- Session Operations (SharedPrefs) ---

  Future<String?> getCurrentUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(currentUserStorageKey);
  }

  Future<void> saveCurrentUsername(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(currentUserStorageKey, username);
  }

  Future<void> clearCurrentUsername() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(currentUserStorageKey);
  }

  // --- Transaction Operations ---

  Future<List<MoneyTransaction>> getTransactions(String username) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final txJson = prefs.getString('web_transactions_$username');
      if (txJson == null) return [];
      final List<dynamic> decoded = jsonDecode(txJson);
      final list = decoded.map((json) => MoneyTransaction.fromJson(json)).toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    }
    final db = await database;
    final result = await db.query(
      'transactions',
      where: 'username = ?',
      whereArgs: [username],
      orderBy: 'date DESC',
    );
    return result.map((json) => MoneyTransaction.fromJson(json)).toList();
  }

  Future<void> saveTransactions(
    String username,
    List<MoneyTransaction> transactions,
  ) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final txJson = jsonEncode(transactions.map((tx) => tx.toJson()).toList());
      await prefs.setString('web_transactions_$username', txJson);
      return;
    }
    final db = await database;
    final batch = db.batch();
    // In SQLite we usually don't replace the whole list like this, 
    // but for compatibility with current service logic, we'll keep it simple.
    // However, a better way is to delete and insert or use a more refined sync.
    await db.delete('transactions', where: 'username = ?', whereArgs: [username]);
    
    for (var tx in transactions) {
      final txJson = tx.toJson();
      txJson['username'] = username; // Add the foreign key
      batch.insert('transactions', txJson);
    }
    await batch.commit(noResult: true);
  }

  Future<void> insertTransaction(String username, MoneyTransaction tx) async {
    if (kIsWeb) {
      final transactions = await getTransactions(username);
      final index = transactions.indexWhere((t) => t.id == tx.id);
      if (index != -1) {
        transactions[index] = tx;
      } else {
        transactions.insert(0, tx); // insert at beginning
      }
      await saveTransactions(username, transactions);
      return;
    }
    final db = await database;
    final txJson = tx.toJson();
    txJson['username'] = username;
    await db.insert('transactions', txJson, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
