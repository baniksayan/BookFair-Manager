import 'package:intl/intl.dart';

import '../../app/constants/app_constants.dart';

/// Formatter for monetary values using standard Indian locale (Lakh/Crore) conventions.
abstract final class CurrencyFormatter {
  static final NumberFormat _wholeFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '${AppConstants.defaultCurrencySymbol} ',
    decimalDigits: 0,
  );

  static final NumberFormat _decimalFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '${AppConstants.defaultCurrencySymbol} ',
    decimalDigits: 2,
  );

  /// Formats a numeric value into a currency string (e.g. `₹ 1,85,000` or `₹ 209.30`).
  /// Uses 2 decimal places automatically when fractional paise exist or when [forceDecimals] is true.
  static String format(num amount, {bool forceDecimals = false}) {
    final roundedPaise = (amount * 100).round();
    if (!forceDecimals && roundedPaise % 100 == 0) {
      return _wholeFormatter.format(roundedPaise ~/ 100);
    }
    return _decimalFormatter.format(roundedPaise / 100.0);
  }

  /// Formats an integer amount in paise into a standard currency string.
  static String formatPaise(int paise, {bool forceDecimals = false}) {
    if (!forceDecimals && paise % 100 == 0) {
      return _wholeFormatter.format(paise ~/ 100);
    }
    return _decimalFormatter.format(paise / 100.0);
  }

  /// Parses a string into a number or returns null.
  static double? tryParse(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final cleaned = value.replaceAll(RegExp(r'[^0-9.-]'), '');
    return double.tryParse(cleaned);
  }
}
