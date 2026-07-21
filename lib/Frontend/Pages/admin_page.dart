import 'dart:math';
import 'package:flutter/material.dart';
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';
import 'package:expense_manager_app/Backend/Models/money_transaction.dart';
import 'package:expense_manager_app/Backend/Models/notification_model.dart';
import 'package:expense_manager_app/Backend/Models/transaction_type.dart';
import 'package:expense_manager_app/Backend/Models/user_role.dart';
import 'package:expense_manager_app/Backend/auth_service.dart';
import 'package:expense_manager_app/Backend/transaction_service.dart';
import 'package:expense_manager_app/Backend/notification_service.dart';
import 'package:expense_manager_app/Frontend/theme/app_theme.dart';
import 'package:expense_manager_app/Frontend/Widgets/formatters.dart';

// ==========================================
// WIDGET CHÍNH
// ==========================================
class AdminPage extends StatefulWidget {
  final AppUser currentUser;
  final AuthService authService;
  final TransactionService transactionService;
  final VoidCallback onLogout;

  const AdminPage({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.transactionService,
    required this.onLogout,
  });

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> with SingleTickerProviderStateMixin {
  int _selectedTab = 0;
  bool isLoading = true;

  // Dữ liệu Dashboard
  int totalUsers = 0;
  double totalIncome = 0;
  double totalExpense = 0;
  int totalTxCount = 0;

  // Dữ liệu Users
  List<AppUser> allUsers = [];

  // Dữ liệu Transactions
  List<Map<String, dynamic>> allTransactions = [];
  String txSearchQuery = '';
  String txTypeFilter = '';

  // Dữ liệu gửi cảnh báo
  final notifService = NotificationService();
  String? selectedAlertUser;
  bool sendToAll = false;
  final alertTitleCtrl = TextEditingController();
  final alertMessageCtrl = TextEditingController();
  bool isSendingAlert = false;

  AppPalette get palette => paletteFromTheme(widget.currentUser.gender);

  final List<_TabItem> tabs = const [
    _TabItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    _TabItem(icon: Icons.people_alt_rounded, label: 'Người dùng'),
    _TabItem(icon: Icons.receipt_long_rounded, label: 'Chi tiêu'),
    _TabItem(icon: Icons.notifications_active_rounded, label: 'Cảnh báo'),
  ];

  @override
  void initState() {
    super.initState();
    loadAdminData();
  }

  @override
  void dispose() {
    alertTitleCtrl.dispose();
    alertMessageCtrl.dispose();
    super.dispose();
  }

  // ==========================================
  // LOAD DỮ LIỆU
  // ==========================================
  Future<void> loadAdminData() async {
    setState(() => isLoading = true);

    await widget.authService.getAllUserData();
    allUsers = widget.authService.users;
    totalUsers = allUsers.where((u) => u.role != UserRole.admin).length;

    double income = 0;
    double expense = 0;
    final List<Map<String, dynamic>> txs = [];

    for (final user in allUsers) {
      final userTxs = await widget.transactionService.loadTransactions(user.username);
      for (final tx in userTxs) {
        if (tx.type == TransactionType.income) {
          income += tx.amount;
        } else {
          expense += tx.amount;
        }
        txs.add({
          'username': user.username,
          'email': user.email,
          'tx': tx,
        });
      }
    }

    txs.sort((a, b) => (b['tx'] as MoneyTransaction).date.compareTo((a['tx'] as MoneyTransaction).date));

    if (!mounted) return;
    setState(() {
      totalIncome = income;
      totalExpense = expense;
      totalTxCount = txs.length;
      allTransactions = txs;
      isLoading = false;
    });
  }

  // ==========================================
  // USER MANAGEMENT
  // ==========================================
  Future<void> deleteUser(String username) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xác nhận xóa'),
        content: Text('Bạn có chắc muốn xóa "$username" và toàn bộ giao dịch của họ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.authService.deleteUser(username);
      await loadAdminData();
    }
  }

  Future<void> resetPassword(String username) async {
    final ctrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Đặt lại mật khẩu\n$username'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Mật khẩu mới', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (confirm == true && ctrl.text.isNotEmpty) {
      await widget.authService.resetPassword(username, ctrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Đã đặt lại mật khẩu thành công!')),
      );
    }
  }

