import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/utils/idempotency.dart';
import 'package:saudiaaaa/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_entry_draft.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/inventory_controller.dart';

/// Active warehouses, the default first.
final warehousesProvider = FutureProvider.autoDispose<List<Warehouse>>(
  (ref) => ref.watch(inventoryRepositoryProvider).getWarehouses(),
);

/// Products for the pickers (the stock tab keeps its own, filtered list).
final stockProductsProvider = FutureProvider.autoDispose<List<Product>>(
  (ref) => ref.watch(getProductsProvider)(),
);

/// One product with its per-warehouse split.
final productDetailProvider =
    FutureProvider.autoDispose.family<Product, int>(
  (ref, id) => ref.watch(inventoryRepositoryProvider).getProduct(id),
);

/// What the register is filtered by. A record, so equal queries share one
/// cached result.
typedef StockMovementsQuery = ({int? productId, StockMovementType? type});

final stockMovementsProvider = FutureProvider.autoDispose
    .family<List<StockMovement>, StockMovementsQuery>(
  (ref, query) => ref.watch(inventoryRepositoryProvider).getStockMovements(
        productId: query.productId,
        type: query.type,
      ),
);

/// Everything a stock write can change: the product list and its KPIs, the
/// register, product details and the dashboard's low-stock count.
void invalidateStockViews(Ref ref) {
  // The stock tab refreshes in place, keeping its filter and search.
  unawaited(ref.read(inventoryControllerProvider.notifier).refresh());
  ref
    ..invalidate(stockProductsProvider)
    ..invalidate(productDetailProvider)
    ..invalidate(stockMovementsProvider)
    ..invalidate(warehousesProvider)
    ..invalidate(dashboardControllerProvider);
}

// -----------------------------------------------------------------------------
// Stock entry composer
// -----------------------------------------------------------------------------

class StockEntryState {
  const StockEntryState({
    required this.draft,
    this.isSaving = false,
    this.error,
    this.savedLines = 0,
    this.failedLineUid,
  });

  final StockEntryDraft draft;
  final bool isSaving;

  /// The last failure (typed `ApiException` from the server).
  final Object? error;

  /// Lines recorded so far in this session — they have left the draft.
  final int savedLines;

  /// The line the last save stopped at.
  final int? failedLineUid;

  StockEntryState copyWith({
    StockEntryDraft? draft,
    bool? isSaving,
    Object? error,
    bool clearError = false,
    int? savedLines,
    int? failedLineUid,
    bool clearFailed = false,
  }) =>
      StockEntryState(
        draft: draft ?? this.draft,
        isSaving: isSaving ?? this.isSaving,
        error: clearError ? null : (error ?? this.error),
        savedLines: savedLines ?? this.savedLines,
        failedLineUid: clearFailed ? null : (failedLineUid ?? this.failedLineUid),
      );
}

final stockEntryControllerProvider =
    NotifierProvider.autoDispose<StockEntryController, StockEntryState>(
  StockEntryController.new,
);

/// Builds one stock entry and records it, one movement per line.
///
/// Every line carries its own `Idempotency-Key`, kept for the whole session:
/// a line re-sent after a lost reply is applied once. When a line is refused
/// (not enough stock, say), the lines before it stay recorded and leave the
/// draft, so fixing that line and saving again never repeats them.
class StockEntryController extends AutoDisposeNotifier<StockEntryState> {
  final Map<int, String> _lineKeys = {};

  @override
  StockEntryState build() => StockEntryState(draft: StockEntryDraft.start());

  /// Seeds a fresh entry (called once by the screen).
  void start({required StockMovementType type, int? warehouseId}) {
    state = StockEntryState(
      draft: StockEntryDraft.start(type: type, warehouseId: warehouseId),
    );
  }

  void setType(StockMovementType type) =>
      _edit(state.draft.copyWith(type: type));

  void setWarehouse(int warehouseId) =>
      _edit(state.draft.copyWith(warehouseId: warehouseId));

  void setDate(DateTime date) => _edit(state.draft.copyWith(date: date));

  void setReference(String reference) =>
      _edit(state.draft.copyWith(reference: reference));

  void setNotes(String notes) => _edit(state.draft.copyWith(notes: notes));

  void addLine(StockEntryLine line) => _edit(state.draft.addLine(line));

