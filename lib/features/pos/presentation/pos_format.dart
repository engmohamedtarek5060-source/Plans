import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';

/// Halalas, shown the way every amount in the app is shown.
String posMoney(int halalas, {required String locale}) =>
    Formatters.currency(fromHalalas(halalas), locale: locale);

String _two(int n) => n.toString().padLeft(2, '0');

/// `14:05`. Western digits in both languages, like the amounts beside it.
String posTime(DateTime moment) {
  final local = moment.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

/// `2026/11/29 14:05` — the stamp printed on a receipt.
String posTimestamp(DateTime moment) {
  final local = moment.toLocal();
  return '${local.year}/${_two(local.month)}/${_two(local.day)} '
      '${posTime(local)}';
}
