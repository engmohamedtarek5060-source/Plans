import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/repositories/pos_repository.dart';

/// A sale broke a till rule before it reached the server.
class PosRuleViolation implements Exception {
  const PosRuleViolation(this.problem);

  final PosProblem problem;

  @override
  String toString() => 'PosRuleViolation($problem)';
}

/// Rings up a sale — but only one the till's own rules accept, whichever
/// screen calls it. The server stays the authority and re-checks everything.
class CheckoutSale {
  const CheckoutSale(this._repository);

  final PosRepository _repository;

  /// Throws [PosRuleViolation] for a sale that must not be sent, and the
  /// repository's `ApiException` when the server refuses it.
  Future<PosReceipt> call(
    PosSaleRequest request, {
    required String idempotencyKey,
  }) {
    final problem = request.problem;
    if (problem != null) {
      return Future<PosReceipt>.error(PosRuleViolation(problem));
    }
    return _repository.checkout(request, idempotencyKey: idempotencyKey);
  }
}
