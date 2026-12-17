import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/di/app_dependencies.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/inventory_controller.dart';
import 'package:saudiaaaa/features/pos/data/repositories/pos_repository_impl.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/repositories/pos_repository.dart';
import 'package:saudiaaaa/features/pos/domain/usecases/checkout_sale.dart';

final posRepositoryProvider = Provider<PosRepository>(
  (ref) => PosRepositoryImpl(ref.watch(apiServiceProvider)),
);

final checkoutSaleProvider = Provider<CheckoutSale>(
  (ref) => CheckoutSale(ref.watch(posRepositoryProvider)),
);

/// What the till can sell: the inventory catalogue, read fresh each time the
/// till opens and after every sale (stock moves with each one).
final posCatalogProvider = FutureProvider.autoDispose<List<Product>>(
  (ref) => ref.watch(getProductsProvider)(),
);

/// This device's day, from local midnight: what a cashier means by "today".
DateTime startOfToday([DateTime? now]) {
  final moment = now ?? DateTime.now();
  return DateTime(moment.year, moment.month, moment.day);
}

/// Today's receipts, newest first.
final posTodaySalesProvider = FutureProvider.autoDispose<List<PosReceipt>>(
  (ref) => ref.watch(posRepositoryProvider).salesSince(startOfToday()),
);

/// The till's running figures for the day, in halalas.
class PosDaySummary {
  const PosDaySummary({required this.count, required this.total});

  factory PosDaySummary.of(List<PosReceipt> receipts) => PosDaySummary(
        count: receipts.length,
        total: receipts.fold<int>(0, (sum, r) => sum + r.total),
      );

  final int count;
  final int total;
}

/// Lower-cased, with the Arabic spellings people type interchangeably folded
/// together (أ/إ/آ → ا, ة → ه, ى → ي) and diacritics and tatweel dropped — so
/// "اسمنت" finds "أسمنت".
String foldForSearch(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    // Tashkeel (U+064B–U+0652) and tatweel (U+0640) carry no meaning here.
    if ((rune >= 0x064B && rune <= 0x0652) || rune == 0x0640) continue;
    buffer.write(switch (char) {
      'أ' || 'إ' || 'آ' => 'ا',
      'ة' => 'ه',
      'ى' => 'ي',
      _ => char,
    });
  }
  return buffer.toString();
}

/// The category a product is filed under, in the UI language.
String productCategory(Product product, bool isArabic) =>
    (isArabic ? product.categoryAr : product.category).trim();

/// Distinct categories of [products], sorted.
List<String> catalogueCategories(List<Product> products, bool isArabic) {
  final categories = {
    for (final p in products) productCategory(p, isArabic),
  }..remove('');
  return categories.toList()..sort();
}

/// The products matching [query] (name in either language, or SKU) within
/// [category] (null for all).
List<Product> filterCatalogue(
  List<Product> products, {
  required bool isArabic,
  String query = '',
  String? category,
}) {
  final needle = foldForSearch(query.trim());
  return products.where((p) {
    if (category != null && productCategory(p, isArabic) != category) {
      return false;
    }
    if (needle.isEmpty) return true;
    return foldForSearch(p.name).contains(needle) ||
        foldForSearch(p.nameAr).contains(needle) ||
        foldForSearch(p.sku).contains(needle);
  }).toList(growable: false);
}

/// The product a scanner (or a typed code) names: an exact SKU match, else
/// the only product the text matches at all. Null when ambiguous or unknown.
Product? productForCode(List<Product> products, String code) {
  final wanted = code.trim().toLowerCase();
  if (wanted.isEmpty) return null;
  for (final p in products) {
    if (p.sku.trim().toLowerCase() == wanted) return p;
  }
  final matches = filterCatalogue(products, isArabic: false, query: code);
  return matches.length == 1 ? matches.single : null;
}
