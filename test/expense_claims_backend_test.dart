import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';
import 'package:saudiaaaa/features/expenses/data/models/expense_model.dart';
import 'package:saudiaaaa/features/expenses/data/models/new_expense_payload.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_draft.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';

/// Multi-line expense claims through the local backend: filing with many
/// lines, reading them back, and the approve → pay out flow with its
/// segregation of duties.
void main() {
  final today = DateTime(2026, 10, 15, 12);
  late DemoBackend backend;

  setUp(() => backend = DemoBackend(now: today));

  DemoResponse send(
    String? token,
    String method,
    String path, {
    Object? body,
    String? key,
  }) =>
      backend.handle(
        DemoRequest(
          method: method,
          path: path,
          body: body,
          bearer: token,
          idempotencyKey: key,
        ),
      );

  String tokenFor(String email) {
    final r = send(
      null,
      'POST',
      '/auth/login',
      body: {'email': email, 'password': kDemoAccountPassword},
    );
    expect(r.status, 200, reason: email);
    return AuthSessionModel.fromJson(asMap(r.body)).accessToken;
  }

  /// A three-line trip for [employeeId], built the way the composer builds it.
  Map<String, dynamic> trip(int employeeId) {
    var draft = ExpenseDraft.start(employeeId: employeeId, today: today)
        .copyWith(purpose: 'Riyadh – Jeddah site visit');
    for (final (category, text, amount) in [
      (ExpenseCategory.travel, 'Flight', 850.0),
      (ExpenseCategory.accommodation, 'Hotel, 2 nights', 640.0),
      (ExpenseCategory.meals, 'Meals', 185.5),
    ]) {
      draft = draft.addLine(
        ExpenseDraftLine(
          uid: 0,
          category: category,
          description: text,
          amount: amount,
          date: today,
        ),
      );
    }
    expect(draft.problem(today: today), isNull);
    return NewExpensePayload.toJson(draft.toNewExpense());
  }

  test('a claim with three lines is filed, totalled and read back', () {
    final hr = tokenFor('hr@demo.plans');
    final r = send(hr, 'POST', '/hr/expense-claims', body: trip(6));
    expect(r.status, 201);
    final id = asInt(asMap(r.body)['id']);

    final claim = ExpenseModel.fromJson(
      asMap(send(hr, 'GET', '/hr/expense-claims/$id').body),
    );
    expect(claim.lines.length, 3);
    expect(claim.amount, closeTo(1675.5, 0.001));
    expect(claim.status, ExpenseStatus.pending);
    expect(claim.purpose, 'Riyadh – Jeddah site visit');
    expect(claim.lines.map((l) => l.categoryCode), [
      'TRAVEL',
      'ACCOMMODATION',
      'MEALS',
    ]);
    expect(claim.totalsByCategory.first.$2, 850);
    expect(claim.createdByName, isNotEmpty);
  });

  test('every seeded claim parses, most with several lines', () {
    final owner = tokenFor('owner@demo.plans');
    final claims =
        asListResponse(send(owner, 'GET', '/hr/expense-claims').body)
            .map(ExpenseModel.fromJson)
            .toList();
    expect(claims.length, greaterThanOrEqualTo(12));
    expect(claims.where((c) => c.lines.length > 1).length, greaterThan(6));
    for (final c in claims) {
      final sum = c.lines.fold<double>(0, (s, l) => s + l.amount);
      expect(c.amount, closeTo(sum, 0.001), reason: c.id);
      expect(c.status, isNot(ExpenseStatus.unknown), reason: c.id);
    }
    expect(claims.any((c) => c.status == ExpenseStatus.pending), isTrue);
  });

  test('the live DTO rules are enforced line by line', () {
    final hr = tokenFor('hr@demo.plans');
    Map<String, dynamic> withLine(Map<String, dynamic> line) => {
          'employeeId': 6,
          'date': '2026-10-15T00:00:00.000Z',
          'lines': [line],
        };
    const good = {
      'category': 'MEALS',
      'description': 'Lunch',
      'amount': 50,
      'date': '2026-10-15T00:00:00.000Z',
    };
    expect(
      send(hr, 'POST', '/hr/expense-claims', body: withLine({...good}))
          .status,
      201,
    );
    for (final bad in [
      {...good, 'category': 'FUEL'},
      {...good, 'description': 'x'},
      {...good, 'amount': 0},
      {...good, 'date': 'yesterday'},
    ]) {
      expect(
        send(hr, 'POST', '/hr/expense-claims', body: withLine(bad)).status,
        400,
        reason: '$bad',
      );
    }
  });

  test('approve then pay out: the money leaves the main account', () {
    final hr = tokenFor('hr@demo.plans');
    final cfo = tokenFor('cfo@demo.plans');
    final id = asInt(
      asMap(send(hr, 'POST', '/hr/expense-claims', body: trip(6)).body)['id'],
    );

    double mainBalance() => asDouble(
          asListResponse(send(cfo, 'GET', '/banking/accounts').body)
              .firstWhere((a) => a['id'] == 1)['currentBalance'],
        );
    final before = mainBalance();

    // Paying out before approval is not a valid step.
    expect(
      send(cfo, 'POST', '/hr/expense-claims/$id/reimburse').status,
      403,
    );
    expect(send(cfo, 'POST', '/hr/expense-claims/$id/approve').status, 200);
    final paid = send(cfo, 'POST', '/hr/expense-claims/$id/reimburse');
    expect(paid.status, 200);
    expect(ExpenseModel.fromJson(asMap(paid.body)).status,
        ExpenseStatus.reimbursed);
    expect(mainBalance(), closeTo(before - 1675.5, 0.01));

    // Done is done.
    expect(send(cfo, 'POST', '/hr/expense-claims/$id/approve').status, 403);
  });

  test('a rejection needs a reason and keeps it', () {
    final hr = tokenFor('hr@demo.plans');
    final owner = tokenFor('owner@demo.plans');
    final id = asInt(
      asMap(send(hr, 'POST', '/hr/expense-claims', body: trip(6)).body)['id'],
    );
    expect(send(owner, 'POST', '/hr/expense-claims/$id/reject').status, 400);
    final r = send(
      owner,
      'POST',
      '/hr/expense-claims/$id/reject',
      body: {'reason': 'No receipts attached'},
    );
    expect(r.status, 200);
    final claim = ExpenseModel.fromJson(asMap(r.body));
    expect(claim.status, ExpenseStatus.rejected);
    expect(claim.rejectionReason, 'No receipts attached');
  });

  test('nobody decides on a claim they filed or that is theirs', () {
    final hr = tokenFor('hr@demo.plans');
    final employee = tokenFor('employee@demo.plans');
    final manager = tokenFor('manager@demo.plans');

    // HR filed it: HR cannot approve it.
    final filedByHr = asInt(
      asMap(send(hr, 'POST', '/hr/expense-claims', body: trip(6)).body)['id'],
    );
    expect(
      send(hr, 'POST', '/hr/expense-claims/$filedByHr/approve').status,
      403,
    );
    // The manager can (within the limit).
    expect(
      send(manager, 'POST', '/hr/expense-claims/$filedByHr/approve').status,
      200,
    );

    // The employee files their own and can never decide on it.
    final own = asInt(
      asMap(send(employee, 'POST', '/hr/expense-claims', body: trip(3)).body)[
          'id'],
    );
    expect(
      send(employee, 'POST', '/hr/expense-claims/$own/approve').status,
      403,
    );
  });

  test('the employee sees their own claim and not the others', () {
    final employee = tokenFor('employee@demo.plans');
    final hr = tokenFor('hr@demo.plans');
    final someoneElse = asInt(
      asMap(send(hr, 'POST', '/hr/expense-claims', body: trip(6)).body)['id'],
    );
    expect(
      send(employee, 'GET', '/hr/expense-claims/$someoneElse').status,
      404,
    );
  });

  test('the admin and the viewer do not decide on money', () {
    final hr = tokenFor('hr@demo.plans');
    final id = asInt(
      asMap(send(hr, 'POST', '/hr/expense-claims', body: trip(6)).body)['id'],
    );
    for (final email in ['admin@demo.plans', 'viewer@demo.plans']) {
      expect(
        send(tokenFor(email), 'POST', '/hr/expense-claims/$id/approve')
            .status,
        403,
        reason: email,
      );
    }
  });
}
