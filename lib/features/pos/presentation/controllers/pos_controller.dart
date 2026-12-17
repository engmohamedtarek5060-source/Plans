import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/utils/idempotency.dart';
import 'package:saudiaaaa/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/inventory_controller.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';
import 'package:saudiaaaa/features/pos/domain/usecases/checkout_sale.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_providers.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';
import 'package:saudiaaaa/features/treasury/presentation/controllers/treasury_controller.dart';

/// A cart line for one unit of [product], or null when it cannot be sold.
PosCartLine? posLineFor(Product product) {
  if (product.quantity <= 0) return null;
  return PosCartLine(
    productId: product.id,
    sku: product.sku,
    name: product.name,
    nameAr: product.nameAr,
    unitPrice: toHalalas(product.unitPrice),
    quantity: 1,
    stock: product.quantity,
  );
}

class PosState {
  const PosState({
    required this.cart,
    required this.idempotencyKey,
    this.query = '',
    this.category,
    this.isCheckingOut = false,
    this.error,
  });

  final PosCart cart;

  /// One key per cart *content*: re-sending the same sale after a lost reply
  /// re-uses it (one charge); any change to the cart mints a new one.
  final String idempotencyKey;

  final String query;

  /// Null shows every category.
  final String? category;

  final bool isCheckingOut;

  /// The last checkout failure: an [ApiException] or a [PosRuleViolation].
  final Object? error;

  PosState copyWith({
    PosCart? cart,
    String? idempotencyKey,
    String? query,
    String? category,
    bool clearCategory = false,
    bool? isCheckingOut,
    Object? error,
    bool clearError = false,
  }) =>
      PosState(
        cart: cart ?? this.cart,
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        query: query ?? this.query,
        category: clearCategory ? null : (category ?? this.category),
        isCheckingOut: isCheckingOut ?? this.isCheckingOut,
        error: clearError ? null : (error ?? this.error),
      );
}

/// The till session: catalogue filters, the cart and the checkout.
///
/// autoDispose: leaving the till (after confirming, when the cart is not
/// empty) drops the cart, and nothing of one account's sale survives a
/// sign-out.
final posControllerProvider =
    NotifierProvider.autoDispose<PosController, PosState>(PosController.new);

class PosController extends AutoDisposeNotifier<PosState> {
  @override
  PosState build() {
    // Every fresh catalogue (opening, refresh, after a sale or a stock
    // conflict) re-prices the cart and re-reads its stock.
    // Only settled data: a refresh-in-progress still carries the old list.
    ref.listen<AsyncValue<List<Product>>>(posCatalogProvider, (_, next) {
      if (next is AsyncData<List<Product>>) _syncWithCatalogue(next.value);
    });
    return PosState(cart: PosCart.empty, idempotencyKey: newIdempotencyKey());
  }

  /// Adds one unit of [product]. False when nothing was added (out of stock,
  /// or the cart already holds all of it).
  bool add(Product product) {
    final line = posLineFor(product);
    if (line == null) return false;
    return _setCart(state.cart.add(line));
  }

  bool increment(String productId) =>
      _setCart(state.cart.increment(productId));

  void decrement(String productId) =>
      _setCart(state.cart.decrement(productId));

  void remove(String productId) => _setCart(state.cart.remove(productId));

  void clear() => _setCart(PosCart.empty);

  void setDiscount(PosDiscount discount) =>
      _setCart(state.cart.withDiscount(discount));

  void setQuery(String query) => state = state.copyWith(query: query);

  void setCategory(String? category) => state = category == null
      ? state.copyWith(clearCategory: true)
      : state.copyWith(category: category);

  void clearError() => state = state.copyWith(clearError: true);

  /// Rings up the cart. Returns the receipt, or null with the reason in
  /// [PosState.error].
  Future<PosReceipt?> checkout(PosPayment payment) async {
    if (state.isCheckingOut) return null; // a second tap in the same frame

    final request = PosSaleRequest(cart: state.cart, payment: payment);
    state = state.copyWith(isCheckingOut: true, clearError: true);

    // The sale must finish (and its state land) even if the till is closed
    // while the request is in flight.
    final keepAlive = ref.keepAlive();
    try {
      final receipt = await ref.read(checkoutSaleProvider)(
        request,
        idempotencyKey: state.idempotencyKey,
      );
      state = PosState(
        cart: PosCart.empty,
        idempotencyKey: newIdempotencyKey(),
        query: state.query,
        category: state.category,
      );
      _refreshAfterSale();
      return receipt;
    } on PosRuleViolation catch (e) {
      state = state.copyWith(isCheckingOut: false, error: e);
      return null;
    } on ApiException catch (e) {
      state = state.copyWith(isCheckingOut: false, error: e);
      // Stock or a price moved under the cart: re-read the catalogue, which
      // re-prices the cart so the cashier sees the real figures.
      if (e.kind == ApiErrorKind.conflict) ref.invalidate(posCatalogProvider);
      return null;
    } finally {
      keepAlive.close();
    }
  }

  /// True when the cart changed.
  bool _setCart(PosCart cart) {
    if (cart == state.cart) return false;
    state = state.copyWith(
      cart: cart,
      idempotencyKey: newIdempotencyKey(),
      clearError: true,
    );
    return true;
  }

  void _syncWithCatalogue(List<Product> products) {
    final catalogue = {
      for (final p in products)
        p.id: (unitPrice: toHalalas(p.unitPrice), stock: p.quantity),
    };
    _setCart(state.cart.syncWith(catalogue));
  }

  /// A sale moves stock, revenue and the bank balance: every screen showing
  /// one of those reads it again next time it is shown.
  void _refreshAfterSale() {
    ref
      ..invalidate(posCatalogProvider)
      ..invalidate(posTodaySalesProvider)
      ..invalidate(inventoryControllerProvider)
      ..invalidate(salesControllerProvider)
      ..invalidate(dashboardControllerProvider)
      ..invalidate(treasuryControllerProvider);
  }
}

/// The message for a failed checkout, in the cashier's language.
String describePosError(Object error, bool isArabic) {
  if (error is PosRuleViolation) return error.problem.message(isArabic);
  if (error is ApiException) {
    return switch (error.code) {
      'INSUFFICIENT_STOCK' => PosStrings.insufficientStock(isArabic),
      'PRICE_CHANGED' => PosStrings.priceChanged(isArabic),
      'INSUFFICIENT_PAYMENT' => PosProblem.insufficientCash.message(isArabic),
      _ => error.localizedMessage(isArabic),
    };
  }
  return isArabic ? 'حدث خطأ ما. حاول مرة أخرى.' : 'Something went wrong.';
}
