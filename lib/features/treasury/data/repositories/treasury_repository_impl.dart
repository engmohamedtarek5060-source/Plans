import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/network/api_service.dart';
import 'package:saudiaaaa/features/treasury/data/models/bank_account_model.dart';
import 'package:saudiaaaa/features/treasury/domain/entities/bank_account.dart';
import 'package:saudiaaaa/features/treasury/domain/repositories/treasury_repository.dart';

class TreasuryRepositoryImpl implements TreasuryRepository {
  const TreasuryRepositoryImpl(this._api);

  final ApiService _api;

  /// Transactions are per-account, so a company with many accounts would mean
  /// many calls. Cap the fan-out; the screen only shows a short feed.
  static const _maxAccountsToScan = 5;
  static const _feedLimit = 8;

  /// How far back the "recent movements" feed looks.
  static const _feedWindow = Duration(days: 90);

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Future<List<BankAccount>> getAccounts() async {
    final rows = await _api.getList(ApiEndpoints.bankAccounts);
    return rows.map(BankAccountModel.fromJson).toList();
  }

  @override
  Future<List<BankTransaction>> getRecentTransactions(
    List<BankAccount> accounts,
  ) async {
    if (accounts.isEmpty) return const [];

    final scanned = accounts.take(_maxAccountsToScan).toList();

    // The spec lists `from`/`to` (and `status`) as query parameters. The date
    // window is sent explicitly so the feed never depends on a server-side
    // default. `status` is left out on purpose: its allowed values aren't
    // documented, and filtering by one would hide either reconciled or
    // unreconciled movements from the feed.
    final now = DateTime.now().toUtc();
    final query = <String, dynamic>{
      'from': _isoDate(now.subtract(_feedWindow)),
      'to': _isoDate(now),
    };

    ApiException? firstError;
    final perAccount = await Future.wait(
      scanned.map((account) async {
        try {
          final rows = await _api.getList(
            '${ApiEndpoints.bankAccounts}/${account.id}/transactions',
            query: query,
          );
          return rows.map(BankTransactionModel.fromJson).toList();
        } on ApiException catch (e) {
          // One unreadable account must not empty the whole feed…
          firstError ??= e;
          return const <BankTransaction>[];
        }
      }),
    );

    // …but if every account failed, that is an error the user must see, not
    // an empty feed that looks like "no transactions".
    final failedAll = firstError != null &&
        perAccount.every((rows) => identical(rows, const <BankTransaction>[]));
    if (failedAll) throw firstError!;

    final merged = perAccount.expand((e) => e).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return merged.take(_feedLimit).toList();
  }
}
