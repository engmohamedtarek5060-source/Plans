import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_draft.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';
import 'package:saudiaaaa/features/inventory/data/models/stock_movement_model.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_entry_draft.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/unit_of_measure.dart';

/// The composers' pure logic: building, merging and checking a stock entry
/// and a multi-line expense claim, and what they send.
void main() {
  final today = DateTime(2026, 10, 15, 12);

  StockEntryLine line(int productId, int quantity, [double cost = 10]) =>
      StockEntryLine(
        uid: 0,
        productId: productId,
        productName: 'P$productId',
        productNameAr: 'ص$productId',
        sku: 'SKU-$productId',
        quantity: quantity,
        unitCost: cost,
      );

  group('StockEntryDraft', () {
    test('numbers its lines and totals them', () {
      final draft = StockEntryDraft.start(warehouseId: 1, date: today)
          .addLine(line(1, 10, 2.5))
          .addLine(line(2, 4, 100));
      expect(draft.lines.map((l) => l.uid), [1, 2]);
      expect(draft.totalQuantity, 14);
      expect(draft.totalValue, 425);
      expect(draft.problem(), isNull);
    });

    test('the same product twice becomes one line', () {
      final draft = StockEntryDraft.start(warehouseId: 1, date: today)
          .addLine(line(1, 10, 2))
          .addLine(line(1, 5, 3));
      expect(draft.lines, hasLength(1));
      expect(draft.lines.single.quantity, 15);
      expect(draft.lines.single.unitCost, 3);
    });

    test('editing a line onto another product merges them', () {
      var draft = StockEntryDraft.start(warehouseId: 1, date: today)
          .addLine(line(1, 10))
          .addLine(line(2, 4));
      draft = draft.replaceLine(2, line(1, 1));
      expect(draft.lines, hasLength(1));
      expect(draft.lines.single.quantity, 11);
    });

    test('says what is missing', () {
      expect(
        StockEntryDraft.start(date: today).problem(),
        StockEntryProblem.noWarehouse,
      );
      expect(
        StockEntryDraft.start(warehouseId: 1, date: today).problem(),
        StockEntryProblem.noLines,
      );
      expect(
        StockEntryDraft.start(warehouseId: 1, date: today)
            .addLine(line(1, 0))
            .problem(),
        StockEntryProblem.invalidLine,
      );
    });

    test('an issue larger than the warehouse holds is caught', () {
      final draft = StockEntryDraft.start(
        type: StockMovementType.stockOut,
        warehouseId: 1,
        date: today,
      ).addLine(line(1, 10));
      expect(draft.problem(available: {1: 9}), StockEntryProblem.exceedsStock);
      expect(draft.problem(available: {1: 10}), isNull);
      // Unknown quantity: the server decides.
      expect(draft.problem(), isNull);
      // A receipt is never limited by what is there.
      expect(
        draft.copyWith(type: StockMovementType.stockIn).problem(
          available: {1: 0},
        ),
        isNull,
      );
    });

    test('keepOnly leaves the lines still to record', () {
      final draft = StockEntryDraft.start(warehouseId: 1, date: today)
          .addLine(line(1, 1))
          .addLine(line(2, 1))
          .addLine(line(3, 1));
      expect(draft.keepOnly({2, 3}).lines.map((l) => l.productId), [2, 3]);
    });
  });

  group('StockMovementPayload', () {
    test('sends the calendar day and leaves out what is empty', () {
      final json = StockMovementPayload.toJson(
        StockMovementRequest(
          typeCode: 'OUT',
          productId: 7,
          warehouseId: 2,
          quantity: 3,
          date: DateTime(2026, 10, 15, 23, 30),
          reference: '  ',
        ),
      );
      expect(json, {
        'productId': 7,
        'warehouseId': 2,
        'type': 'OUT',
        'quantity': 3,
        'date': '2026-10-15T00:00:00.000Z',
      });
    });

    test('a receipt carries its cost and reference', () {
      final json = StockMovementPayload.toJson(
        StockMovementRequest(
          typeCode: 'IN',
          productId: 1,
          warehouseId: 1,
          quantity: 10,
          unitCost: 17.5,
          date: today,
          reference: 'GRN-1',
          notes: 'From supplier',
        ),
      );
      expect(json['unitCost'], 17.5);
      expect(json['reference'], 'GRN-1');
      expect(json['notes'], 'From supplier');
    });
  });

  group('StockMovementModel', () {
    test("reads the website register's row shape", () {
      final m = StockMovementModel.fromJson({
        'id': 1,
        'date': '2026-01-14',
        'type': 'IN',
        'reference': 'SPEC-GRN-0001',
        'quantity': '480',
        'unitCost': '17.5',
        'notes': 'Goods receipt',
        'warehouse': {'name': 'Main store — Riyadh'},
      });
      expect(m.type, StockMovementType.stockIn);
      expect(m.quantity, 480);
      expect(m.value, 8400);
      expect(m.number, 'SPEC-GRN-0001');
      expect(m.warehouseLabel(true), 'Main store — Riyadh');
    });

    test('maps other spellings of the direction', () {
      expect(
        StockMovementType.tryFromCode('transfer_out'),
        StockMovementType.stockOut,
      );
      expect(
        StockMovementType.tryFromCode('RECEIPT'),
        StockMovementType.stockIn,
      );
      expect(StockMovementType.tryFromCode('???'), isNull);
    });
  });

  test('unit labels fall back to the code', () {
    expect(UnitOfMeasure.labelFor('M2', true), 'م²');
    expect(UnitOfMeasure.labelFor('PALLET', false), 'PALLET');
    expect(UnitOfMeasure.labelFor(null, true), 'حبة');
  });

  test('NewProduct opening stock and margin', () {
    const product = NewProduct(
      name: 'x',
      category: 'c',
      costPrice: 75,
      sellingPrice: 100,
      openingQuantity: 10,
      openingWarehouseId: 1,
    );
    expect(product.hasOpeningStock, isTrue);
    expect(product.margin, closeTo(0.25, 1e-9));
    const service = NewProduct(
      name: 'x',
      category: 'c',
      costPrice: 0,
      sellingPrice: 100,
      tracksStock: false,
      openingQuantity: 10,
      openingWarehouseId: 1,
    );
    expect(service.hasOpeningStock, isFalse);
  });

  group('ExpenseDraft', () {
    ExpenseDraftLine expenseLine(
      ExpenseCategory category,
      double amount, {
      String text = 'Item',
      DateTime? date,
    }) =>
        ExpenseDraftLine(
          uid: 0,
          category: category,
          description: text,
          amount: amount,
          date: date ?? today,
        );

    test('adds, duplicates and removes lines; totals follow', () {
      var draft = ExpenseDraft.start(employeeId: 3, today: today)
          .addLine(expenseLine(ExpenseCategory.travel, 850))
          .addLine(expenseLine(ExpenseCategory.meals, 120));
      draft = draft.duplicateLine(2);
      expect(draft.lines.map((l) => l.uid), [1, 2, 3]);
      expect(draft.total, 1090);
      draft = draft.removeLine(1);
      expect(draft.total, 240);
      expect(draft.totalsByCategory.single, (ExpenseCategory.meals, 240.0));
    });

    test('totals by category, largest first', () {
      final draft = ExpenseDraft.start(employeeId: 3, today: today)
          .addLine(expenseLine(ExpenseCategory.meals, 100))
          .addLine(expenseLine(ExpenseCategory.travel, 300))
          .addLine(expenseLine(ExpenseCategory.meals, 250));
      expect(draft.totalsByCategory.map((r) => r.$1), [
        ExpenseCategory.meals,
        ExpenseCategory.travel,
      ]);
      expect(draft.totalsByCategory.first.$2, 350);
    });

    test('says what is missing', () {
      expect(
        ExpenseDraft.start(today: today).problem(today: today),
        ExpenseDraftProblem.noEmployee,
      );
      expect(
        ExpenseDraft.start(employeeId: 1, today: today).problem(today: today),
        ExpenseDraftProblem.noLines,
      );
      expect(
        ExpenseDraft.start(employeeId: 1, today: today)
            .addLine(expenseLine(ExpenseCategory.other, 10, text: 'x'))
            .problem(today: today),
        ExpenseDraftProblem.invalidLine,
      );
      expect(
        ExpenseDraft.start(employeeId: 1, today: today)
            .addLine(
              expenseLine(
                ExpenseCategory.other,
                10,
                date: today.add(const Duration(days: 1)),
              ),
            )
            .problem(today: today),
        ExpenseDraftProblem.futureDate,
      );
    });

    test('the payload has every line; the purpose defaults to line 1', () {
      final expense = ExpenseDraft.start(employeeId: 4, today: today)
          .addLine(expenseLine(ExpenseCategory.supplies, 275, text: ' Paper '))
          .addLine(expenseLine(ExpenseCategory.communication, 100))
          .toNewExpense();
      expect(expense.employeeId, 4);
      expect(expense.lines, hasLength(2));
      expect(expense.description, 'Paper');
      expect(expense.lines.first.description, 'Paper');
      expect(expense.total, 375);
    });
  });

  test('expense statuses map onto the reference machine', () {
    expect(ExpenseStatus.fromCode('pending'), ExpenseStatus.pending);
    expect(ExpenseStatus.fromCode('PAID'), ExpenseStatus.reimbursed);
    expect(ExpenseStatus.fromCode('weird'), ExpenseStatus.unknown);
  });
}
