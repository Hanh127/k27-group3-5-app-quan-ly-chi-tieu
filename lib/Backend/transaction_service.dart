import 'package:expense_manager_app/Database/local_database.dart';
import 'package:expense_manager_app/Backend/api_service.dart';
import 'package:expense_manager_app/Backend/Models/money_transaction.dart';
import 'package:expense_manager_app/Backend/Models/transaction_type.dart';

class TransactionService {
  final LocalDatabase database;
  final ApiService apiService = ApiService();

  TransactionService(this.database);

  Future<List<MoneyTransaction>> loadTransactions(String username) async {
    // 1. Đồng bộ giao dịch từ MySQL Server về
    final serverTxs = await apiService.getTransactionsFromServer(username);
    if (serverTxs.isNotEmpty) {
      // Lưu lại cache local
      await database.saveTransactions(username, serverTxs);
      return serverTxs;
    }
    
    // 2. Fallback lấy offline nếu server lỗi hoặc trống
    return database.getTransactions(username);
  }

  Future<void> saveTransactions(
    String username,
    List<MoneyTransaction> transactions,
  ) async {
    // 1. Lưu offline local trước để mượt mà
    await database.saveTransactions(username, transactions);

    // 2. Đồng bộ đè lên MySQL Server
    await apiService.syncTransactionsToServer(username, transactions);
  }

  /// Cập nhật một giao dịch (tìm theo id, thay thế)
  Future<void> updateTransaction(
    String username,
    List<MoneyTransaction> currentList,
    MoneyTransaction updated,
  ) async {
    final newList = currentList.map((t) => t.id == updated.id ? updated : t).toList();
    await saveTransactions(username, newList);
  }

  /// Xóa giao dịch theo id
  Future<List<MoneyTransaction>> deleteTransactionById(
    String username,
    List<MoneyTransaction> currentList,
    String id,
  ) async {
    final newList = currentList.where((t) => t.id != id).toList();
    await saveTransactions(username, newList);
    return newList;
  }

  List<MoneyTransaction> filterByCategory(
    List<MoneyTransaction> transactions,
    String category,
  ) {
    if (category == 'Tất cả') return transactions;
    return transactions.where((item) => item.category == category).toList();
  }

  double totalIncome(List<MoneyTransaction> transactions) {
    return transactions
        .where((item) => item.type == TransactionType.income)
        .fold(0, (sum, item) => sum + item.amount);
  }

  double totalExpense(List<MoneyTransaction> transactions) {
    return transactions
        .where((item) => item.type == TransactionType.expense)
        .fold(0, (sum, item) => sum + item.amount);
  }

  double balance(List<MoneyTransaction> transactions) {
    return totalIncome(transactions) - totalExpense(transactions);
  }
}
