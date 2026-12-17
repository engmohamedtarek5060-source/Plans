import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';
import 'package:saudiaaaa/features/dashboard/data/models/dashboard_stats_model.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_detail_model.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_model.dart';

void main() {
  late DemoBackend backend;

  setUp(() => backend = DemoBackend(now: DateTime(2026, 10, 15, 12)));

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

  String login(String email) {
    final r = send(
      null,
      'POST',
      '/auth/login',
      body: {'email': email, 'password': kDemoAccountPassword},
    );
    expect(r.status, 200, reason: email);
    return AuthSessionModel.fromJson(asMap(r.body)).accessToken;
  }

  List<Map<String, dynamic>> invoices(String token) =>
      asListResponse(send(token, 'GET', '/sales/invoices').body);

  Map<String, dynamic> firstWhere(
    List<Map<String, dynamic>> rows,
    bool Function(Map<String, dynamic>) where,
  ) =>
      rows.firstWhere(where);

  group('auth', () {
    test('every demo account signs in with a supported role', () {
      for (final account in kDemoAccounts) {
        final r = send(
          null,
          'POST',
          '/auth/login',
          body: {'email': account.email, 'password': kDemoAccountPassword},
        );
        expect(r.status, 200, reason: account.email);
        final session = AuthSessionModel.fromJson(asMap(r.body));
        expect(session.accessToken, isNotEmpty);
        expect(
          session.user.accountRole.isSupported,
          isTrue,
          reason: account.email,
        );
      }
    });

    test('the owner is recognised as owner', () {
      final r = send(
        null,
        'POST',
        '/auth/login',
        body: {'email': 'owner@demo.plans', 'password': kDemoAccountPassword},
      );
      expect(AuthSessionModel.fromJson(asMap(r.body)).user.access.isOwner, isTrue);
    });

    test('a wrong password is refused', () {
      final r = send(
        null,
        'POST',
        '/auth/login',
        body: {'email': 'owner@demo.plans', 'password': 'nope'},
      );
      expect(r.status, 401);
    });

    test('the public CFO demo sign-in works in demo mode', () {
      final r = send(
        null,
        'POST',
        '/auth/login',
        body: {'email': 'cfo@plansksa.cloud', 'password': 'CfoDemo@2026'},
      );
      expect(r.status, 200);
    });

    test('a call without a token is 401', () {
      expect(send(null, 'GET', '/sales/invoices').status, 401);
      expect(send('garbage', 'GET', '/auth/me').status, 401);
    });
  });

  group('data parses with the app models', () {
    test('invoices, detail and dashboard', () {
      final token = login('owner@demo.plans');
      final rows = invoices(token);
      expect(rows.length, greaterThanOrEqualTo(20));
      final parsed = rows.map(InvoiceModel.fromJson).toList();
      expect(parsed.every((i) => i.amount != 0), isTrue);
      expect(
        parsed.map((i) => i.documentState).toSet(),
        containsAll([
          DocumentState.draft,
          DocumentState.submitted,
          DocumentState.approved,
          DocumentState.rejected,
          DocumentState.posted,
          DocumentState.cancelled,
          DocumentState.reversed,
        ]),
      );

      final id = asInt(rows.first['id']);
      final detail = send(token, 'GET', '/sales/invoices/$id');
      expect(detail.status, 200);
      final d = InvoiceDetailModel.fromJson(asMap(detail.body));
      expect(d.lines, isNotEmpty);
      expect(d.total, closeTo(d.subtotal + d.vatAmount, 0.05));

      final kpis = DashboardKpisModel.fromJson(
        asMap(send(token, 'GET', '/reports/dashboard').body),
      );
      expect(kpis.customerCount, 8);
      expect(kpis.productCount, 10);
      expect(kpis.lowStockCount, greaterThan(0));
    });
  });

  group('invoice workflow', () {
    test('accountant creates and submits, cannot approve own; CFO approves '
        'and posts', () {
      final accountant = login('accountant@demo.plans');
      final created = send(
        accountant,
        'POST',
        '/sales/invoices',
        body: {
          'customerId': 1,
          'date': '2026-10-15T00:00:00.000Z',
          'dueDate': '2026-11-14T00:00:00.000Z',
          'lines': [
            {
              'productId': 1,
              'description': 'Cement',
              'quantity': 10,
              'unitPrice': 20,
            },
          ],
        },
      );
      expect(created.status, 201);
      final body = asMap(created.body);
      final id = asInt(body['id']);
      expect(body['status'], 'DRAFT');
      // 10 × 20 = 200 + 15% VAT.
      expect(asDouble(body['total']), 230);

      expect(
        send(accountant, 'POST', '/sales/invoices/$id/submit').status,
        200,
      );
      expect(
        send(accountant, 'POST', '/sales/invoices/$id/approve').status,
        403,
        reason: 'no self-approval',
      );

      final cfo = login('cfo@demo.plans');
      expect(send(cfo, 'POST', '/sales/invoices/$id/approve').status, 200);
      expect(send(cfo, 'POST', '/sales/invoices/$id/post').status, 200);
      final after = asMap(send(cfo, 'GET', '/sales/invoices/$id').body);
      expect(after['status'], 'POSTED');
      expect(
        send(cfo, 'DELETE', '/sales/invoices/$id').status,
        403,
        reason: 'a posted invoice is never deleted',
      );
    });

    test('reject and reverse need a reason', () {
      final owner = login('owner@demo.plans');
      final rows = invoices(owner);
      final submitted = firstWhere(rows, (i) => i['status'] == 'SUBMITTED');
      final sid = asInt(submitted['id']);
      expect(send(owner, 'POST', '/sales/invoices/$sid/reject').status, 400);
      expect(
        send(
          owner,
          'POST',
          '/sales/invoices/$sid/reject',
          body: {'reason': 'Wrong price'},
        ).status,
        200,
      );

      final posted = firstWhere(rows, (i) => i['status'] == 'POSTED');
      final pid = asInt(posted['id']);
      final before = invoices(owner).length;
      expect(
        send(
          owner,
          'POST',
          '/sales/invoices/$pid/reverse',
          body: {'reason': 'Duplicate'},
        ).status,
        200,
      );
      expect(invoices(owner).length, before + 1, reason: 'reversal document');
    });

    test('the manager is held to the approval limit and the branch', () {
      final manager = login('manager@demo.plans');
      final rows = invoices(manager)
          .where((i) => i['status'] == 'SUBMITTED')
          .toList();
      final large = firstWhere(
        rows,
        (i) => asDouble(i['total']) > 50000 && i['branchId'] == 1,
      );
      final otherBranch = firstWhere(rows, (i) => i['branchId'] == 2);
      final small = firstWhere(
        rows,
        (i) => asDouble(i['total']) <= 50000 && i['branchId'] == 1,
      );

      expect(
        send(manager, 'POST', '/sales/invoices/${large['id']}/approve').status,
        403,
      );
      expect(
        send(
          manager,
          'POST',
          '/sales/invoices/${otherBranch['id']}/approve',
        ).status,
        403,
      );
      expect(
        send(manager, 'POST', '/sales/invoices/${small['id']}/approve').status,
        200,
      );
    });

    test('the system admin does not approve money', () {
      final admin = login('admin@demo.plans');
      final submitted =
          firstWhere(invoices(admin), (i) => i['status'] == 'SUBMITTED');
      expect(
        send(
          admin,
          'POST',
          '/sales/invoices/${submitted['id']}/approve',
        ).status,
        403,
      );
    });

    test('a re-sent create with the same key creates one invoice', () {
      final accountant = login('accountant@demo.plans');
      final before = invoices(accountant).length;
      final body = {
        'customerId': 2,
        'date': '2026-10-15T00:00:00.000Z',
        'dueDate': '2026-11-14T00:00:00.000Z',
        'lines': [
          {'description': 'Service', 'quantity': 1, 'unitPrice': 100},
        ],
      };
      final a = send(accountant, 'POST', '/sales/invoices', body: body, key: 'k1');
      final b = send(accountant, 'POST', '/sales/invoices', body: body, key: 'k1');
      expect(asMap(a.body)['id'], asMap(b.body)['id']);
      expect(invoices(accountant).length, before + 1);
    });
  });

  group('roles', () {
    test('the viewer reads but cannot write', () {
      final viewer = login('viewer@demo.plans');
      expect(send(viewer, 'GET', '/sales/invoices').status, 200);
      expect(
        send(
          viewer,
          'POST',
          '/sales/invoices',
          body: {
            'customerId': 1,
            'lines': [
              {'description': 'x', 'quantity': 1, 'unitPrice': 1},
            ],
          },
        ).status,
        403,
      );
    });

    test('the employee sees only their own claims and files for themselves',
        () {
      final employee = login('employee@demo.plans');
      expect(send(employee, 'GET', '/sales/invoices').status, 403);

      final claims =
          asListResponse(send(employee, 'GET', '/hr/expense-claims').body);
      expect(claims, isNotEmpty);
      expect(claims.every((c) => c['employeeId'] == 3), isTrue);

      final staff = asListResponse(send(employee, 'GET', '/hr/employees').body);
      expect(staff.map((e) => e['id']).toList(), [3]);

      Map<String, dynamic> claimFor(int employeeId) => {
            'employeeId': employeeId,
            'date': '2026-10-15T00:00:00.000Z',
            'lines': [
              {
                'category': 'TRAVEL',
                'date': '2026-10-15T00:00:00.000Z',
                'description': 'Taxi',
                'amount': 45,
              },
            ],
          };
      expect(
        send(employee, 'POST', '/hr/expense-claims', body: claimFor(3)).status,
        201,
      );
      expect(
        send(employee, 'POST', '/hr/expense-claims', body: claimFor(1)).status,
        403,
      );
    });

    test('CFO 360 is only on for accounts that have it', () {
      final cfo = login('cfo@demo.plans');
      final accountant = login('accountant@demo.plans');
      expect(send(cfo, 'GET', '/cfo360/platform/overview').status, 200);
      expect(
        send(accountant, 'GET', '/cfo360/platform/overview').status,
        403,
      );
      final modules =
          asMap(send(accountant, 'GET', '/system-builder/my-modules').body);
      expect(modules['slugs'], isNot(contains('cfo360')));
    });
  });

  test('notifications page and mark all read', () {
    final owner = login('owner@demo.plans');
    final count = asMap(
      send(owner, 'GET', '/notifications/unread-count').body,
    )['count'];
    expect(count, greaterThan(0));
    expect(send(owner, 'POST', '/notifications/read-all').status, 200);
    expect(
      asMap(send(owner, 'GET', '/notifications/unread-count').body)['count'],
      0,
    );
  });
}
