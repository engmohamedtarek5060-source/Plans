import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/actions/erp_action_registry.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_payload.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_detail.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_draft.dart';
import 'package:saudiaaaa/features/sales/domain/repositories/sales_repository.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/invoice_actions_controller.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/invoice_composer_controller.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

/// Records calls and lets the test hold a request "in flight".
class _FakeSalesRepository implements SalesRepository {
  final creates = <String>[];
  final actions = <(int, ErpAction, String)>[];
  Completer<void>? gate;

  @override
  Future<List<Invoice>> getInvoices() async => const [];

  @override
  Future<InvoiceDetail> getInvoice(int id) => throw UnimplementedError();

  @override
  Future<List<CustomerOption>> getCustomers() async => const [];

  @override
  Future<int> createInvoice(
    InvoiceDraft draft, {
    required String idempotencyKey,
  }) async {
    creates.add(idempotencyKey);
    await gate?.future;
    return 42;
  }

  @override
  Future<void> updateInvoice(int id, InvoiceDraft draft) async {}

  @override
  Future<void> deleteInvoice(int id) async {}

  @override
  Future<void> runInvoiceAction(
    int id,
    ErpAction action, {
    String? reason,
    required String idempotencyKey,
  }) async {
    actions.add((id, action, idempotencyKey));
    await gate?.future;
  }
}

InvoiceDraft _validDraft() => InvoiceDraft.empty().copyWith(
      customerId: 7,
      lines: const [
        InvoiceDraftLine(description: 'Item', quantity: 2, unitPrice: 50),
      ],
    );

void main() {
  late _FakeSalesRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = _FakeSalesRepository();
    container = ProviderContainer(
      overrides: [salesRepositoryProvider.overrideWithValue(repo)],
    );
  });

  tearDown(() => container.dispose());

  group('Invoice Composer', () {
    test('pressing Save twice creates one invoice', () async {
      final sub = container.listen(invoiceComposerProvider(null), (_, _) {});
      final notifier = container.read(invoiceComposerProvider(null).notifier);
      for (final line in _validDraft().lines) {
        notifier.addLine(line);
      }
      notifier.setCustomer(const CustomerOption(id: 7, name: 'C'));

      repo.gate = Completer<void>();
      final first = notifier.save();
      final second = notifier.save(); // same frame, still in flight
      repo.gate!.complete();

      expect((await first)?.invoiceId, 42);
      expect(await second, isNull);
      expect(repo.creates, hasLength(1));
      sub.close();
    });

    test('Save & submit creates the draft, then submits it — never posts',
        () async {
      final sub = container.listen(invoiceComposerProvider(null), (_, _) {});
      final notifier = container.read(invoiceComposerProvider(null).notifier);
      notifier
        ..setCustomer(const CustomerOption(id: 7, name: 'C'))
        ..addLine(_validDraft().lines.first);

      final result = await notifier.save(submit: true);

      expect(result?.submitted, isTrue);
      expect(repo.creates, hasLength(1));
      expect(repo.actions.map((a) => a.$2), [ErpAction.submit]);
      sub.close();
    });

    test('an incomplete draft is not sent', () async {
      final sub = container.listen(invoiceComposerProvider(null), (_, _) {});
      final result =
          await container.read(invoiceComposerProvider(null).notifier).save();
      expect(result, isNull);
      expect(repo.creates, isEmpty);
      sub.close();
    });
  });

  group('Invoice actions', () {
    test('pressing Post twice posts once', () async {
      final sub = container.listen(invoiceActionsProvider(5), (_, _) {});
      final notifier = container.read(invoiceActionsProvider(5).notifier);

      repo.gate = Completer<void>();
      final first = notifier.run(ErpAction.post);
      final second = notifier.run(ErpAction.post);
      repo.gate!.complete();
      await Future.wait([first, second]);

      expect(repo.actions, hasLength(1));
      expect(repo.actions.single.$2, ErpAction.post);
      sub.close();
    });
  });

  group('InvoicePayload', () {
    test('omits optional fields and never sends totals', () {
      final json = InvoicePayload.toJson(_validDraft());
      expect(json.keys, containsAll(['customerId', 'date', 'dueDate']));
      expect(json.containsKey('notes'), isFalse);
      expect(json.containsKey('total'), isFalse);
      final line = (json['lines'] as List).single as Map<String, dynamic>;
      expect(line.keys, ['description', 'quantity', 'unitPrice']);
    });

    test('dates are pinned to the chosen calendar day', () {
      final draft = _validDraft().copyWith(date: DateTime(2026, 10, 1));
      expect(
        InvoicePayload.toJson(draft)['date'],
        '2026-10-01T00:00:00.000Z',
      );
    });

    test('reads the created id from common reply shapes', () {
      expect(InvoicePayload.createdId({'id': 3}), 3);
      expect(
        InvoicePayload.createdId({
          'data': {'id': '4'},
        }),
        4,
      );
      expect(InvoicePayload.createdId(const {}), 0);
    });
  });

  group('action registry', () {
    test('"New invoice" resolves to the Composer, not the list (P0)', () {
      final create = appErpActionRegistry.resolve(
        ErpEntity.salesInvoice,
        ErpAction.create,
      );
      final list = appErpActionRegistry.resolve(
        ErpEntity.salesInvoice,
        ErpAction.list,
      );
      expect(create, isA<ScreenTarget>());
      expect(list, isA<ShellTabTarget>());
    });

    test('an unregistered CREATE resolves to nothing, never to a list', () {
      // Purchasing has no composer yet.
      expect(
        appErpActionRegistry.resolve(ErpEntity.purchaseOrder, ErpAction.create),
        isNull,
      );
    });

    test('"New product" and "Add stock" open composers, not lists', () {
      for (final entity in [ErpEntity.product, ErpEntity.stockMovement]) {
        expect(
          appErpActionRegistry.resolve(entity, ErpAction.create),
          isA<ScreenTarget>(),
          reason: entity.key,
        );
      }
    });

    test('server descriptors can only pick registered composers', () {
      final ok = ServerActionDescriptor.tryParse(
        {'code': 'CREATE', 'entity': 'sales-invoices', 'visible': false},
        appErpActionRegistry,
      );
      final rogue = ServerActionDescriptor.tryParse(
        {
          'code': 'CREATE',
          'entity': 'sales-invoices',
          'composer': 'sales-invoices:list',
        },
        appErpActionRegistry,
      );
      expect(ok?.visible, isFalse);
      expect(rogue, isNull);
    });
  });
}
