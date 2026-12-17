import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';

abstract class PosRepository {
  /// Rings up one sale and returns its receipt.
  ///
  /// [idempotencyKey] makes a re-sent checkout (double tap, retry after a lost
  /// reply) charge the customer once.
  Future<PosReceipt> checkout(
    PosSaleRequest request, {
    required String idempotencyKey,
  });

  /// Receipts at or after [from], newest first.
  Future<List<PosReceipt>> salesSince(DateTime from);
}
