import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/di/app_dependencies.dart';
import 'package:saudiaaaa/features/inventory/data/repositories/inventory_repository_impl.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/repositories/inventory_repository.dart';
import 'package:saudiaaaa/features/inventory/domain/usecases/get_products.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => InventoryRepositoryImpl(ref.watch(apiServiceProvider)),
);

final getProductsProvider = Provider<GetProducts>(
  (ref) => GetProducts(ref.watch(inventoryRepositoryProvider)),
);

/// The stock filter chips above the product list.
enum StockFilter { all, low, out }

class InventoryState {
  const InventoryState({
    required this.products,
    required this.summary,
    this.searchQuery = '',
    this.filter = StockFilter.all,
  });

  final List<Product> products;
  final InventorySummary summary;
  final String searchQuery;
  final StockFilter filter;

  List<Product> get filteredProducts {
    var result = switch (filter) {
      StockFilter.all => products,
      StockFilter.low => products
          .where((p) => p.tracksStock && p.status == StockStatus.lowStock)
          .toList(),
      StockFilter.out => products
          .where((p) => p.tracksStock && p.status == StockStatus.outOfStock)
          .toList(),
    };
    if (searchQuery.isEmpty) return result;
    final q = searchQuery.toLowerCase();
    result = result
        .where(
          (p) =>
              p.name.toLowerCase().contains(q) ||
              p.nameAr.contains(searchQuery) ||
              p.sku.toLowerCase().contains(q) ||
              p.category.toLowerCase().contains(q),
        )
        .toList();
    return result;
  }

  /// Counts for the filter chips.
  int count(StockFilter f) => switch (f) {
        StockFilter.all => products.length,
        StockFilter.low => products
            .where((p) => p.tracksStock && p.status == StockStatus.lowStock)
            .length,
        StockFilter.out => products
            .where((p) => p.tracksStock && p.status == StockStatus.outOfStock)
            .length,
      };

  InventoryState copyWith({
    List<Product>? products,
    InventorySummary? summary,
    String? searchQuery,
    StockFilter? filter,
  }) {
    return InventoryState(
      products: products ?? this.products,
      summary: summary ?? this.summary,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
    );
  }
}

final inventoryControllerProvider =
    AsyncNotifierProvider<InventoryController, InventoryState>(
  InventoryController.new,
);

class InventoryController extends AsyncNotifier<InventoryState> {
  Future<InventoryState> _load({
    String searchQuery = '',
    StockFilter filter = StockFilter.all,
  }) async {
    final products = await ref.read(getProductsProvider)();
    return InventoryState(
      products: products,
      summary: InventorySummary.from(products),
      searchQuery: searchQuery,
      filter: filter,
    );
  }

  @override
  Future<InventoryState> build() => _load();

  void setSearch(String query) {
    state = state.whenData((data) => data.copyWith(searchQuery: query));
  }

  void setFilter(StockFilter filter) {
    state = state.whenData((data) => data.copyWith(filter: filter));
  }

  Future<void> refresh() async {
    final previous = state.valueOrNull;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _load(
        searchQuery: previous?.searchQuery ?? '',
        filter: previous?.filter ?? StockFilter.all,
      ),
    );
  }
}
