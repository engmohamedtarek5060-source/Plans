import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_service.dart';
import 'package:saudiaaaa/features/inventory/data/models/product_model.dart';
import 'package:saudiaaaa/features/inventory/data/models/stock_movement_model.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';
import 'package:saudiaaaa/features/inventory/domain/repositories/inventory_repository.dart';

class InventoryRepositoryImpl implements InventoryRepository {
  const InventoryRepositoryImpl(this._api);

  final ApiService _api;

  @override
  Future<List<Product>> getProducts() async {
    final rows = await _api.getList(ApiEndpoints.products);
    return rows.map(ProductModel.fromJson).toList();
  }

  @override
  Future<Product> getProduct(int id) async =>
      ProductModel.fromJson(await _api.getObject(ApiEndpoints.product(id)));

  @override
  Future<List<Warehouse>> getWarehouses() async {
    final rows = await _api.getList(ApiEndpoints.warehouses);
    final warehouses = rows
        .map(WarehouseModel.fromJson)
        .where((w) => w.id > 0 && w.isActive)
        .toList()
      // The default store first, then by id: the order people pick from.
      ..sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return a.id.compareTo(b.id);
      });
    return warehouses;
  }

  @override
  Future<List<StockMovement>> getStockMovements({
    int? productId,
    int? warehouseId,
    StockMovementType? type,
  }) async {
    final rows = await _api.getList(
      ApiEndpoints.stockMovements,
      query: <String, dynamic>{
        'productId': ?productId,
        'warehouseId': ?warehouseId,
        if (type != null) 'type': type.code,
      },
    );
    var movements = rows.map(StockMovementModel.fromJson).toList();
    // Filtered again here in case the server ignores a query parameter.
    if (productId != null) {
      movements = movements.where((m) => m.productId == productId).toList();
    }
    if (type != null) {
      movements = movements.where((m) => m.type == type).toList();
    }
    return movements
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });
  }

  @override
  Future<void> recordStockMovement(
    StockMovementRequest request, {
    required String idempotencyKey,
  }) async {
    await _api.postObject(
      ApiEndpoints.stockMovements,
      body: StockMovementPayload.toJson(request),
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<Product> createProduct(
    NewProduct product, {
    required String idempotencyKey,
  }) async {
    final created = await _api.postObject(
      ApiEndpoints.products,
      body: NewProductPayload.toJson(product),
      idempotencyKey: idempotencyKey,
    );
    return ProductModel.fromJson(created);
  }
}
