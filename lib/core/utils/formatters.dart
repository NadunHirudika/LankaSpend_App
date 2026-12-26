import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static String currency(
    double amount, {
    String symbol = 'Rs.',
    bool showDecimals = true,
    bool showSign = false,
  }) {
    final absVal = amount.abs();
    final pattern = showDecimals ? '#,##0.00' : '#,##0';
    final formatted = NumberFormat(pattern, 'en_US').format(absVal);
    final sign = amount < 0
        ? '-'
        : (showSign && amount > 0 ? '+' : '');
    return '$sign$symbol $formatted';
  }

  static String compactCurrency(double amount, {String symbol = 'Rs.'}) {
    final absVal = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (absVal >= 1000000) {
      return '$sign$symbol ${(absVal / 1000000).toStringAsFixed(1)}M';
    }
    if (absVal >= 1000) {
      final k = absVal / 1000;
      final str = k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1);
      return '$sign$symbol ${str}k';
    }
    return '$sign$symbol ${absVal.toStringAsFixed(0)}';
  }

  static String dateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7 && diff > 1) return DateFormat('EEEE').format(date);
    return DateFormat('EEE, d MMM yyyy').format(date);
  }

  static String shortTime(DateTime date) => DateFormat('h:mm a').format(date);

  static String fullDateTime(DateTime date) =>
      DateFormat('d MMM yyyy, h:mm a').format(date);

  static String monthYear(DateTime date) => DateFormat('MMMM yyyy').format(date);

  static String shortDate(DateTime date) => DateFormat('d MMM').format(date);

  static String monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static String dayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