  void replaceLine(int uid, StockEntryLine line) =>
      _edit(state.draft.replaceLine(uid, line));

  void removeLine(int uid) => _edit(state.draft.removeLine(uid));

  void _edit(StockEntryDraft draft) {
    if (state.isSaving) return;
    state = state.copyWith(draft: draft, clearError: true, clearFailed: true);
  }

  /// Records every line. True when all of them were accepted.
  Future<bool> save({Map<int, int> available = const {}}) async {
    if (state.isSaving) return false;
    final draft = state.draft;
    final warehouseId = draft.warehouseId;
    if (warehouseId == null || draft.problem(available: available) != null) {
      return false;
    }

    state = state.copyWith(isSaving: true, clearError: true, clearFailed: true);
    final repository = ref.read(inventoryRepositoryProvider);
    final pending = {for (final line in draft.lines) line.uid};
    var saved = state.savedLines;

    for (final line in draft.lines) {
      try {
        await repository.recordStockMovement(
          StockMovementRequest(
            typeCode: draft.type.code,
            productId: line.productId,
            warehouseId: warehouseId,
            quantity: line.quantity,
            // A receipt brings its cost; an issue leaves at the average.
            unitCost: draft.type.isIn ? line.unitCost : null,
            date: draft.date,
            reference: draft.reference,
            notes: draft.notes,
          ),
          idempotencyKey: _lineKeys.putIfAbsent(line.uid, newIdempotencyKey),
        );
      } catch (error) {
        state = StockEntryState(
          draft: draft.keepOnly(pending),
          error: error,
          savedLines: saved,
          failedLineUid: line.uid,
        );
        if (saved > 0) invalidateStockViews(ref);
        return false;
      }
      pending.remove(line.uid);
      saved++;
    }

    state = StockEntryState(draft: draft.keepOnly(const {}), savedLines: saved);
    invalidateStockViews(ref);
    return true;
  }
}

// -----------------------------------------------------------------------------
// Product composer
// -----------------------------------------------------------------------------

/// The outcome of saving a new product.
enum ProductSaveOutcome {
  /// Product (and opening stock, if any) recorded.
  saved,

  /// The product exists; its opening stock was refused. Retrying records
  /// only the stock.
  openingFailed,

  /// Nothing was recorded.
  failed,
}

final productComposerControllerProvider =
    AsyncNotifierProvider.autoDispose<ProductComposerController, Product?>(
  ProductComposerController.new,
);

/// Creates a product, then — if asked — records its opening balance as a
/// first receipt. A retry after the second step failed does not create the
/// product twice.
class ProductComposerController extends AutoDisposeAsyncNotifier<Product?> {
  final String _productKey = newIdempotencyKey();
  final String _openingKey = newIdempotencyKey();
  Product? _created;

  @override
  Future<Product?> build() async => null;

  /// The product already on the server, once the first step succeeded.
  Product? get created => _created;

  Future<ProductSaveOutcome> submit(
    NewProduct product, {
    required String openingNote,
  }) async {
    if (state.isLoading) return ProductSaveOutcome.failed;
    state = const AsyncLoading();
    final repository = ref.read(inventoryRepositoryProvider);

    try {
      _created ??= await repository.createProduct(
        product,
        idempotencyKey: _productKey,
      );
    } catch (error, stack) {
      state = AsyncError(error, stack);
      return ProductSaveOutcome.failed;
    }

    final created = _created!;
    final productId = created.numericId;
    final warehouseId = product.openingWarehouseId;
    if (product.hasOpeningStock && productId != null && warehouseId != null) {
      try {
        await repository.recordStockMovement(
          StockMovementRequest(
            typeCode: StockMovementType.stockIn.code,
            productId: productId,
            warehouseId: warehouseId,
            quantity: product.openingQuantity,
            unitCost: product.costPrice,
            date: DateTime.now(),
            reference: 'OPENING',
            notes: openingNote,
          ),
          idempotencyKey: _openingKey,
        );
      } catch (error, stack) {
        state = AsyncError(error, stack);
        invalidateStockViews(ref);
        return ProductSaveOutcome.openingFailed;
      }
    }

    state = AsyncData(created);
    invalidateStockViews(ref);
    return ProductSaveOutcome.saved;
  }
}
