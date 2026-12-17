import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';

/// `GET /inventory/warehouses` -> bare JSON array.
class WarehouseModel {
  const WarehouseModel._();

  static Warehouse fromJson(Map<String, dynamic> json) {
    final name = asString(json['name']);
    return Warehouse(
      id: asInt(json['id']),
      name: name,
      nameAr: asString(json['nameAr'], fallback: name),
      code: asString(json['code']),
      location: asStringOrNull(json['location']),
      isDefault: asBool(json['isDefault']),
      isActive: asBool(json['isActive'], fallback: true),
      itemCount: json['itemCount'] == null ? null : asInt(json['itemCount']),
      stockValue:
          json['stockValue'] == null ? null : asDouble(json['stockValue']),
    );
  }
}

/// `GET /inventory/stock-movements` -> bare JSON array.
///
/// The row shape the website's stock-movement register reads:
/// ```
/// {id, date, type:"IN"|"OUT", reference, quantity:"480", unitCost:"17.5",
///  notes, warehouse:{name}, location, journalEntryId}
/// ```
/// plus, where the server includes them, `productId`, `warehouseId`,
/// `movementNumber` and an embedded `product`.
class StockMovementModel {
  const StockMovementModel._();

  static StockMovement fromJson(Map<String, dynamic> json) {
    final product = asMap(json['product']);
    final warehouse = asMap(json['warehouse']);
    final id = asInt(json['id']);
    final rawType = asString(json['type'] ?? json['movementType']);
    final type = StockMovementType.tryFromCode(rawType);
    final productName = asString(product['name']);
    final warehouseName = asString(warehouse['name']);
    final number = asStringOrNull(json['movementNumber']) ??
        asStringOrNull(json['reference']) ??
        '#$id';

    return StockMovement(
      id: id,
      number: number,
      date: asDate(json['date'] ?? json['createdAt']),
      type: type,
      rawType: rawType,
      productId: asInt(json['productId'] ?? product['id']),
      productName: productName,
      productNameAr: asString(product['nameAr'], fallback: productName),
      sku: asString(product['sku']),
      unitOfMeasure: asString(product['unitOfMeasure']),
      warehouseId: asInt(json['warehouseId'] ?? warehouse['id']),
      warehouseName: warehouseName,
      warehouseNameAr: asString(warehouse['nameAr'], fallback: warehouseName),
      // Some deployments sign the quantity instead of typing it.
      quantity: asDouble(json['quantity']).abs(),
      unitCost: asDouble(json['unitCost'] ?? json['cost']),
      reference: asStringOrNull(json['reference']),
      notes: asStringOrNull(json['notes']),
      createdByName: asStringOrNull(json['createdByName']) ??
          asStringOrNull(asMap(json['createdBy'])['name']),
    );
  }
}

/// Serialises a [StockMovementRequest] for `POST /inventory/stock-movements`.
///
/// Field names are the ones the website's register reads back (`type`,
/// `quantity`, `unitCost`, `reference`, `notes`, `date`) plus the two ids.
/// Optional fields are omitted, never sent as null: this backend's DTOs
/// reject unknown or malformed properties.
class StockMovementPayload {
  const StockMovementPayload._();

  /// The chosen calendar day as a UTC-midnight instant (see
  /// `NewExpensePayload`: a local midnight sent with `toUtc()` lands on the
  /// previous day in Riyadh).
  static String _isoDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).toIso8601String();

  static Map<String, dynamic> toJson(StockMovementRequest request) {
    final reference = request.reference?.trim();
    final notes = request.notes?.trim();
    final unitCost = request.unitCost;
    return <String, dynamic>{
      'productId': request.productId,
      'warehouseId': request.warehouseId,
      'type': request.typeCode,
      'quantity': request.quantity,
      'unitCost': ?unitCost,
      'date': _isoDay(request.date),
      if (reference != null && reference.isNotEmpty) 'reference': reference,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    };
  }
}
