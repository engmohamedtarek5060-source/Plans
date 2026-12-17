import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';

/// GET /inventory/products -> bare JSON array.
///
/// Verified shape:
/// ```
/// {id:int, sku:String, name:String, nameAr:String, category:String,
///  costPrice:"5.5", sellingPrice:"12.75", reorderPoint:"20",
///  safetyStock:"0", unitOfMeasure:String, isActive:bool,
///  stockLevel:num,  // computed by the backend, real number
///  _count:{stockMovements:int}}
/// ```
/// `GET /inventory/products/{id}` may add
/// `byWarehouse:[{warehouseId, warehouseName, quantity}]` (the shape the
/// website's stock reports read).
class ProductModel {
  const ProductModel._();

  static Product fromJson(Map<String, dynamic> json) {
    final name = asString(json['name']);

    return Product(
      id: asString(json['id']),
      name: name,
      // nameAr is genuinely present on products; fall back to the English name
      // so an Arabic UI never renders a blank row.
      nameAr: asString(json['nameAr'], fallback: name),
      sku: asString(json['sku']),
      // stockLevel is computed server-side and can be absent on some rows.
      quantity: asInt(json['stockLevel']),
      // reorderPoint is the "low stock" threshold the alerts endpoint uses.
      minQuantity: asInt(json['reorderPoint']),
      unitPrice: asDouble(json['sellingPrice']),
      category: asString(json['category']),
      categoryAr: asString(json['category']),
      costPrice: asDouble(json['costPrice']),
      unitOfMeasure: asString(json['unitOfMeasure']),
      isActive: asBool(json['isActive'], fallback: true),
      tracksStock: asBool(json['trackInventory'], fallback: true),
      byWarehouse: [
        for (final row in asMapList(json['byWarehouse']))
          WarehouseStock(
            warehouseId: asInt(row['warehouseId']),
            name: asString(row['warehouseName']),
            nameAr: asString(
              row['warehouseNameAr'],
              fallback: asString(row['warehouseName']),
            ),
            quantity: asInt(row['quantity']),
          ),
      ],
    );
  }
}

/// Serialises a [NewProduct] for `POST /inventory/products`.
///
/// Optional fields are left out rather than sent empty: this backend's DTOs
/// reject unknown or malformed properties outright.
class NewProductPayload {
  const NewProductPayload._();

  static Map<String, dynamic> toJson(NewProduct product) {
    final nameAr = product.nameAr.trim();
    final sku = product.sku.trim();
    final unit = product.unitOfMeasure.trim();
    return <String, dynamic>{
      'name': product.name.trim(),
      if (nameAr.isNotEmpty) 'nameAr': nameAr,
      if (sku.isNotEmpty) 'sku': sku,
      'category': product.category.trim(),
      if (unit.isNotEmpty) 'unitOfMeasure': unit,
      'costPrice': product.costPrice,
      'sellingPrice': product.sellingPrice,
      'reorderPoint': product.reorderPoint,
      if (!product.tracksStock) 'trackInventory': false,
    };
  }
}
