import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/network/api_service.dart';
import 'package:saudiaaaa/features/pos/data/models/pos_receipt_model.dart';
import 'package:saudiaaaa/features/pos/data/models/pos_sale_payload.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/repositories/pos_repository.dart';

class PosRepositoryImpl implements PosRepository {
  const PosRepositoryImpl(this._api);

  final ApiService _api;

  @override
  Future<PosReceipt> checkout(
    PosSaleRequest request, {
    required String idempotencyKey,
  }) async {
    final json = await _api.postObject(
      ApiEndpoints.posSales,
      body: PosSalePayload.toJson(request),
      idempotencyKey: idempotencyKey,
    );
    final receipt = PosReceiptModel.fromJson(json);
    if (receipt.id <= 0) {
      // Charged, but the reply carried no receipt: today's sales list will
      // still show it once refreshed.
      throw ApiException.malformed('Checkout returned no receipt');
    }
    return receipt;
  }

  @override
  Future<List<PosReceipt>> salesSince(DateTime from) async {
    final rows = await _api.getList(
      ApiEndpoints.posSales,
      query: {'from': from.toUtc().toIso8601String()},
    );
    return rows.map(PosReceiptModel.fromJson).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }
}
