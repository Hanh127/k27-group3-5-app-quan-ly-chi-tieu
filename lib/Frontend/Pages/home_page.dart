import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/money_transaction.dart';
import 'package:expense_manager_app/Backend/Models/transaction_type.dart';
import 'package:expense_manager_app/Backend/transaction_service.dart';
import 'package:expense_manager_app/Frontend/theme/app_theme.dart';
import 'package:expense_manager_app/Frontend/Widgets/formatters.dart';
import 'dart:typed_data';

class HomePage extends StatefulWidget {
  final AppUser currentUser;
  final TransactionService transactionService;
  final ValueChanged<AppUiTheme> onGenderChanged;
  final Future<String?> Function(AppUser) onUpdateUser;
  final VoidCallback onLogout;

  const HomePage({
    super.key,
    required this.currentUser,
    required this.transactionService,
    required this.onGenderChanged,
    required this.onUpdateUser,
    required this.onLogout,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<String> categories = const [
    'Tất cả',
    'Ăn uống',
    'Di chuyển',
    'Học tập',
    'Mua sắm',
    'Giải trí',
    'Lương',
    'Khác',
  ];

  // Danh mục cho khoản thu (chỉ Lương và Khác)
  final List<String> incomeCategories = const ['Lương', 'Khác'];

  static const List<Color> _transactionColors = [
    Colors.red, Colors.pink, Colors.purple, Colors.deepPurple,
    Colors.indigo, Colors.blue, Colors.lightBlue, Colors.cyan,
    Colors.teal, Colors.green, Colors.lightGreen, Colors.lime,
    Colors.yellow, Colors.amber, Colors.orange, Colors.deepOrange,
    Colors.brown, Colors.grey, Colors.blueGrey,
  ];

  String? _colorToHex(Color? color) {
    if (color == null) return null;
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';
  }

  Color? _hexToColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    String formattedHex = hex;
    if (formattedHex.startsWith('#')) formattedHex = formattedHex.substring(1);
    if (formattedHex.length == 6) formattedHex = 'FF$formattedHex';
    return Color(int.tryParse(formattedHex, radix: 16) ?? 0xFF000000);
  }

  List<MoneyTransaction> transactions = [];
  String selectedCategory = 'Tất cả';
  int _currentIndex = 0;
  TransactionType _reportType = TransactionType.expense;
  DateTime _selectedReportMonth = DateTime.now();

  // Avatar image bytes (null = dùng icon mặc định)
  Uint8List? _avatarImageBytes;

  AppPalette get palette => paletteFromTheme(widget.currentUser.gender);

  @override
  void initState() {
    super.initState();
    loadTransactions();
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUser.username != widget.currentUser.username) {
      loadTransactions();
    }
  }

  Future<void> loadTransactions() async {
    final loaded = await widget.transactionService.loadTransactions(
      widget.currentUser.username,
    );

    if (!mounted) return;
    setState(() => transactions = loaded);
  }

  Future<void> saveTransactions() async {
    await widget.transactionService.saveTransactions(
      widget.currentUser.username,
      transactions,
    );
  }

  List<MoneyTransaction> get filteredTransactions {
    return widget.transactionService.filterByCategory(
      transactions,
      selectedCategory,
    );
  }

  double get totalIncome {
    return widget.transactionService.totalIncome(transactions);
  }

  double get totalExpense {
    return widget.transactionService.totalExpense(transactions);
  }

  double get balance {
    return widget.transactionService.balance(transactions);
  }

  void addTransaction(MoneyTransaction transaction) {
    setState(() {
      transactions.insert(0, transaction);
    });
    saveTransactions();
  }

  void deleteTransaction(String id) {
    setState(() {
      transactions.removeWhere((item) => item.id == id);
    });
    saveTransactions();
  }

