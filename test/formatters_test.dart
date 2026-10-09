import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';

void main() {
  group('Formatters.currency', () {
    test('keeps halalas instead of rounding to whole riyals', () {
      expect(Formatters.currency(146.63, locale: 'en'), 'SAR 146.63');
      expect(Formatters.currency(127.5, locale: 'en'), 'SAR 127.50');
      expect(Formatters.currency(0, locale: 'en'), 'SAR 0.00');
    });

    test('groups thousands', () {
      expect(Formatters.currency(1234567.891, locale: 'en'), 'SAR 1,234,567.89');
    });

    test('uses the riyal symbol and Western digits in Arabic', () {
      expect(Formatters.currency(146.63, locale: 'ar'), '146.63 ر.س');
    });
  });

  group('Formatters.signedCurrency', () {
    test('shows one sign, taken from the direction flag', () {
      expect(
        Formatters.signedCurrency(8500, locale: 'en', positive: true),
        '+8,500.00 SAR',
      );
      expect(
        Formatters.signedCurrency(-8500, locale: 'en', positive: false),
        '-8,500.00 SAR',
      );
    });
  });
}