  // ==========================================
  // GỬI CẢNH BÁO
  // ==========================================
  Future<void> sendAlert() async {
    final title = alertTitleCtrl.text.trim();
    final message = alertMessageCtrl.text.trim();

    if (title.isEmpty || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập đủ tiêu đề và nội dung')),
      );
      return;
    }

    if (!sendToAll && (selectedAlertUser == null || selectedAlertUser!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn người nhận')),
      );
      return;
    }

    setState(() => isSendingAlert = true);

    final now = DateTime.now();
    final fromAdmin = widget.currentUser.username;

    final targets = sendToAll
        ? allUsers.where((u) => u.role != UserRole.admin).map((u) => u.username).toList()
        : [selectedAlertUser!];

    for (final toUser in targets) {
      final notif = AppNotification(
        id: '${now.millisecondsSinceEpoch}_${Random().nextInt(9999)}',
        fromAdmin: fromAdmin,
        toUsername: toUser,
        title: title,
        message: message,
        createdAt: now,
      );
      await notifService.sendNotification(notif);
    }

    if (!mounted) return;
    setState(() => isSendingAlert = false);
    alertTitleCtrl.clear();
    alertMessageCtrl.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(sendToAll
            ? '✅ Đã gửi cảnh báo tới ${targets.length} người dùng!'
            : '✅ Đã gửi cảnh báo tới "$selectedAlertUser"!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // ==========================================
  // BUILD
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Scaffold(
      backgroundColor: p.background,
      body: Column(
        children: [
          _buildHeader(p),
          _buildTabBar(p),
          Expanded(
            child: isLoading
                ? Center(child: CircularProgressIndicator(color: p.primary))
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _buildTabContent(p),
                  ),
          ),
        ],
      ),
    );
  }

  // ---- Header ----
  Widget _buildHeader(AppPalette p) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [p.primary, p.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bảng điều khiển',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text('ADMIN PANEL',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                onPressed: loadAdminData,
                tooltip: 'Làm mới',
              ),
              IconButton(
                icon: const Icon(Icons.logout_rounded, color: Colors.white),
                onPressed: widget.onLogout,
                tooltip: 'Đăng xuất',
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Tab Bar ----
  Widget _buildTabBar(AppPalette p) {
    return Container(
      color: p.surface,
      child: Row(
        children: List.generate(tabs.length, (index) {
          final isSelected = _selectedTab == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedTab = index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isSelected ? p.primary : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tabs[index].icon,
                      color: isSelected ? p.primary : p.mutedTextColor,
                      size: 20,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tabs[index].label,
                      style: TextStyle(
                        color: isSelected ? p.primary : p.mutedTextColor,
                        fontSize: 10,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTabContent(AppPalette p) {
    switch (_selectedTab) {
      case 0:
        return _buildDashboard(p);
      case 1:
        return _buildUsersTab(p);
      case 2:
        return _buildTransactionsTab(p);
      case 3:
        return _buildAlertsTab(p);
      default:
        return _buildDashboard(p);
    }
  }

  // ==========================================
  // TAB 0: DASHBOARD
  // ==========================================
  Widget _buildDashboard(AppPalette p) {
    return SingleChildScrollView(
      key: const ValueKey('dashboard'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stats Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.6,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              _statCard(p, icon: Icons.people_alt_rounded, iconColor: Colors.blue,
                  label: 'Người dùng', value: totalUsers.toString()),
              _statCard(p, icon: Icons.trending_up_rounded, iconColor: p.incomeColor,
                  label: 'Tổng thu', value: formatMoney(totalIncome)),
              _statCard(p, icon: Icons.trending_down_rounded, iconColor: p.expenseColor,
                  label: 'Tổng chi', value: formatMoney(totalExpense)),
              _statCard(p, icon: Icons.account_balance_wallet_rounded, iconColor: Colors.orange,
                  label: 'Số dư', value: formatMoney(totalIncome - totalExpense)),
            ],
          ),
          const SizedBox(height: 16),
          // Recent Transactions
          Text('Giao dịch gần đây', style: TextStyle(color: p.textColor, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (allTransactions.isEmpty)
            _emptyState(p, 'Chưa có giao dịch nào trong hệ thống')
          else
            ...allTransactions.take(10).map((entry) {
              final MoneyTransaction tx = entry['tx'];
              final String username = entry['username'];
              return _txCard(p, tx: tx, username: username);
            }),
        ],
      ),
    );
  }

  Widget _statCard(AppPalette p, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: iconColor.withValues(alpha: 0.15),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: p.mutedTextColor, fontSize: 11)),
              const SizedBox(height: 2),
              FittedBox(child: Text(value, style: TextStyle(color: p.textColor, fontSize: 16, fontWeight: FontWeight.bold))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _txCard(AppPalette p, {required MoneyTransaction tx, required String username}) {
    final isIncome = tx.type == TransactionType.income;
    final color = isIncome ? p.incomeColor : p.expenseColor;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.title, style: TextStyle(color: p.textColor, fontWeight: FontWeight.w600, fontSize: 14), overflow: TextOverflow.ellipsis),
                Text('@$username • ${tx.category} • ${formatDate(tx.date)}',
                    style: TextStyle(color: p.mutedTextColor, fontSize: 11)),
              ],
            ),
          ),
          Text('${isIncome ? '+' : '-'}${formatMoney(tx.amount)}',
              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 1: USERS
  // ==========================================
  Widget _buildUsersTab(AppPalette p) {
    final users = allUsers.where((u) => u.username != widget.currentUser.username).toList();
    return ListView(
      key: const ValueKey('users'),
      padding: const EdgeInsets.all(16),
      children: [
        Text('Quản lý người dùng (${users.length})',
            style: TextStyle(color: p.textColor, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        if (users.isEmpty)
          _emptyState(p, 'Chưa có người dùng nào đăng ký')
        else
          ...users.map((user) => _userCard(p, user)),
      ],
    );
  }

  Widget _userCard(AppPalette p, AppUser user) {
    final isFemale = user.gender.isFemale;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6)],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: isFemale ? Colors.pink[50] : Colors.indigo[50],
          child: Icon(
            isFemale ? Icons.female_rounded : Icons.male_rounded,
            color: isFemale ? Colors.pink[600] : Colors.indigo[600],
          ),
        ),
        title: Row(
          children: [
            Text(user.username, style: TextStyle(color: p.textColor, fontWeight: FontWeight.bold)),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: user.role == UserRole.admin
                    ? Colors.purple.withValues(alpha: 0.15)
                    : Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                user.role == UserRole.admin ? 'Admin' : 'User',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: user.role == UserRole.admin ? Colors.purple : Colors.amber[800],
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(user.email.isNotEmpty ? user.email : 'Chưa có email',
                style: TextStyle(color: p.mutedTextColor, fontSize: 12)),
            Text(user.phone.isNotEmpty ? user.phone : 'Chưa có SĐT',
                style: TextStyle(color: p.mutedTextColor, fontSize: 12)),
          ],
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.lock_reset_rounded, color: Colors.orange),
              onPressed: () => resetPassword(user.username),
              tooltip: 'Đặt lại mật khẩu',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
              onPressed: () => deleteUser(user.username),
              tooltip: 'Xóa người dùng',
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 2: TRANSACTIONS
  // ==========================================
  Widget _buildTransactionsTab(AppPalette p) {
    var filtered = allTransactions.where((entry) {
      final MoneyTransaction tx = entry['tx'];
      final String username = entry['username'];

      final matchSearch = txSearchQuery.isEmpty ||
          username.toLowerCase().contains(txSearchQuery.toLowerCase()) ||
          tx.title.toLowerCase().contains(txSearchQuery.toLowerCase()) ||
          tx.category.toLowerCase().contains(txSearchQuery.toLowerCase());

      final matchType = txTypeFilter.isEmpty ||
          tx.type.name == txTypeFilter;

      return matchSearch && matchType;
    }).toList();

    return Column(
      key: const ValueKey('transactions'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: [
              // Tìm kiếm
              TextField(
                style: TextStyle(color: p.textColor),
                decoration: InputDecoration(
                  hintText: 'Tìm người dùng, tên, danh mục...',
                  hintStyle: TextStyle(color: p.mutedTextColor),
                  prefixIcon: Icon(Icons.search_rounded, color: p.mutedTextColor),
                  filled: true,
                  fillColor: p.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
                onChanged: (v) => setState(() => txSearchQuery = v),
              ),
              const SizedBox(height: 10),
              // Filter loại
              Row(
                children: [
                  _filterChip(p, label: 'Tất cả', value: '', current: txTypeFilter),
                  const SizedBox(width: 8),
                  _filterChip(p, label: 'Khoản thu', value: 'income', current: txTypeFilter, color: p.incomeColor),
                  const SizedBox(width: 8),
                  _filterChip(p, label: 'Khoản chi', value: 'expense', current: txTypeFilter, color: p.expenseColor),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${filtered.length} giao dịch',
                style: TextStyle(color: p.mutedTextColor, fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _emptyState(p, 'Không có giao dịch nào phù hợp')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final MoneyTransaction tx = filtered[i]['tx'];
                    final String username = filtered[i]['username'];
                    return _txCard(p, tx: tx, username: username);
                  },
                ),
        ),
      ],
    );
  }

  Widget _filterChip(AppPalette p, {required String label, required String value, required String current, Color? color}) {
    final selected = current == value;
    return GestureDetector(
      onTap: () => setState(() => txTypeFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? (color ?? p.primary).withValues(alpha: 0.15) : p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? (color ?? p.primary) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? (color ?? p.primary) : p.mutedTextColor,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // TAB 3: GỬI CẢNH BÁO
  // ==========================================
  Widget _buildAlertsTab(AppPalette p) {
    final normalUsers = allUsers.where((u) => u.role != UserRole.admin).toList();

    return SingleChildScrollView(
      key: const ValueKey('alerts'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Gửi cảnh báo', style: TextStyle(color: p.textColor, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('Gửi thông báo tới người dùng bất kỳ trong hệ thống',
              style: TextStyle(color: p.mutedTextColor, fontSize: 13)),
          const SizedBox(height: 20),

          // Gửi tất cả toggle
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Icon(Icons.group_rounded, color: p.primary, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text('Gửi cho tất cả người dùng', style: TextStyle(color: p.textColor))),
                Switch(
                  value: sendToAll,
                  onChanged: (v) => setState(() {
                    sendToAll = v;
                    if (v) selectedAlertUser = null;
                  }),
                  activeThumbColor: p.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Chọn người nhận cụ thể
          if (!sendToAll) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  hint: Text('Chọn người nhận...', style: TextStyle(color: p.mutedTextColor)),
                  value: selectedAlertUser,
                  dropdownColor: p.surface,
                  style: TextStyle(color: p.textColor),
                  items: normalUsers
                      .map((u) => DropdownMenuItem(
                            value: u.username,
                            child: Row(
                              children: [
                                Icon(u.gender.isFemale ? Icons.female : Icons.male,
                                    size: 16, color: p.mutedTextColor),
                                const SizedBox(width: 8),
                                Text(u.username),
                                if (u.email.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Text('(${u.email})', style: TextStyle(color: p.mutedTextColor, fontSize: 12)),
                                ],
                              ],
                            ),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => selectedAlertUser = v),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Tiêu đề
          TextField(
            controller: alertTitleCtrl,
            style: TextStyle(color: p.textColor),
            decoration: InputDecoration(
              labelText: 'Tiêu đề cảnh báo',
              hintText: 'Ví dụ: Vượt hạn mức chi tiêu',
              filled: true,
              fillColor: p.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              labelStyle: TextStyle(color: p.mutedTextColor),
            ),
          ),
          const SizedBox(height: 12),

          // Nội dung
          TextField(
            controller: alertMessageCtrl,
            style: TextStyle(color: p.textColor),
            maxLines: 5,
            decoration: InputDecoration(
              labelText: 'Nội dung cảnh báo',
              hintText: 'Nhập nội dung tin nhắn...',
              alignLabelWithHint: true,
              filled: true,
              fillColor: p.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              labelStyle: TextStyle(color: p.mutedTextColor),
            ),
          ),
          const SizedBox(height: 20),

          // Nút gửi
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: isSendingAlert ? null : sendAlert,
              icon: isSendingAlert
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.send_rounded),
              label: Text(isSendingAlert ? 'Đang gửi...' : 'Gửi cảnh báo ngay'),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // HELPER WIDGETS
  // ==========================================
  Widget _emptyState(AppPalette p, String message) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.inbox_rounded, size: 64, color: p.mutedTextColor.withValues(alpha: 0.4)),
            const SizedBox(height: 12),
            Text(message, style: TextStyle(color: p.mutedTextColor), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// DATA CLASS
// ==========================================
class _TabItem {
  final IconData icon;
  final String label;
  const _TabItem({required this.icon, required this.label});
}
