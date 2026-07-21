import 'package:flutter/services.dart';

String formatMoney(double value) {
  return '${value.toStringAsFixed(0).replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  )} đ';
}

String formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Formatter để nhập số tiền có dấu chấm phân cách nghìn
/// Ví dụ: 1.000.000
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Chỉ giữ lại chữ số
    final raw = newValue.text.replaceAll('.', '');
    if (raw.isEmpty) return newValue.copyWith(text: '');

    // Parse số
    final number = int.tryParse(raw);
    if (number == null) return oldValue;

    // Format lại với dấu chấm
    final formatted = number.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return newValue.copyWith(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Parse giá trị từ ô nhập số tiền (bỏ dấu chấm trước khi parse)
double? parseMoneyInput(String text) {
  final raw = text.replaceAll('.', '').trim();
  return double.tryParse(raw);
}