  Future<void> showAddTransactionSheet() async {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final customCategoryController = TextEditingController();
    String category = 'Ăn uống';
    TransactionType type = TransactionType.expense;
    String? selectedColorHex;
    final currentPalette = palette;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: currentPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 18,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
                        decoration: BoxDecoration(
                          color: currentPalette.mutedTextColor
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Thêm giao dịch',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: currentPalette.textColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<TransactionType>(
                      segments: const [
                        ButtonSegment(
                          value: TransactionType.expense,
                          label: Text('Khoản chi'),
                          icon: Icon(Icons.remove_circle_outline),
                        ),
                        ButtonSegment(
                          value: TransactionType.income,
                          label: Text('Khoản thu'),
                          icon: Icon(Icons.add_circle_outline),
                        ),
                      ],
                      selected: {type},
                      onSelectionChanged: (value) {
                        setModalState(() {
                          type = value.first;
                          // Income: mặc định Lương; Expense: mặc định Ăn uống
                          category = type == TransactionType.income
                              ? 'Lương'
                              : 'Ăn uống';
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      style: TextStyle(color: currentPalette.textColor),
                      decoration: const InputDecoration(
                        labelText: 'Tên giao dịch',
                        hintText: 'Ví dụ: Ăn sáng, tiền lương...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountController,
                      style: TextStyle(color: currentPalette.textColor),
                      keyboardType: TextInputType.number,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      decoration: const InputDecoration(
                        labelText: 'Số tiền',
                        hintText: 'Ví dụ: 50.000',
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Danh mục: nếu thu chỉ hiện Lương + Khác
                    DropdownButtonFormField<String>(
                      key: ValueKey(type),
                      initialValue: category,
                      dropdownColor: currentPalette.surface,
                      style: TextStyle(color: currentPalette.textColor),
                      decoration: const InputDecoration(labelText: 'Danh mục'),
                      items: (type == TransactionType.income
                              ? incomeCategories
                              : categories.where((item) => item != 'Tất cả' && item != 'Lương').toList())
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() => category = value);
                      },
                    ),
                    if (category == 'Khác') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: customCategoryController,
                        style: TextStyle(color: currentPalette.textColor),
                        decoration: const InputDecoration(
                          labelText: 'Tên danh mục khác',
                          hintText: 'Ví dụ: Sửa xe, Tiền thưởng...',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text('Màu đánh dấu (tuỳ chọn)', style: TextStyle(color: currentPalette.textColor, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _transactionColors.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                             final isSelected = selectedColorHex == null;
                             return GestureDetector(
                               onTap: () => setModalState(() => selectedColorHex = null),
                               child: Container(
                                 width: 40, height: 40, margin: const EdgeInsets.only(right: 12),
                                 decoration: BoxDecoration(
                                   color: currentPalette.surface,
                                   shape: BoxShape.circle,
                                   border: Border.all(color: isSelected ? currentPalette.primary : currentPalette.mutedTextColor.withValues(alpha: 0.2), width: isSelected ? 2 : 1),
                                 ),
                                 child: Center(child: Icon(Icons.format_color_reset, size: 20, color: currentPalette.mutedTextColor)),
                               ),
                             );
                          }
                          final color = _transactionColors[index - 1];
                          final hex = _colorToHex(color);
                          final isSelected = selectedColorHex == hex;
                          return GestureDetector(
                            onTap: () => setModalState(() => selectedColorHex = hex),
                            child: Container(
                              width: 40, height: 40, margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: isSelected ? Border.all(color: Colors.white, width: 2) : null,
                                boxShadow: isSelected ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4)] : null,
                              ),
                              child: isSelected ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: () {
                          final title = titleController.text.trim();
                          final amount = parseMoneyInput(
                            amountController.text.trim(),
                          );

                          if (title.isEmpty || amount == null || amount <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Vui lòng nhập tên và số tiền hợp lệ',
                                ),
                              ),
                            );
                            return;
                          }

                          final finalCategory = category == 'Khác' && customCategoryController.text.trim().isNotEmpty
                              ? customCategoryController.text.trim()
                              : category;

                          final transaction = MoneyTransaction(
                            id: DateTime.now()
                                .millisecondsSinceEpoch
                                .toString(),
                            title: title,
                            amount: amount,
                            category: finalCategory,
                            date: DateTime.now(),
                            type: type,
                            color: selectedColorHex,
                          );

                          addTransaction(transaction);
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.save),
                        label: const Text('Lưu giao dịch'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    amountController.dispose();
    customCategoryController.dispose();
  }

  Future<void> showEditTransactionSheet(MoneyTransaction item) async {
    final titleController = TextEditingController(text: item.title);
    final amountController = TextEditingController(text: item.amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.'));
    final isPresetCategory = (item.type == TransactionType.income ? incomeCategories : categories.where((c) => c != 'Tất cả' && c != 'Lương')).contains(item.category);
    String category = isPresetCategory ? item.category : 'Khác';
    final customCategoryController = TextEditingController(text: isPresetCategory ? '' : item.category);
    
    TransactionType type = item.type;
    String? selectedColorHex = item.color;
    final currentPalette = palette;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: currentPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 18,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
                        decoration: BoxDecoration(
                          color: currentPalette.mutedTextColor
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Sửa giao dịch',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: currentPalette.textColor,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () {
                            Navigator.pop(context);
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Xác nhận xóa'),
                                content: const Text('Bạn có chắc chắn muốn xóa giao dịch này?'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Hủy'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      deleteTransaction(item.id);
                                    },
                                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                                    child: const Text('Xóa'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<TransactionType>(
                      segments: const [
                        ButtonSegment(
                          value: TransactionType.expense,
                          label: Text('Khoản chi'),
                          icon: Icon(Icons.remove_circle_outline),
                        ),
                        ButtonSegment(
                          value: TransactionType.income,
                          label: Text('Khoản thu'),
                          icon: Icon(Icons.add_circle_outline),
                        ),
                      ],
                      selected: {type},
                      onSelectionChanged: (value) {
                        setModalState(() {
                          type = value.first;
                          category = type == TransactionType.income
                              ? 'Lương'
                              : 'Ăn uống';
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      style: TextStyle(color: currentPalette.textColor),
                      decoration: const InputDecoration(
                        labelText: 'Tên giao dịch',
                        hintText: 'Ví dụ: Ăn sáng, tiền lương...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountController,
                      style: TextStyle(color: currentPalette.textColor),
                      keyboardType: TextInputType.number,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      decoration: const InputDecoration(
                        labelText: 'Số tiền',
                        hintText: 'Ví dụ: 50.000',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: ValueKey(type),
                      initialValue: category,
                      dropdownColor: currentPalette.surface,
                      style: TextStyle(color: currentPalette.textColor),
                      decoration: const InputDecoration(labelText: 'Danh mục'),
                      items: (type == TransactionType.income
                              ? incomeCategories
                              : categories.where((item) => item != 'Tất cả' && item != 'Lương').toList())
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() => category = value);
                      },
                    ),
                    if (category == 'Khác') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: customCategoryController,
                        style: TextStyle(color: currentPalette.textColor),
                        decoration: const InputDecoration(
                          labelText: 'Tên danh mục khác',
                          hintText: 'Ví dụ: Sửa xe, Tiền thưởng...',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text('Màu đánh dấu (tuỳ chọn)', style: TextStyle(color: currentPalette.textColor, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _transactionColors.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                             final isSelected = selectedColorHex == null;
                             return GestureDetector(
                               onTap: () => setModalState(() => selectedColorHex = null),
                               child: Container(
                                 width: 40, height: 40, margin: const EdgeInsets.only(right: 12),
                                 decoration: BoxDecoration(
                                   color: currentPalette.surface,
                                   shape: BoxShape.circle,
                                   border: Border.all(color: isSelected ? currentPalette.primary : currentPalette.mutedTextColor.withValues(alpha: 0.2), width: isSelected ? 2 : 1),
                                 ),
                                 child: Center(child: Icon(Icons.format_color_reset, size: 20, color: currentPalette.mutedTextColor)),
                               ),
                             );
                          }
                          final color = _transactionColors[index - 1];
                          final hex = _colorToHex(color);
                          final isSelected = selectedColorHex == hex;
                          return GestureDetector(
                            onTap: () => setModalState(() => selectedColorHex = hex),
                            child: Container(
                              width: 40, height: 40, margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: isSelected ? Border.all(color: Colors.white, width: 2) : null,
                                boxShadow: isSelected ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4)] : null,
                              ),
                              child: isSelected ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: () {
                          final title = titleController.text.trim();
                          final amount = parseMoneyInput(
                            amountController.text.trim(),
                          );

                          if (title.isEmpty || amount == null || amount <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Vui lòng nhập tên và số tiền hợp lệ',
                                ),
                              ),
                            );
                            return;
                          }

                          final finalCategory = category == 'Khác' && customCategoryController.text.trim().isNotEmpty
                              ? customCategoryController.text.trim()
                              : category;

                          final updatedTransaction = MoneyTransaction(
                            id: item.id,
                            title: title,
                            amount: amount,
                            category: finalCategory,
                            date: item.date,
                            type: type,
                            color: selectedColorHex,
                          );

                          setState(() {
                            final index = transactions.indexWhere((t) => t.id == item.id);
                            if (index != -1) {
                              transactions[index] = updatedTransaction;
                            }
                          });
                          saveTransactions();
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.save),
                        label: const Text('Lưu thay đổi'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    amountController.dispose();
    customCategoryController.dispose();
  }

  Widget buildThemeSelector(AppPalette palette) {
    final gender = widget.currentUser.gender;
    final isFemale = gender.isFemale;
    final isDark = gender.isDark;

    return Card(
      color: palette.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isFemale ? Icons.female : Icons.male,
                  color: palette.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  isFemale ? 'Nữ - ${isDark ? "Tối" : "Sáng"}' : 'Nam - ${isDark ? "Tối" : "Sáng"}',
                  style: TextStyle(
                    color: palette.textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  'Xin chào, ${widget.currentUser.username}',
                  style: TextStyle(
                    color: palette.mutedTextColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              selected: {isDark},
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(isFemale ? 'Hồng sáng' : 'Xanh sáng'),
                  icon: const Icon(Icons.wb_sunny_outlined),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(isFemale ? 'Đen hồng' : 'Đen xanh'),
                  icon: const Icon(Icons.nights_stay_outlined),
                ),
              ],
              onSelectionChanged: (value) {
                final newTheme = value.first ? gender.toDark : gender.toLight;
                widget.onGenderChanged(newTheme);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget buildBalanceCard(AppPalette palette) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [palette.primary, palette.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.account_balance_wallet,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Số dư hiện tại',
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 4),
                  Text(
                    formatMoney(balance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required AppPalette palette,
  }) {
    return Expanded(
      child: Card(
        elevation: 0,
        color: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.14),
                foregroundColor: color,
                child: Icon(icon),
              ),
              const SizedBox(height: 10),
              Text(title,
                  style:
                      TextStyle(fontSize: 13, color: palette.mutedTextColor)),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: palette.textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildTransactionItem(MoneyTransaction item, AppPalette palette) {
    final isIncome = item.type == TransactionType.income;
    final defaultColor = isIncome ? palette.incomeColor : palette.expenseColor;
    final color = _hexToColor(item.color) ?? defaultColor;

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => deleteTransaction(item.id),
      child: Card(
        elevation: 0,
        color: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ListTile(
          onTap: () => showEditTransactionSheet(item),
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.14),
            foregroundColor: color,
            child: Icon(isIncome ? Icons.arrow_downward : Icons.arrow_upward),
          ),
          title: Text(
            item.title,
            style: TextStyle(
              color: palette.textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            '${item.category} • ${formatDate(item.date)}',
            style: TextStyle(color: palette.mutedTextColor),
          ),
          trailing: Text(
            '${isIncome ? '+' : '-'}${formatMoney(item.amount)}',
            style: TextStyle(fontWeight: FontWeight.bold, color: color),
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildBalanceCard(palette),
          const SizedBox(height: 8),
          Row(
            children: [
              buildSummaryCard(
                title: 'Tổng thu',
                value: formatMoney(totalIncome),
                icon: Icons.trending_up,
                color: palette.incomeColor,
                palette: palette,
              ),
              buildSummaryCard(
                title: 'Tổng chi',
                value: formatMoney(totalExpense),
                icon: Icons.trending_down,
                color: palette.expenseColor,
                palette: palette,
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: selectedCategory,
            dropdownColor: palette.surface,
            style: TextStyle(color: palette.textColor),
            decoration: const InputDecoration(labelText: 'Lọc theo danh mục'),
            items: categories
                .map(
                  (item) => DropdownMenuItem(value: item, child: Text(item)),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => selectedCategory = value);
            },
          ),
          const SizedBox(height: 12),
          Text(
            'Lịch sử giao dịch',
            style: TextStyle(
              color: palette.textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filteredTransactions.isEmpty
                ? Center(
                    child: Text(
                      'Chưa có giao dịch nào.\nBấm nút + để thêm khoản thu/chi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.mutedTextColor),
                    ),
                  )
                : ListView.builder(
                    itemCount: filteredTransactions.length,
                    itemBuilder: (context, index) {
                      return buildTransactionItem(
                        filteredTransactions[index],
                        palette,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'Ăn uống':
        return Colors.redAccent;
      case 'Di chuyển':
        return Colors.blueAccent;
      case 'Học tập':
        return Colors.amber;
      case 'Mua sắm':
        return Colors.purpleAccent;
      case 'Giải trí':
        return Colors.orangeAccent;
      case 'Lương':
        return Colors.greenAccent;
      case 'Khác':
      default:
        return Colors.tealAccent;
    }
  }

  Widget _buildReportTab(AppPalette palette) {
    final filteredReportTxs = transactions.where((tx) {
      return tx.date.year == _selectedReportMonth.year &&
          tx.date.month == _selectedReportMonth.month &&
          tx.type == _reportType;
    }).toList();

    final double totalAmount =
        filteredReportTxs.fold(0.0, (sum, tx) => sum + tx.amount);

    final Map<String, double> groupedAmount = {};
    final Map<String, String?> groupedColor = {};
    final Map<String, String> groupedCategory = {};
    for (var tx in filteredReportTxs) {
      groupedAmount[tx.title] = (groupedAmount[tx.title] ?? 0.0) + tx.amount;
      if (tx.color != null) {
        groupedColor[tx.title] = tx.color;
      }
      groupedCategory[tx.title] = tx.category;
    }

    final List<ChartSliceData> chartData = [];
    groupedAmount.forEach((title, amount) {
      final percentage = totalAmount > 0.0 ? amount / totalAmount : 0.0;
      final customColorHex = groupedColor[title];
      final category = groupedCategory[title] ?? 'Khác';
      final color = customColorHex != null ? _hexToColor(customColorHex) ?? _getCategoryColor(category) : _getCategoryColor(category);
      chartData.add(ChartSliceData(
        category: title,
        amount: amount,
        percentage: percentage,
        color: color,
      ));
    });

    chartData.sort((a, b) => b.amount.compareTo(a.amount));

    final monthStr =
        'Tháng ${_selectedReportMonth.month.toString().padLeft(2, '0')}, ${_selectedReportMonth.year}';

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back_ios,
                    size: 20, color: palette.primary),
                onPressed: () {
                  setState(() {
                    _selectedReportMonth = DateTime(
                      _selectedReportMonth.year,
                      _selectedReportMonth.month - 1,
                    );
                  });
                },
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      monthStr,
                      style: TextStyle(
                        color: palette.textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatMoney(totalAmount),
                      style: TextStyle(
                        color: _reportType == TransactionType.expense
                            ? palette.expenseColor
                            : palette.incomeColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.arrow_forward_ios,
                    size: 20, color: palette.primary),
                onPressed: () {
                  setState(() {
                    _selectedReportMonth = DateTime(
                      _selectedReportMonth.year,
                      _selectedReportMonth.month + 1,
                    );
                  });
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: SegmentedButton<TransactionType>(
            segments: const [
              ButtonSegment(
                value: TransactionType.expense,
                label: Text('Khoản chi'),
                icon: Icon(Icons.trending_down),
              ),
              ButtonSegment(
                value: TransactionType.income,
                label: Text('Khoản thu'),
                icon: Icon(Icons.trending_up),
              ),
            ],
            selected: {_reportType},
            onSelectionChanged: (value) {
              setState(() {
                _reportType = value.first;
              });
            },
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: filteredReportTxs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.bar_chart_outlined,
                        size: 80,
                        color: palette.mutedTextColor.withValues(alpha: 0.4),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Không có giao dịch nào\ntrong tháng này.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.mutedTextColor,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: PieChartWidget(
                        data: chartData,
                        palette: palette,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: chartData.length,
                        itemBuilder: (context, index) {
                          final slice = chartData[index];
                          return Card(
                            color: palette.surface,
                            elevation: 0,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListTile(
                              leading: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: slice.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              title: Text(
                                slice.category,
                                style: TextStyle(
                                  color: palette.textColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              trailing: Text(
                                formatMoney(slice.amount),
                                style: TextStyle(
                                  color: palette.textColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  // Dialog sửa thông tin tài khoản
  Future<void> _showEditProfileDialog(AppPalette palette) async {
    final phoneCtrl = TextEditingController(text: widget.currentUser.phone);
    final emailCtrl = TextEditingController(text: widget.currentUser.email);
    final oldPwCtrl = TextEditingController();
    final newPwCtrl = TextEditingController();
    final confirmPwCtrl = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20, right: 20, top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 48, height: 5,
                        decoration: BoxDecoration(
                          color: palette.mutedTextColor.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text('Cập nhật tài khoản',
                        style: TextStyle(color: palette.textColor, fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),

                    // SĐT
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: TextStyle(color: palette.textColor),
                      decoration: InputDecoration(
                        labelText: 'Số điện thoại',
                        prefixIcon: Icon(Icons.phone_iphone, color: palette.primary),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Email
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: TextStyle(color: palette.textColor),
                      decoration: InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined, color: palette.primary),
                      ),
                    ),
                    const SizedBox(height: 20),

                    Divider(color: palette.mutedTextColor.withValues(alpha: 0.15)),
                    const SizedBox(height: 8),
                    Text('Đổi mật khẩu (để trống nếu không đổi)',
                        style: TextStyle(color: palette.mutedTextColor, fontSize: 13)),
                    const SizedBox(height: 12),

                    // MK cũ
                    TextField(
                      controller: oldPwCtrl,
                      obscureText: obscureOld,
                      style: TextStyle(color: palette.textColor),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu hiện tại',
                        prefixIcon: Icon(Icons.lock_outline, color: palette.primary),
                        suffixIcon: IconButton(
                          icon: Icon(obscureOld ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                          onPressed: () => setModal(() => obscureOld = !obscureOld),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // MK mới
                    TextField(
                      controller: newPwCtrl,
                      obscureText: obscureNew,
                      style: TextStyle(color: palette.textColor),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu mới',
                        prefixIcon: Icon(Icons.lock_reset, color: palette.primary),
                        suffixIcon: IconButton(
                          icon: Icon(obscureNew ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                          onPressed: () => setModal(() => obscureNew = !obscureNew),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Xác nhận MK mới
                    TextField(
                      controller: confirmPwCtrl,
                      obscureText: obscureConfirm,
                      style: TextStyle(color: palette.textColor),
                      decoration: InputDecoration(
                        labelText: 'Xác nhận mật khẩu mới',
                        prefixIcon: Icon(Icons.lock_reset, color: palette.primary),
                        suffixIcon: IconButton(
                          icon: Icon(obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                          onPressed: () => setModal(() => obscureConfirm = !obscureConfirm),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: () async {
                          final phone = phoneCtrl.text.trim();
                          final email = emailCtrl.text.trim();
                          final oldPw = oldPwCtrl.text.trim();
                          final newPw = newPwCtrl.text.trim();
                          final confirmPw = confirmPwCtrl.text.trim();

                          // Validate đổi mật khẩu nếu có nhập
                          if (newPw.isNotEmpty || oldPw.isNotEmpty) {
                            if (oldPw != widget.currentUser.password) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Mật khẩu hiện tại không đúng')),
                              );
                              return;
                            }
                            if (newPw.length < 4) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Mật khẩu mới phải từ 4 ký tự')),
                              );
                              return;
                            }
                            if (newPw != confirmPw) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Mật khẩu xác nhận không khớp')),
                              );
                              return;
                            }
                          }

                          final updatedUser = widget.currentUser.copyWith(
                            phone: phone,
                            email: email,
                            password: newPw.isNotEmpty ? newPw : null,
                          );

                          final error = await widget.onUpdateUser(updatedUser);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);

                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(error ?? 'Cập nhật thành công!'),
                              backgroundColor: error != null ? Colors.red : Colors.green,
                            ),
                          );
                        },
                        icon: const Icon(Icons.save),
                        label: const Text('Lưu thay đổi'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    phoneCtrl.dispose();
    emailCtrl.dispose();
    oldPwCtrl.dispose();
    newPwCtrl.dispose();
    confirmPwCtrl.dispose();
  }

  Widget _buildAccountTab(AppPalette palette) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Profile Card với nút đổi ảnh
          Card(
            color: palette.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: palette.primary.withValues(alpha: 0.15),
                        backgroundImage: _avatarImageBytes != null
                            ? MemoryImage(_avatarImageBytes!)
                            : null,
                        child: _avatarImageBytes == null
                            ? Icon(Icons.person, size: 56, color: palette.primary)
                            : null,
                      ),
                      // Nút cập nhật hình đại diện
                      GestureDetector(
                        onTap: () async {
                          // Giả lập chọn ảnh: hiển thị màu ngẫu nhiên làm demo
                          // Trong thực tế cần dùng image_picker
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Tính năng chọn ảnh cần thêm package image_picker'),
                              backgroundColor: palette.primary,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: palette.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.surface, width: 2.5),
                          ),
                          child: const Icon(Icons.camera_alt, color: Colors.white, size: 16),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.currentUser.username,
                    style: TextStyle(
                      color: palette.textColor,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.currentUser.email.isEmpty
                        ? 'Chưa cập nhật email'
                        : widget.currentUser.email,
                    style: TextStyle(color: palette.mutedTextColor, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  Chip(
                    backgroundColor: palette.primary.withValues(alpha: 0.1),
                    side: BorderSide.none,
                    label: Text(
                      widget.currentUser.role.name.toUpperCase(),
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Theme Selector Card
          buildThemeSelector(palette),
          const SizedBox(height: 16),

          // Thông tin & chỉnh sửa
          Card(
            color: palette.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 0,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.phone_iphone, color: palette.primary),
                  title: Text('Số điện thoại', style: TextStyle(color: palette.textColor)),
                  trailing: Text(
                    widget.currentUser.phone.isEmpty ? 'Chưa cập nhật' : widget.currentUser.phone,
                    style: TextStyle(color: palette.mutedTextColor),
                  ),
                ),
                Divider(height: 1, color: palette.mutedTextColor.withValues(alpha: 0.1)),
                ListTile(
                  leading: Icon(Icons.email_outlined, color: palette.primary),
                  title: Text('Email', style: TextStyle(color: palette.textColor)),
                  trailing: Text(
                    widget.currentUser.email.isEmpty ? 'Chưa cập nhật' : widget.currentUser.email,
                    style: TextStyle(color: palette.mutedTextColor),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Divider(height: 1, color: palette.mutedTextColor.withValues(alpha: 0.1)),
                ListTile(
                  leading: Icon(Icons.edit_outlined, color: palette.primary),
                  title: Text('Sửa thông tin / Đổi mật khẩu',
                      style: TextStyle(color: palette.textColor, fontWeight: FontWeight.w600)),
                  trailing: Icon(Icons.chevron_right, color: palette.mutedTextColor),
                  onTap: () => _showEditProfileDialog(palette),
                ),
                Divider(height: 1, color: palette.mutedTextColor.withValues(alpha: 0.1)),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.redAccent),
                  title: const Text(
                    'Đăng xuất',
                    style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                  ),
                  onTap: widget.onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------
  // CRUD helpers cho Tab Khác
  // -------------------------------------------------------

  Future<void> _showAddEditTransactionDialog({
    MoneyTransaction? existing,
    TransactionType defaultType = TransactionType.expense,
  }) async {
    final palette = this.palette;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(0) : '',
    );
    TransactionType type = existing?.type ?? defaultType;
    String category = existing?.category ??
        (defaultType == TransactionType.income ? 'Lương' : 'Ăn uống');
    DateTime date = existing?.date ?? DateTime.now();

    final expenseCategories = ['Ăn uống', 'Di chuyển', 'Học tập', 'Mua sắm', 'Giải trí', 'Khác'];
    final incomeCategories2 = ['Lương', 'Khác'];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 48, height: 5,
                    decoration: BoxDecoration(
                      color: palette.mutedTextColor.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  existing == null ? 'Thêm giao dịch' : 'Sửa giao dịch',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: palette.textColor),
                ),
                const SizedBox(height: 16),
                // Loại giao dịch
                SegmentedButton<TransactionType>(
                  segments: const [
                    ButtonSegment(value: TransactionType.expense, label: Text('Khoản chi'), icon: Icon(Icons.remove_circle_outline)),
                    ButtonSegment(value: TransactionType.income, label: Text('Khoản thu'), icon: Icon(Icons.add_circle_outline)),
                  ],
                  selected: {type},
                  onSelectionChanged: (v) => setModal(() {
                    type = v.first;
                    category = type == TransactionType.income ? 'Lương' : 'Ăn uống';
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: palette.textColor),
                  decoration: InputDecoration(
                    labelText: 'Tên giao dịch',
                    hintText: 'Ví dụ: Ăn sáng, tiền lương...',
                    prefixIcon: Icon(Icons.edit_note, color: palette.primary),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                  style: TextStyle(color: palette.textColor),
                  decoration: InputDecoration(
                    labelText: 'Số tiền (VNĐ)',
                    prefixIcon: Icon(Icons.payments_outlined, color: palette.primary),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(type),
                  initialValue: category,
                  dropdownColor: palette.surface,
                  style: TextStyle(color: palette.textColor),
                  decoration: const InputDecoration(labelText: 'Danh mục'),
                  items: (type == TransactionType.income ? incomeCategories2 : expenseCategories)
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) { if (v != null) setModal(() => category = v); },
                ),
                const SizedBox(height: 12),
                // Chọn ngày
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setModal(() => date = picked);
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Ngày',
                      prefixIcon: Icon(Icons.calendar_today, color: palette.primary),
                    ),
                    child: Text(
                      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
                      style: TextStyle(color: palette.textColor),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: () {
                      final title = titleCtrl.text.trim();
                      final amount = parseMoneyInput(amountCtrl.text.trim());
                      if (title.isEmpty || amount == null || amount <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Vui lòng nhập đầy đủ tên và số tiền hợp lệ')),
                        );
                        return;
                      }
                      final tx = (existing ?? MoneyTransaction(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        title: title, amount: amount, category: category,
                        date: date, type: type,
                      )).copyWith(
                        title: title, amount: amount,
                        category: category, date: date, type: type,
                      );
                      if (existing == null) {
                        addTransaction(tx);
                      } else {
                        setState(() {
                          final idx = transactions.indexWhere((t) => t.id == tx.id);
                          if (idx != -1) transactions[idx] = tx;
                        });
                        saveTransactions();
                      }
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.save),
                    label: Text(existing == null ? 'Thêm giao dịch' : 'Lưu thay đổi'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    titleCtrl.dispose();
    amountCtrl.dispose();
  }

  Widget _buildOtherTab(AppPalette palette) {
    final expenseTxs = transactions.where((t) => t.type == TransactionType.expense).toList();
    final incomeTxs  = transactions.where((t) => t.type == TransactionType.income).toList();

    Widget sectionHeader(String label, Color color, TransactionType type) {
      return Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Row(
          children: [
            Container(
              width: 4, height: 22,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: palette.textColor, fontSize: 16, fontWeight: FontWeight.bold)),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => _showAddEditTransactionDialog(defaultType: type),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Thêm'),
              style: FilledButton.styleFrom(
                backgroundColor: color,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
      );
    }

    Widget txItem(MoneyTransaction tx) {
      final isIncome = tx.type == TransactionType.income;
      final color = isIncome ? palette.incomeColor : palette.expenseColor;
      return Card(
        elevation: 0,
        color: palette.surface,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: color, size: 20),
          ),
          title: Text(tx.title, style: TextStyle(color: palette.textColor, fontWeight: FontWeight.w600)),
          subtitle: Text(
            '${tx.category} • ${formatDate(tx.date)}',
            style: TextStyle(color: palette.mutedTextColor, fontSize: 12),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${isIncome ? '+' : '-'}${formatMoney(tx.amount)}',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 4),
              // Nút sửa
              IconButton(
                icon: Icon(Icons.edit_outlined, size: 20, color: palette.primary),
                tooltip: 'Sửa',
                onPressed: () => _showAddEditTransactionDialog(existing: tx),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 4),
              // Nút xóa
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                tooltip: 'Xóa',
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Xác nhận xóa'),
                      content: Text('Xóa giao dịch "${tx.title}"?'),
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
                  if (confirm == true) deleteTransaction(tx.id);
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Khoản chi ----
          sectionHeader('Khoản chi', palette.expenseColor, TransactionType.expense),
          if (expenseTxs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text('Chưa có khoản chi nào. Nhấn Thêm để bắt đầu.',
                    style: TextStyle(color: palette.mutedTextColor)),
              ),
            )
          else
            ...expenseTxs.map(txItem),

          // ---- Khoản thu ----
          sectionHeader('Khoản thu', palette.incomeColor, TransactionType.income),
          if (incomeTxs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text('Chưa có khoản thu nào. Nhấn Thêm để bắt đầu.',
                    style: TextStyle(color: palette.mutedTextColor)),
              ),
            )
          else
            ...incomeTxs.map(txItem),

          const SizedBox(height: 20),
          // ---- Tiện ích hệ thống ----
          Text('Tiện ích hệ thống',
              style: TextStyle(color: palette.textColor, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Card(
            color: palette.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 0,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.delete_sweep, color: palette.expenseColor),
                  title: Text('Xóa toàn bộ giao dịch', style: TextStyle(color: palette.textColor)),
                  subtitle: const Text('Không thể hoàn tác'),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Xác nhận xóa'),
                        content: const Text('Bạn có chắc chắn muốn xóa toàn bộ giao dịch?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            child: const Text('Xóa hết'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      setState(() => transactions.clear());
                      await saveTransactions();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Đã xóa toàn bộ giao dịch')),
                        );
                      }
                    }
                  },
                ),
                Divider(height: 1, color: palette.mutedTextColor.withValues(alpha: 0.1)),
                ListTile(
                  leading: Icon(Icons.file_download, color: palette.primary),
                  title: Text('Xuất báo cáo', style: TextStyle(color: palette.textColor)),
                  subtitle: const Text('Tính năng đang phát triển'),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Tính năng xuất báo cáo đang được phát triển!')),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentPalette = palette;

    Widget body;
    switch (_currentIndex) {
      case 0:
        body = _buildHomeTab(currentPalette);
        break;
      case 1:
        body = _buildReportTab(currentPalette);
        break;
      case 2:
        body = _buildAccountTab(currentPalette);
        break;
      case 3:
        body = _buildOtherTab(currentPalette);
        break;
      default:
        body = _buildHomeTab(currentPalette);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentIndex == 0
              ? 'Trang chủ'
              : _currentIndex == 1
                  ? 'Báo cáo chi tiêu'
                  : _currentIndex == 2
                      ? 'Tài khoản'
                      : 'Tiện ích khác',
        ),
        actions: [
          IconButton(
            tooltip: 'Đổi giao diện nhanh',
            onPressed: () {
              widget.onGenderChanged(
                widget.currentUser.gender.toggleBrightness,
              );
            },
            icon: Icon(
              widget.currentUser.gender.isDark
                  ? Icons.wb_sunny_outlined
                  : Icons.nights_stay_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(child: body),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: currentPalette.primary,
        unselectedItemColor: currentPalette.mutedTextColor,
        backgroundColor: currentPalette.surface,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_outlined),
            activeIcon: Icon(Icons.bar_chart),
            label: 'Báo cáo',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.more_horiz_outlined),
            activeIcon: Icon(Icons.more_horiz),
            label: 'Khác',
          ),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: showAddTransactionSheet,
              icon: const Icon(Icons.add),
              label: const Text('Thêm giao dịch'),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class ChartSliceData {
  final String category;
  final double amount;
  final double percentage;
  final Color color;

  ChartSliceData({
    required this.category,
    required this.amount,
    required this.percentage,
    required this.color,
  });
}

class PieChartWidget extends StatelessWidget {
  final List<ChartSliceData> data;
  final AppPalette palette;

  const PieChartWidget({
    super.key,
    required this.data,
    required this.palette,
  });

  String formatMoneyShort(double value) {
    if (value >= 1000000) {
      final val = value / 1000000;
      return '${val.toStringAsFixed(val.truncateToDouble() == val ? 0 : 1)} Tr';
    } else if (value >= 1000) {
      final val = value / 1000;
      return '${val.toStringAsFixed(val.truncateToDouble() == val ? 0 : 1)}k';
    } else {
      return '${value.toStringAsFixed(0)}đ';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox();

    final totalAmount = data.fold(0.0, (sum, item) => sum + item.amount);

    return Container(
      height: 220,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutQuart,
        tween: Tween<double>(begin: 0, end: 1),
        builder: (context, value, child) {
          return CustomPaint(
            painter: _PieChartPainter(data, value),
            child: child,
          );
        },
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tổng cộng',
                style: TextStyle(
                  color: palette.mutedTextColor,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatMoneyShort(totalAmount),
                style: TextStyle(
                  color: palette.textColor,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PieChartPainter extends CustomPainter {
  final List<ChartSliceData> data;
  final double animationValue;

  _PieChartPainter(this.data, this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final strokeWidth = radius * 0.4;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    double startAngle = -math.pi / 2;
    final totalAmount = data.fold(0.0, (sum, item) => sum + item.amount);

    if (totalAmount == 0) return;

    for (var i = 0; i < data.length; i++) {
      final item = data[i];
      final sweepAngle = (item.amount / totalAmount) * 2 * math.pi * animationValue;

      // Add a small gap between slices if there are multiple items
      final gap = data.length > 1 ? 0.04 : 0.0;
      final actualSweep = math.max(0.0, sweepAngle - gap);
      
      paint.color = item.color;
      
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        startAngle + (gap / 2),
        actualSweep,
        false,
        paint,
      );

      startAngle += (item.amount / totalAmount) * 2 * math.pi;
    }
  }

  @override
  bool shouldRepaint(covariant _PieChartPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
