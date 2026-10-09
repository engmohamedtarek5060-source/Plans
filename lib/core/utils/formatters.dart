import 'package:intl/intl.dart';

abstract final class Formatters {
  /// Money always shows halalas (2 decimals): invoices, VAT and balances must
  /// match the backend to the halala, so nothing is rounded for display.
  ///
  /// Digits are Western (0-9) in both languages, the convention for amounts
  /// in Saudi business software and consistent with [signedCurrency].
  static final _money = NumberFormat('#,##0.00', 'en_US');

  static String currency(num amount, {required String locale}) {
    final digits = _money.format(amount);
    return locale == 'ar' ? '$digits ر.س' : 'SAR $digits';
  }

  static String compact(num value, {required String locale}) {
    return NumberFormat.compact(locale: locale == 'ar' ? 'ar' : 'en')
        .format(value);
  }

  /// Signed amount ("+8,500 ر.س") built from parts so no bidi marks from
  /// intl can push the sign to the wrong side. Render inside a
  /// `Text(textDirection: TextDirection.ltr)`.
  static String signedCurrency(
    num amount, {
    required String locale,
    required bool positive,
  }) {
    // The sign comes from [positive]; never let a negative amount add a second.
    final digits = _money.format(amount.abs());
    final symbol = locale == 'ar' ? 'ر.س' : 'SAR';
    return '${positive ? '+' : '-'}$digits $symbol';
  }

  static String percent(double value, {required String locale}) {
    return NumberFormat.decimalPercentPattern(
      locale: locale == 'ar' ? 'ar' : 'en',
      decimalDigits: 1,
    ).format(value);
  }

  /// Short date, e.g. "17 Jul 2026".
  static String date(DateTime value, {required String locale}) {
    return DateFormat.yMMMd(locale == 'ar' ? 'ar' : 'en').format(value);
  }
}
