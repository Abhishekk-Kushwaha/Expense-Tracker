import 'package:intl/intl.dart';

import '../data/models.dart';

final _inr0 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _plain0 = NumberFormat.decimalPattern('en_IN');

/// ₹1,23,456 (decimals only when there are paise).
String money(Paise p, {bool sign = false, bool hidden = false}) {
  if (hidden) return '₹ ••••';
  final abs = p.abs();
  final s = abs % 100 == 0 ? _inr0.format(abs / 100) : _inr2.format(abs / 100);
  if (p < 0) return '−$s';
  if (sign && p > 0) return '+$s';
  return s;
}

/// 1,23,456 without the symbol (for big hero numbers with a superscript ₹).
String plainNumber(double rupees) => _plain0.format(rupees.round());

String dayHeader(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (d.year == now.year) return DateFormat('EEE, d MMM').format(d);
  return DateFormat('d MMM yyyy').format(d);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime startOfWeek(DateTime d, {required bool monday}) {
  final day = dateOnly(d);
  final offset = monday ? (day.weekday - 1) : (day.weekday % 7);
  return day.subtract(Duration(days: offset));
}

int daysInMonth(DateTime m) => DateTime(m.year, m.month + 1, 0).day;
