import 'dart:convert';
import 'dart:math' show Random;

import 'package:crypto/crypto.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_cfo360_data.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';
import 'package:saudiaaaa/features/auth/domain/policies/login_policy.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';

/// One request as the demo backend sees it.
class DemoRequest {
  const DemoRequest({
    required this.method,
    required this.path,
    this.query = const {},
    this.body,
    this.bearer,
    this.idempotencyKey,
  });

  final String method;
  final String path;
  final Map<String, dynamic> query;
  final Object? body;
  final String? bearer;
  final String? idempotencyKey;
}

/// The answer: an HTTP status and a JSON body.
class DemoResponse {
  const DemoResponse(this.status, this.body);

  final int status;
  final Object? body;

  static DemoResponse ok(Object? body) => DemoResponse(200, body);

  static DemoResponse created(Object? body) => DemoResponse(201, body);

  static DemoResponse error(int status, String code, String message) =>
      DemoResponse(status, <String, dynamic>{
        'statusCode': status,
        'code': code,
        'message': message,
      });
}

/// A fake Plans backend for the demo mode.
///
/// It answers the same paths, with the same JSON shapes, as the real server
/// (`/auth`, `/sales`, `/inventory`, `/banking`, `/hr`, `/reports`,
/// `/notifications`, `/cfo360`), holds a sample company in memory, and
/// enforces the same rules the app shows: every write is checked with
/// [AccessPolicy], so a button the app hides is also refused here.
///
/// The data lives for as long as the app runs; restarting the app starts the
/// company afresh.
class DemoBackend {
  DemoBackend({DateTime? now})
      : _now = now ?? DateTime.now(),
        _clock = now == null ? DateTime.now : _frozenAt(now) {
    _seed();
  }

  /// The instance the app's demo mode talks to.
  static final DemoBackend instance = DemoBackend();

  /// When the sample company was seeded (and the "today" of its reports).
  final DateTime _now;

  /// The wall clock for things stamped as they happen (a till sale). Frozen at
  /// [_now] when a test passes one, so its results do not depend on the time.
  final DateTime Function() _clock;

  static DateTime Function() _frozenAt(DateTime moment) => () => moment;

  /// The users table: every account that can sign in (the sample personas
  /// and the client account), each with a salted SHA-256 of its password —
  /// never the password itself. Saved with the rest of the company.
  final List<Map<String, dynamic>> _users = [];
  final List<Map<String, dynamic>> _customers = [];
  final List<Map<String, dynamic>> _products = [];
  final List<Map<String, dynamic>> _invoices = [];
  final List<Map<String, dynamic>> _bankAccounts = [];
  final Map<int, List<Map<String, dynamic>>> _bankLines = {};
  final List<Map<String, dynamic>> _employees = [];
  final List<Map<String, dynamic>> _claims = [];
  final List<Map<String, dynamic>> _notifications = [];
  final Map<String, Set<String>> _readBy = {};
  final List<Map<String, dynamic>> _engagements = [];
  final List<Map<String, dynamic>> _posSales = [];
  final List<Map<String, dynamic>> _warehouses = [];

  /// The stock register, newest first. Per-warehouse quantities are derived
  /// from it; each product's `stockLevel` is the running total.
  final List<Map<String, dynamic>> _movements = [];

  /// Replies to writes, by `<user>:<Idempotency-Key>`: a re-sent request
  /// gets the first reply and has no second effect.
  final Map<String, DemoResponse> _replies = {};

  int _nextInvoiceId = 1;
  int _nextLineId = 1;
  int _nextBankLineId = 1;
  int _nextClaimId = 1;
  int _nextClaimLineId = 1;
  int _nextNotificationId = 1;
  int _nextEngagementId = 1;
  int _nextPosSaleId = 1;
  int _nextProductId = 1;
  int _nextWarehouseId = 1;
  int _nextMovementId = 1;

  /// Called after every write the backend accepted, so a persistence layer
  /// (`DemoDatabase`) can save the company. Never called for reads or for
  /// refused writes.
  void Function()? onChanged;

  /// Notifications kept; older ones are dropped so the store stays small.
  static const int _maxNotifications = 200;

  static const double _vatRate = 0.15;
  static const String _accessPrefix = 'demo-access.';
  static const String _refreshPrefix = 'demo-refresh.';

  // ---------------------------------------------------------------------------
  // Entry point
  // ---------------------------------------------------------------------------

  DemoResponse handle(DemoRequest request) {
    final method = request.method.toUpperCase();
    final path = request.path.split('?').first;
    final segments =
        path.split('/').where((s) => s.isNotEmpty).toList(growable: false);
    final body = asMap(request.body);

    switch ((method, segments)) {
      case ('POST', ['auth', 'login']):
        return _login(body);
      case ('POST', ['auth', 'refresh']):
        return _refresh(body);
      case (_, ['auth', 'register']):
        return DemoResponse.error(
          403,
          'DEMO_MODE',
          'Sign-up is off in demo mode. Use one of the demo accounts.',
        );
    }

    final account = _accountForAccessToken(request.bearer);
    if (account == null) {
      return DemoResponse.error(
        401,
        'UNAUTHORIZED',
        'Your session has expired. Please log in again.',
      );
    }

    final key = request.idempotencyKey;
    final replayKey =
        key == null || method == 'GET' ? null : '${account.id}:$key';
    if (replayKey != null) {
      final earlier = _replies[replayKey];
      if (earlier != null) return earlier;
    }

    final response = _route(account, method, segments, request.query, body);
    if (replayKey != null && response.status < 400) {
      _replies[replayKey] = response;
    }
    if (method != 'GET' && response.status < 400) onChanged?.call();
    return response;
  }

  DemoResponse _route(
    DemoAccount account,
    String method,
    List<String> segments,
    Map<String, dynamic> query,
    Map<String, dynamic> body,
  ) {
    final policy = AccessPolicy(AuthUserModel.fromJson(_userJson(account)));

    switch ((method, segments)) {
      case ('POST', ['auth', 'logout']):
        return DemoResponse.ok(const <String, dynamic>{});
      case ('GET', ['auth', 'me']):
        return DemoResponse.ok(_userJson(account));

      // Reports
      case ('GET', ['reports', 'dashboard']):
        return _companyFiguresGuard(policy) ??
            DemoResponse.ok(_dashboard());
      case ('GET', ['reports', 'sales']):
        return _companyFiguresGuard(policy) ??
            DemoResponse.ok(_salesReport());

      // Sales
      case ('GET', ['sales', 'invoices']):
        return _guard(policy, ErpEntity.salesInvoice, ErpAction.list) ??
            DemoResponse.ok(_invoices.map(_invoiceJson).toList());
      case ('POST', ['sales', 'invoices']):
        return _createInvoice(account, policy, body);
      case ('GET', ['sales', 'invoices', final id]):
        return _withInvoice(id, (invoice) {
          return _guard(policy, ErpEntity.salesInvoice, ErpAction.view) ??
              DemoResponse.ok(_invoiceJson(invoice));
        });
      case ('PATCH', ['sales', 'invoices', final id]):
        return _withInvoice(
          id,
          (invoice) => _updateInvoice(account, policy, invoice, body),
        );
      case ('DELETE', ['sales', 'invoices', final id]):
        return _withInvoice(
          id,
          (invoice) => _deleteInvoice(policy, invoice),
        );
      case ('POST', ['sales', 'invoices', final id, final verb]):
        return _withInvoice(
          id,
          (invoice) => _invoiceAction(account, policy, invoice, verb, body),
        );
      case ('GET', ['sales', 'customers']):
        return _guard(policy, ErpEntity.customer, ErpAction.list) ??
            DemoResponse.ok(_customers);

      // Inventory
      case ('GET', ['inventory', 'products']):
        return _guard(policy, ErpEntity.product, ErpAction.list) ??
            DemoResponse.ok(_products);
      case ('GET', ['inventory', 'stock-alerts']):
        return _guard(policy, ErpEntity.product, ErpAction.list) ??
            DemoResponse.ok(
              _products
                  .where(
                    (p) =>
                        p['trackInventory'] != false &&
                        asDouble(p['stockLevel']) <=
                            asDouble(p['reorderPoint']),
                  )
                  .toList(),
            );
      case ('POST', ['inventory', 'products']):
        return _createProduct(policy, body);
      case ('GET', ['inventory', 'products', final id]):
        return _guard(policy, ErpEntity.product, ErpAction.view) ??
            _withProduct(id, (p) => DemoResponse.ok(_productDetailJson(p)));
      case ('GET', ['inventory', 'stock-level', final id]):
        return _guard(policy, ErpEntity.product, ErpAction.view) ??
            _withProduct(id, (p) => DemoResponse.ok(_stockLevelJson(p, query)));
      case ('GET', ['inventory', 'warehouses']):
        return _guard(policy, ErpEntity.warehouse, ErpAction.list) ??
            DemoResponse.ok(_warehouses.map(_warehouseJson).toList());
      case ('POST', ['inventory', 'warehouses']):
        return _createWarehouse(policy, body);
      case ('GET', ['inventory', 'stock-movements']):
        return _guard(policy, ErpEntity.stockMovement, ErpAction.list) ??
            DemoResponse.ok(_movementsFor(query));
      case ('POST', ['inventory', 'stock-movements']):
        return _createMovement(account, policy, body);

      // Point of sale
      case ('GET', ['pos', 'sales']):
        return _guard(policy, ErpEntity.posSale, ErpAction.list) ??
            DemoResponse.ok(_posSalesSince(query));
      case ('POST', ['pos', 'sales']):
        return _createPosSale(account, policy, body);

      // Banking
      case ('GET', ['banking', 'accounts']):
        return _guard(policy, ErpEntity.bankAccount, ErpAction.list) ??
            DemoResponse.ok(_bankAccounts);
      case ('GET', ['banking', 'accounts', final id, 'transactions']):
        return _guard(policy, ErpEntity.bankAccount, ErpAction.view) ??
            DemoResponse.ok(_bankLinesFor(asInt(id), query));

      // HR / expenses
      case ('GET', ['hr', 'employees']):
        return _guard(policy, ErpEntity.employee, ErpAction.list) ??
            DemoResponse.ok(_visibleEmployees(account, policy));
      case ('GET', ['hr', 'expense-claims']):
        return _guard(policy, ErpEntity.expenseClaim, ErpAction.list) ??
            DemoResponse.ok(_visibleClaims(account, policy));
      case ('POST', ['hr', 'expense-claims']):
        return _createClaim(account, policy, body);
      case ('GET', ['hr', 'expense-claims', final id]):
        return _withClaim(id, (claim) => _viewClaim(account, policy, claim));
      case ('POST', ['hr', 'expense-claims', final id, final verb]):
        return _withClaim(
          id,
          (claim) => _claimAction(account, policy, claim, verb, body),
        );

      // Notifications
      case ('GET', ['notifications']):
        return DemoResponse.ok(_notificationPage(account, query));
      case ('GET', ['notifications', 'unread-count']):
        return DemoResponse.ok({'count': _unreadCount(account)});
      case ('POST' || 'PATCH', ['notifications', 'read-all']):
        for (final n in _notifications) {
          _readBy.putIfAbsent(asString(n['id']), () => <String>{}).add(account.id);
        }
        return DemoResponse.ok(const <String, dynamic>{});
      case ('POST' || 'PATCH', ['notifications', final id, 'read']):
        _readBy.putIfAbsent(id, () => <String>{}).add(account.id);
        return DemoResponse.ok(const <String, dynamic>{});

      // Add-on modules
      case ('GET', ['system-builder', 'my-modules']):
        return DemoResponse.ok({
          'slugs': account.modules,
          'features': const <String>[],
          'enforced': true,
        });
      case (_, ['cfo360', ...]):
        return _cfo360(account, method, segments.sublist(1), body);
    }

    return DemoResponse.error(
      404,
      'NOT_FOUND',
      'Cannot $method /${segments.join('/')} (not part of the demo).',
    );
  }

  // ---------------------------------------------------------------------------
  // Auth
  // ---------------------------------------------------------------------------

  DemoResponse _login(Map<String, dynamic> body) {
    final email = LoginPolicy.normalizeEmail(asString(body['email']));
    final password = asString(body['password']);

    final account = _authenticate(email, password);
    if (account == null) {
      return DemoResponse.error(
        401,
        'INVALID_CREDENTIALS',
        'Invalid email or password.',
      );
    }
    return DemoResponse.ok(_session(account));
  }

  /// Who [email] / [password] sign in as, or null.
  ///
  /// An address in the users table signs in only with its own password
  /// (checked against the stored hash) and only while the row is active.
  /// The public CFO alias keeps its fixed password. Any other address that
  /// passes [LoginPolicy] — by default any Gmail address with a password of
  /// 8+ characters — signs in as the owner of the sample company
  /// ([DemoAccount.guest]).
  DemoAccount? _authenticate(String email, String password) {
    final alias = kDemoAliases[email];
    if (alias != null) {
      return password == alias.$1 ? _accountByEmail(alias.$2) : null;
    }
    final row = _userRowWhere((u) => u['email'] == email);
    if (row != null) {
      final matches = row['isActive'] != false &&
          _hashPassword(password, asString(row['passwordSalt'])) ==
              asString(row['passwordHash']);
      return matches ? DemoAccount.fromJson(row) : null;
    }
    if (LoginPolicy.check(email: email, password: password) != null) {
      return null;
    }
    return DemoAccount.guest(email);
  }

  static final Random _random = Random.secure();

  static String _newSalt() => base64Url.encode(
        List<int>.generate(16, (_) => _random.nextInt(256)),
      );

  static String _hashPassword(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  /// A users-table row for [account], holding [password] as a salted hash.
  Map<String, dynamic> _userRow(DemoAccount account, String password) {
    final salt = _newSalt();
    return {
      ...account.toJson(),
      'isActive': true,
      'passwordSalt': salt,
      'passwordHash': _hashPassword(password, salt),
      'createdAt': _iso(_clock()),
    };
  }

  Map<String, dynamic>? _userRowWhere(
    bool Function(Map<String, dynamic> row) where,
  ) {
    for (final row in _users) {
      if (where(row)) return row;
    }
    return null;
  }

  DemoResponse _refresh(Map<String, dynamic> body) {
    final token = asString(body['refreshToken']);
    final account = token.startsWith(_refreshPrefix)
        ? _accountForSubject(token.substring(_refreshPrefix.length))
        : null;
    if (account == null) {
      return DemoResponse.error(401, 'INVALID_REFRESH_TOKEN', 'Sign in again.');
    }
    return DemoResponse.ok(_session(account));
  }

  Map<String, dynamic> _session(DemoAccount account) {
    final subject = _subjectFor(account);
    return {
      'accessToken': '$_accessPrefix$subject',
      'token': '$_accessPrefix$subject',
      'refreshToken': '$_refreshPrefix$subject',
      'user': _userJson(account),
    };
  }

  /// Marks a token subject that carries a guest's address.
  static const String _guestSubjectTag = 'g.';

  /// What a token names: a sample account by its id, a guest by its address
  /// (base64url), so the token still resolves after the app restarts.
  static String _subjectFor(DemoAccount account) {
    if (!account.isGuest) return account.id;
    final encoded = base64Url.encode(utf8.encode(account.email));
    return '$_guestSubjectTag${encoded.replaceAll('=', '')}';
  }

  DemoAccount? _accountForSubject(String subject) {
    if (!subject.startsWith(_guestSubjectTag)) return _accountById(subject);
    try {
      final encoded = subject.substring(_guestSubjectTag.length);
      final email = utf8.decode(base64Url.decode(base64Url.normalize(encoded)));
      // Re-checked: a token is only as good as the rule it was issued under.
      return LoginPolicy.checkEmail(email) == null
          ? DemoAccount.guest(email)
          : null;
    } on FormatException {
      return null;
    }
  }

  DemoAccount? _accountForAccessToken(String? token) {
    if (token == null || !token.startsWith(_accessPrefix)) return null;
    return _accountForSubject(token.substring(_accessPrefix.length));
  }

  /// The active account with [id] in the users table, or null — so a
  /// deactivated account's tokens stop working at once.
  DemoAccount? _accountById(String id) {
    final row = _userRowWhere((u) => '${u['id']}' == id);
    return row == null || row['isActive'] == false
        ? null
        : DemoAccount.fromJson(row);
  }

  DemoAccount? _accountByEmail(String email) {
    final row = _userRowWhere((u) => u['email'] == email);
    return row == null || row['isActive'] == false
        ? null
        : DemoAccount.fromJson(row);
  }

  Map<String, dynamic> _userJson(DemoAccount a) => {
        'id': int.parse(a.id),
        'name': a.nameAr,
        'email': a.email,
        'role': a.role,
        'twoFactorEnabled': false,
        if (a.isOwner) 'isOwner': true,
        'tenantRole': ?a.tenantRole,
        if (a.branchIds.isNotEmpty) 'branchIds': a.branchIds,
        'branchId': ?a.branchId,
        'approvalLimit': ?a.approvalLimit,
        'employeeId': ?a.employeeId,
        if (a.permissions.isNotEmpty) 'permissions': a.permissions,
        'company': {
          'id': 1,
          'name': 'شركة الريادة للمقاولات (تجريبي)',
          'currency': 'SAR',
        },
      };

  // ---------------------------------------------------------------------------
  // Permission helpers
  // ---------------------------------------------------------------------------

  /// A 403 when [policy] refuses, otherwise null.
  static DemoResponse? _guard(
    AccessPolicy policy,
    ErpEntity entity,
    ErpAction action, {
    DocumentState? state,
    String? createdBy,
    String? submittedBy,
    int? branchId,
    double? amount,
  }) {
    final decision = policy.can(
      AccessRequest(
        entity,
        action,
        state: state,
        createdByUserId: createdBy,
        submittedByUserId: submittedBy,
        branchId: branchId,
        amount: amount,
      ),
    );
    if (decision.isPermitted) return null;
    return DemoResponse.error(
      403,
      'FORBIDDEN',
      decision.reason(false) ?? 'You do not have permission to do that.',
    );
  }

  // ---------------------------------------------------------------------------
  // Invoices
  // ---------------------------------------------------------------------------

  DemoResponse _withInvoice(
    String rawId,
    DemoResponse Function(Map<String, dynamic> invoice) run,
  ) {
    final id = int.tryParse(rawId);
    for (final invoice in _invoices) {
      if (id != null && invoice['id'] == id) return run(invoice);
    }
    return DemoResponse.error(404, 'NOT_FOUND', 'Invoice not found.');
  }

  Map<String, dynamic> _customerById(int id) {
    for (final c in _customers) {
      if (c['id'] == id) return c;
    }
    return const <String, dynamic>{};
  }

  Map<String, dynamic> _productById(int id) {
    for (final p in _products) {
      if (p['id'] == id) return p;
    }
    return const <String, dynamic>{};
  }

  static String _money(double v) => v.toStringAsFixed(2);

  static double _round(double v) => (v * 100).roundToDouble() / 100;

  /// The customer on a till sale: nobody in particular.
  static const Map<String, dynamic> _walkInCustomer = {
    'id': null,
    'name': 'عميل نقدي',
    'vatNumber': null,
    'email': null,
    'phone': null,
  };

  /// The invoice as the API returns it, with the customer embedded.
  Map<String, dynamic> _invoiceJson(Map<String, dynamic> invoice) {
    final customerId = invoice['customerId'];
    final customer = customerId == null
        ? _walkInCustomer
        : _customerById(asInt(customerId));
    return {
      ...invoice,
      'customer': {
        'id': customer['id'],
        'name': customer['name'],
        'vatNumber': customer['vatNumber'],
        'email': customer['email'],
        'phone': customer['phone'],
      },
    };
  }

  /// Builds the lines and totals from the DTO's `lines[]`; null with an error
  /// message when the lines are not acceptable.
  (List<Map<String, dynamic>>, Map<String, String>)? _buildLines(
    Object? raw,
    void Function(String message) fail,
  ) {
    final input = asMapList(raw);
    if (input.isEmpty) {
      fail('lines must contain at least 1 element');
      return null;
    }
    var subtotal = 0.0;
    var vat = 0.0;
    var discount = 0.0;
    final lines = <Map<String, dynamic>>[];
    for (final l in input) {
      final quantity = asDouble(l['quantity']);
      final unitPrice = asDouble(l['unitPrice']);
      final lineDiscount = asDouble(l['discount']);
      final description = asString(l['description']).trim();
      if (quantity <= 0) {
        fail('lines.quantity must be a positive number');
        return null;
      }
      if (unitPrice < 0) {
        fail('lines.unitPrice must not be negative');
        return null;
      }
      if (description.isEmpty) {
        fail('lines.description should not be empty');
        return null;
      }
      final rate = l['vatRate'] == null ? _vatRate : asDouble(l['vatRate']);
      final net = _round(quantity * unitPrice - lineDiscount);
      final lineVat = _round(net * rate);
      subtotal += net;
      vat += lineVat;
      discount += lineDiscount;
      final productId = l['productId'] == null ? null : asInt(l['productId']);
      final product = productId == null
          ? const <String, dynamic>{}
          : _productById(productId);
      lines.add({
        'id': _nextLineId++,
        'productId': productId,
        'description': description,
        'quantity': _money(quantity),
        'unitPrice': _money(unitPrice),
        'discount': _money(lineDiscount),
        'vatRate': rate,
        'vatAmount': _money(lineVat),
        'total': _money(net + lineVat),
        if (product.isNotEmpty)
          'product': {'id': product['id'], 'name': product['name']},
      });
    }
    return (
      lines,
      {
        'subtotal': _money(subtotal),
        'vatAmount': _money(vat),
        'discount': _money(discount),
        'total': _money(subtotal + vat),
      },
    );
  }

  DemoResponse _createInvoice(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(policy, ErpEntity.salesInvoice, ErpAction.create);
    if (denied != null) return denied;

    final customer = _customerById(asInt(body['customerId']));
    if (customer.isEmpty) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'customerId must be an existing customer',
      );
    }
    String? problem;
    final built = _buildLines(body['lines'], (m) => problem = m);
    if (built == null) {
      return DemoResponse.error(400, 'VALIDATION_ERROR', problem ?? 'Invalid');
    }
    final (lines, totals) = built;
    final id = _nextInvoiceId++;
    final invoice = <String, dynamic>{
      'id': id,
      'invoiceNumber': 'INV-${_now.year}-${id.toString().padLeft(4, '0')}',
      'date': asString(body['date'], fallback: _iso(_now)),
      'dueDate': body['dueDate'],
      'customerId': customer['id'],
      ...totals,
      'paidAmount': '0.00',
      'status': 'DRAFT',
      'notes': body['notes'],
      'lines': lines,
      'createdById': int.parse(account.id),
      'submittedById': null,
      'branchId': account.branchId ?? 1,
      'reversalOfId': null,
    };
    _invoices.insert(0, invoice);
    return DemoResponse.created(_invoiceJson(invoice));
  }

  DemoResponse _updateInvoice(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> invoice,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(
      policy,
      ErpEntity.salesInvoice,
      ErpAction.edit,
      state: _stateOf(invoice),
      branchId: asInt(invoice['branchId']),
    );
    if (denied != null) return denied;

    if (body.containsKey('customerId')) {
      final customer = _customerById(asInt(body['customerId']));
      if (customer.isEmpty) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'customerId must be an existing customer',
        );
      }
      invoice['customerId'] = customer['id'];
    }
    if (body.containsKey('lines')) {
      String? problem;
      final built = _buildLines(body['lines'], (m) => problem = m);
      if (built == null) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          problem ?? 'Invalid',
        );
      }
      final (lines, totals) = built;
      invoice['lines'] = lines;
      invoice.addAll(totals);
    }
    for (final field in const ['date', 'dueDate', 'notes']) {
      if (body.containsKey(field)) invoice[field] = body[field];
    }
    // Editing a rejected invoice keeps it rejected until it is re-submitted.
    return DemoResponse.ok(_invoiceJson(invoice));
  }

  DemoResponse _deleteInvoice(
    AccessPolicy policy,
    Map<String, dynamic> invoice,
  ) {
    final denied = _guard(
      policy,
      ErpEntity.salesInvoice,
      ErpAction.delete,
      state: _stateOf(invoice),
      branchId: asInt(invoice['branchId']),
    );
    if (denied != null) return denied;
    _invoices.remove(invoice);
    return DemoResponse.ok(const <String, dynamic>{});
  }

  static DocumentState _stateOf(Map<String, dynamic> invoice) =>
      DocumentState.fromApi(asStringOrNull(invoice['status']));

  /// The actions `POST /sales/invoices/{id}/{verb}` accepts.
  static const Set<ErpAction> _verbs = {
    ErpAction.submit,
    ErpAction.approve,
    ErpAction.reject,
    ErpAction.post,
    ErpAction.reverse,
    ErpAction.cancel,
    ErpAction.receive,
    ErpAction.pay,
    ErpAction.refund,
  };

  static const Map<DocumentState, String> _statusFor = {
    DocumentState.draft: 'DRAFT',
    DocumentState.submitted: 'SUBMITTED',
    DocumentState.approved: 'APPROVED',
    DocumentState.rejected: 'REJECTED',
    DocumentState.posted: 'POSTED',
    DocumentState.reversed: 'REVERSED',
    DocumentState.cancelled: 'CANCELLED',
  };

  DemoResponse _invoiceAction(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> invoice,
    String verb,
    Map<String, dynamic> body,
  ) {
    final action = ErpAction.fromCode(verb);
    if (action == null || !_verbs.contains(action)) {
      return DemoResponse.error(404, 'NOT_FOUND', 'Unknown action "$verb".');
    }
    if (invoice['reversalOfId'] != null) {
      return DemoResponse.error(
        409,
        'INVALID_STATE',
        'A reversal document cannot be changed.',
      );
    }
    final state = _stateOf(invoice);
    final total = asDouble(invoice['total']);
    final denied = _guard(
      policy,
      ErpEntity.salesInvoice,
      action,
      state: state,
      createdBy: asStringOrNull(invoice['createdById']),
      submittedBy: asStringOrNull(invoice['submittedById']),
      branchId: asInt(invoice['branchId']),
      amount: total,
    );
    if (denied != null) return denied;

    final reason = asString(body['reason']).trim();
    if ((action == ErpAction.reject || action == ErpAction.reverse) &&
        reason.isEmpty) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'reason should not be empty',
      );
    }

    final number = asString(invoice['invoiceNumber']);
    final who = account.nameAr;

    switch (action) {
      case ErpAction.receive || ErpAction.pay:
        final outstanding = total - asDouble(invoice['paidAmount']);
        if (outstanding <= 0) {
          return DemoResponse.error(
            409,
            'INVALID_STATE',
            'This invoice is already settled.',
          );
        }
        invoice['paidAmount'] = _money(total);
        invoice['status'] = 'PAID';
        _addBankLine(
          accountId: 1,
          amount: outstanding,
          credit: true,
          description: 'تحصيل الفاتورة $number',
        );
        _notify('تم تحصيل الفاتورة $number', 'سجّل $who تحصيل الفاتورة.');
        return DemoResponse.ok(_invoiceJson(invoice));
      case ErpAction.refund:
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'Refunds are issued as credit notes.',
        );
      default:
        break;
    }

    final next = state.next(action);
    final status = next == null ? null : _statusFor[next];
    if (status == null) {
      return DemoResponse.error(
        409,
        'INVALID_STATE',
        '${action.label(false)} is not allowed from ${state.label(false)}.',
      );
    }

    invoice['status'] = status;
    switch (action) {
      case ErpAction.submit:
        invoice['submittedById'] = int.parse(account.id);
        _notify(
          'فاتورة بانتظار الاعتماد',
          'قدّم $who الفاتورة $number (${_money(total)} ر.س) للاعتماد.',
        );
      case ErpAction.approve:
        _notify('تم اعتماد الفاتورة $number', 'اعتمدها $who وهي جاهزة للترحيل.');
      case ErpAction.reject:
        final notes = asStringOrNull(invoice['notes']);
        invoice['notes'] =
            notes == null ? 'سبب الرفض: $reason' : '$notes\nسبب الرفض: $reason';
        _notify('تم رفض الفاتورة $number', 'رفضها $who: $reason');
      case ErpAction.post:
        _notify('تم ترحيل الفاتورة $number', 'رحّلها $who إلى الدفاتر.');
      case ErpAction.reverse:
        _reverse(account, invoice, reason);
        _notify('تم عكس الفاتورة $number', 'عكسها $who: $reason');
      default:
        break;
    }
    return DemoResponse.ok(_invoiceJson(invoice));
  }

  /// Posts a linked reversal document with the opposite amounts.
  void _reverse(
    DemoAccount account,
    Map<String, dynamic> original,
    String reason,
  ) {
    String negate(Object? v) => _money(-asDouble(v));
    final id = _nextInvoiceId++;
    _invoices.insert(0, {
      'id': id,
      'invoiceNumber': '${asString(original['invoiceNumber'])}-R',
      'date': _iso(_now),
      'dueDate': null,
      'customerId': original['customerId'],
      'subtotal': negate(original['subtotal']),
      'vatAmount': negate(original['vatAmount']),
      'discount': '0.00',
      'total': negate(original['total']),
      'paidAmount': '0.00',
      'status': 'POSTED',
      'notes': 'قيد عكسي للفاتورة ${asString(original['invoiceNumber'])} — '
          '$reason',
      'lines': [
        for (final l in asMapList(original['lines']))
          {
            ...l,
            'id': _nextLineId++,
            'quantity': negate(l['quantity']),
            'vatAmount': negate(l['vatAmount']),
            'total': negate(l['total']),
          },
      ],
      'createdById': int.parse(account.id),
      'submittedById': null,
      'branchId': original['branchId'],
      'reversalOfId': original['id'],
    });
  }

  // ---------------------------------------------------------------------------
  // Reports
  // ---------------------------------------------------------------------------

  /// Posted revenue. A reversal document is left out together with the
  /// invoice it reverses (which is no longer posted), so the two net to zero.
  static bool _isBilled(Map<String, dynamic> i) =>
      i['reversalOfId'] == null &&
      const {'POSTED', 'PAID', 'PARTIALLY_PAID'}
          .contains(asString(i['status']));

  bool _isThisMonth(Object? isoDate) {
    final d = asDateOrNull(isoDate);
    return d != null && d.year == _now.year && d.month == _now.month;
  }

  Map<String, dynamic> _dashboard() {
    final billed = _invoices.where(_isBilled).toList();
    final revenueMonth = billed
        .where((i) => _isThisMonth(i['date']))
        .fold<double>(0, (s, i) => s + asDouble(i['total']));
    final revenueYear = billed
        .where((i) => asDateOrNull(i['date'])?.year == _now.year)
        .fold<double>(0, (s, i) => s + asDouble(i['total']));
    final outstanding = billed.fold<double>(
      0,
      (s, i) => s + asDouble(i['total']) - asDouble(i['paidAmount']),
    );
    // A rejected claim was never spent.
    final expenses = _claims
        .where(
          (c) => _isThisMonth(c['claimDate']) && c['status'] != 'REJECTED',
        )
        .fold<double>(0, (s, c) => s + asDouble(c['totalAmount']));
    return {
      'revenue': {'thisMonth': revenueMonth, 'thisYear': revenueYear},
      'outstanding': outstanding,
      'expenses': expenses,
      'profit': revenueMonth - expenses,
      'counts': {
        'customers': _customers.length,
        'products': _products.length,
        'invoicesThisMonth':
            _invoices.where((i) => _isThisMonth(i['date'])).length,
        'lowStock': _products
            .where(
              (p) => asDouble(p['stockLevel']) <= asDouble(p['reorderPoint']),
            )
            .length,
      },
    };
  }

  Map<String, dynamic> _salesReport() {
    final byMonth = <String, double>{};
    for (final i in _invoices.where(_isBilled)) {
      final d = asDateOrNull(i['date']);
      if (d == null) continue;
      final key = '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}';
      byMonth[key] = (byMonth[key] ?? 0) + asDouble(i['total']);
    }
    return {'byMonth': byMonth};
  }

  // ---------------------------------------------------------------------------
  // Point of sale
  // ---------------------------------------------------------------------------

  /// `POST /pos/sales`: one till sale, all or nothing.
  ///
  /// Checks every line against the catalogue (exists, whole quantity, in
  /// stock, price unchanged since the till read it), prices the sale with the
  /// same [PosPricing] the till previews with, then — only once everything
  /// passed — books a paid simplified tax invoice for a walk-in customer,
  /// takes the units out of stock and records the money in the main account.
  DemoResponse _createPosSale(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(policy, ErpEntity.posSale, ErpAction.create);
    if (denied != null) return denied;

    final input = asMapList(body['lines']);
    if (input.isEmpty) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'lines must contain at least 1 element',
      );
    }

    // Repeated products are merged, so stock is checked against the whole
    // quantity rather than line by line.
    final quantities = <int, int>{};
    final quotedPrices = <int, double>{};
    for (final line in input) {
      final productId = asInt(line['productId']);
      final rawQuantity = asDouble(line['quantity']);
      final quantity = rawQuantity.truncate();
      if (quantity <= 0 || quantity != rawQuantity) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'lines.quantity must be a positive whole number',
        );
      }
      final product = _productById(productId);
      if (product.isEmpty || product['isActive'] == false) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'lines.productId must be an active product',
        );
      }
      quantities[productId] = (quantities[productId] ?? 0) + quantity;
      if (line['unitPrice'] != null) {
        quotedPrices[productId] = asDouble(line['unitPrice']);
      }
    }

    final priced = <(Map<String, dynamic> product, int quantity, int price)>[];
    for (final entry in quantities.entries) {
      final product = _productById(entry.key);
      final name = asString(product['name']);
      final stock = asInt(product['stockLevel']);
      if (entry.value > stock) {
        return DemoResponse.error(
          409,
          'INSUFFICIENT_STOCK',
          'Only $stock of "$name" left in stock.',
        );
      }
      final price = toHalalas(asDouble(product['sellingPrice']));
      final quoted = quotedPrices[entry.key];
      if (quoted != null && toHalalas(quoted) != price) {
        return DemoResponse.error(
          409,
          'PRICE_CHANGED',
          'The price of "$name" changed. Refresh the catalogue and try again.',
        );
      }
      priced.add((product, entry.value, price));
    }

    final subtotal = priced.fold<int>(0, (sum, p) => sum + p.$2 * p.$3);
    final discount = toHalalas(asDouble(body['discount']));
    if (discount < 0 || discount > subtotal) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'discount must be between 0 and the subtotal',
      );
    }
    final totals = PosPricing.price(
      lines: [
        for (final (_, quantity, price) in priced)
          (unitPrice: price, quantity: quantity),
      ],
      discount: discount,
    );

    final method = asString(body['paymentMethod']).trim().toUpperCase();
    if (method != 'CASH' && method != 'CARD') {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'paymentMethod must be one of CASH, CARD',
      );
    }
    // A card is charged the exact total; cash may come with change due.
    final tendered = method == 'CASH'
        ? toHalalas(asDouble(body['amountTendered']))
        : totals.total;
    if (tendered < totals.total) {
      return DemoResponse.error(
        400,
        'INSUFFICIENT_PAYMENT',
        'amountTendered must not be less than the total',
      );
    }

    // Everything checked: from here on the sale happens.
    String money(int halalas) => _money(fromHalalas(halalas));
    final at = _clock();
    final saleId = _nextPosSaleId++;
    final receiptNumber =
        'POS-${at.year}-${saleId.toString().padLeft(5, '0')}';

    final lines = <Map<String, dynamic>>[];
    for (var i = 0; i < priced.length; i++) {
      final (product, quantity, price) = priced[i];
      final line = totals.lines[i];
      lines.add({
        'id': _nextLineId++,
        'productId': product['id'],
        'description':
            asString(product['nameAr'], fallback: asString(product['name'])),
        'quantity': _money(quantity.toDouble()),
        'unitPrice': money(price),
        'discount': money(line.discount),
        'vatRate': _vatRate,
        'vatAmount': money(line.vat),
        'total': money(line.total),
        'product': {
          'id': product['id'],
          'name': product['name'],
          'nameAr': product['nameAr'],
        },
      });
      product['stockLevel'] = asInt(product['stockLevel']) - quantity;
      // The register shows the till sale like any other issue, so the
      // per-warehouse quantities keep adding up to the stock level.
      if (product['trackInventory'] != false) {
        _issueForSale(
          product,
          quantity,
          reference: receiptNumber,
          account: account,
          date: at,
        );
      }
    }

    final invoiceId = _nextInvoiceId++;
    final invoiceNumber =
        'INV-${_now.year}-${invoiceId.toString().padLeft(4, '0')}';
    _invoices.insert(0, {
      'id': invoiceId,
      'invoiceNumber': invoiceNumber,
      'date': _iso(at),
      'dueDate': _iso(at),
      'customerId': null,
      // Like every invoice here: subtotal is net of discounts, and
      // subtotal + VAT = total.
      'subtotal': money(totals.net),
      'vatAmount': money(totals.vat),
      'discount': money(totals.discount),
      'total': money(totals.total),
      'paidAmount': money(totals.total),
      'status': 'PAID',
      'notes': 'نقاط البيع — إيصال $receiptNumber',
      'lines': lines,
      'createdById': int.parse(account.id),
      'submittedById': null,
      'branchId': account.branchId ?? 1,
      'reversalOfId': null,
      'source': 'POS',
    });

    if (totals.total > 0) {
      _addBankLine(
        accountId: 1,
        amount: fromHalalas(totals.total),
        credit: true,
        description: 'مبيعات نقاط البيع — $receiptNumber '
            '(${method == 'CASH' ? 'نقدي' : 'بطاقة'})',
        date: at,
      );
    }

    final receipt = <String, dynamic>{
      'id': saleId,
      'receiptNumber': receiptNumber,
      'invoiceId': invoiceId,
      'invoiceNumber': invoiceNumber,
      'date': _iso(at),
      'paymentMethod': method,
      'subtotal': money(totals.subtotal),
      'discount': money(totals.discount),
      'vatAmount': money(totals.vat),
      'total': money(totals.total),
      'amountTendered': money(tendered),
      'change': money(tendered - totals.total),
      'cashier': {'id': int.parse(account.id), 'name': account.nameAr},
      'branchId': account.branchId ?? 1,
      'lines': [
        for (final l in lines)
          {
            for (final key in const [
              'productId',
              'description',
              'quantity',
              'unitPrice',
              'discount',
              'vatAmount',
              'total',
              'product',
            ])
              key: l[key],
          },
      ],
    };
    _posSales.insert(0, receipt);
    return DemoResponse.created(receipt);
  }

  /// `GET /pos/sales?from=ISO`: receipts at or after `from`, newest first.
  List<Map<String, dynamic>> _posSalesSince(Map<String, dynamic> query) {
    final from = asDateOrNull(query['from']);
    if (from == null) return List.of(_posSales);
    return _posSales.where((sale) {
      final date = asDateOrNull(sale['date']);
      return date != null && !date.isBefore(from);
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Inventory: products, warehouses and the stock register
  // ---------------------------------------------------------------------------

  DemoResponse _withProduct(
    String rawId,
    DemoResponse Function(Map<String, dynamic> product) run,
  ) {
    final product = _productById(int.tryParse(rawId) ?? -1);
    if (product.isEmpty) {
      return DemoResponse.error(404, 'NOT_FOUND', 'Product not found.');
    }
    return run(product);
  }

  Map<String, dynamic> _warehouseById(int id) {
    for (final w in _warehouses) {
      if (w['id'] == id) return w;
    }
    return const <String, dynamic>{};
  }

  /// On-hand quantity of [productId] in [warehouseId], read off the register.
  int _onHand(int productId, int warehouseId) {
    var quantity = 0;
    for (final m in _movements) {
      if (m['productId'] != productId || m['warehouseId'] != warehouseId) {
        continue;
      }
      final q = asInt(m['quantity']);
      quantity += m['type'] == 'OUT' ? -q : q;
    }
    return quantity;
  }

  /// Where a product's stock sits: one row per warehouse that holds any.
  List<Map<String, dynamic>> _byWarehouse(Map<String, dynamic> product) {
    final productId = asInt(product['id']);
    final rows = <Map<String, dynamic>>[];
    for (final w in _warehouses) {
      final quantity = _onHand(productId, asInt(w['id']));
      if (quantity == 0) continue;
      rows.add({
        'warehouseId': w['id'],
        'warehouseName': w['name'],
        'warehouseNameAr': w['nameAr'],
        'quantity': quantity,
      });
    }
    return rows;
  }

  Map<String, dynamic> _productDetailJson(Map<String, dynamic> product) => {
        ...product,
        'byWarehouse': _byWarehouse(product),
      };

  Map<String, dynamic> _stockLevelJson(
    Map<String, dynamic> product,
    Map<String, dynamic> query,
  ) {
    final warehouseId =
        query['warehouseId'] == null ? null : asInt(query['warehouseId']);
    return {
      'productId': product['id'],
      'warehouseId': warehouseId,
      'quantity': warehouseId == null
          ? asInt(product['stockLevel'])
          : _onHand(asInt(product['id']), warehouseId),
    };
  }

  Map<String, dynamic> _warehouseJson(Map<String, dynamic> warehouse) {
    final warehouseId = asInt(warehouse['id']);
    var items = 0;
    var value = 0.0;
    for (final p in _products) {
      final quantity = _onHand(asInt(p['id']), warehouseId);
      if (quantity <= 0) continue;
      items++;
      value += quantity * asDouble(p['costPrice']);
    }
    return {
      ...warehouse,
      'itemCount': items,
      'stockValue': _money(_round(value)),
    };
  }

  DemoResponse _createWarehouse(
    AccessPolicy policy,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(policy, ErpEntity.warehouse, ErpAction.create);
    if (denied != null) return denied;

    final name = asString(body['name']).trim();
    if (name.length < 2) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'name must be longer than or equal to 2 characters',
      );
    }
    final id = _nextWarehouseId++;
    final code = asString(body['code']).trim().toUpperCase();
    final warehouse = <String, dynamic>{
      'id': id,
      'code': code.isEmpty ? 'WH-${id.toString().padLeft(3, '0')}' : code,
      'name': name,
      'nameAr': asStringOrNull(body['nameAr'])?.trim() ?? name,
      'location': asStringOrNull(body['location'])?.trim(),
      'isDefault': _warehouses.isEmpty,
      'isActive': true,
    };
    _warehouses.add(warehouse);
    return DemoResponse.created(_warehouseJson(warehouse));
  }

  /// `POST /inventory/products`, with the fields the website's product form
  /// sends. Starts with no stock: stock arrives through the register.
  DemoResponse _createProduct(
    AccessPolicy policy,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(policy, ErpEntity.product, ErpAction.create);
    if (denied != null) return denied;

    final name = asString(body['name']).trim();
    if (name.length < 2) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'name must be longer than or equal to 2 characters',
      );
    }
    final category = asString(body['category']).trim();
    if (category.isEmpty) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'category should not be empty',
      );
    }
    final cost = asDouble(body['costPrice']);
    final price = asDouble(body['sellingPrice']);
    if (cost < 0 || price < 0) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'costPrice and sellingPrice must not be negative',
      );
    }
    final rawReorder = asDouble(body['reorderPoint']);
    final reorder = rawReorder.truncate();
    if (reorder < 0 || reorder != rawReorder) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'reorderPoint must be a whole number of 0 or more',
      );
    }

    var sku = asString(body['sku']).trim().toUpperCase();
    if (sku.isEmpty) {
      sku = 'PRD-${_nextProductId.toString().padLeft(4, '0')}';
    }
    for (final p in _products) {
      if (asString(p['sku']).toUpperCase() == sku) {
        return DemoResponse.error(
          409,
          'SKU_EXISTS',
          'A product with SKU "$sku" already exists.',
        );
      }
    }

    final unit = asString(body['unitOfMeasure']).trim().toUpperCase();
    final product = <String, dynamic>{
      'id': _nextProductId++,
      'sku': sku,
      'name': name,
      'nameAr': asStringOrNull(body['nameAr'])?.trim() ?? name,
      'category': category,
      'costPrice': _money(cost),
      'sellingPrice': _money(price),
      'reorderPoint': '$reorder',
      'safetyStock': '0',
      'unitOfMeasure': unit.isEmpty ? 'EA' : unit,
      'isActive': true,
      'trackInventory': body['trackInventory'] != false,
      'stockLevel': 0,
    };
    _products.add(product);
    return DemoResponse.created(product);
  }

  List<Map<String, dynamic>> _movementsFor(Map<String, dynamic> query) {
    final productId =
        query['productId'] == null ? null : asInt(query['productId']);
    final warehouseId =
        query['warehouseId'] == null ? null : asInt(query['warehouseId']);
    final type = asStringOrNull(query['type'])?.trim().toUpperCase();
    final from = asDateOrNull(query['from']);
    var limit = asInt(query['limit'], fallback: 500);
    if (limit < 1) limit = 1;

    final rows = <Map<String, dynamic>>[];
    for (final m in _movements) {
      if (productId != null && m['productId'] != productId) continue;
      if (warehouseId != null && m['warehouseId'] != warehouseId) continue;
      if (type != null && m['type'] != type) continue;
      if (from != null) {
        final date = asDateOrNull(m['date']);
        if (date == null || date.isBefore(from)) continue;
      }
      rows.add(_movementJson(m));
      if (rows.length >= limit) break;
    }
    return rows;
  }

  /// A register row as the API returns it, with product and warehouse
  /// embedded the way the website's stock-movement report reads them.
  Map<String, dynamic> _movementJson(Map<String, dynamic> m) {
    final product = _productById(asInt(m['productId']));
    final warehouse = _warehouseById(asInt(m['warehouseId']));
    return {
      ...m,
      'value': _money(_round(asInt(m['quantity']) * asDouble(m['unitCost']))),
      'product': {
        'id': product['id'],
        'sku': product['sku'],
        'name': product['name'],
        'nameAr': product['nameAr'],
        'unitOfMeasure': product['unitOfMeasure'],
      },
      'warehouse': {
        'id': warehouse['id'],
        'name': warehouse['name'],
        'nameAr': warehouse['nameAr'],
      },
    };
  }

  /// `POST /inventory/stock-movements`: one receipt (`IN`) or issue (`OUT`)
  /// of one product in one warehouse.
  DemoResponse _createMovement(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(policy, ErpEntity.stockMovement, ErpAction.create);
    if (denied != null) return denied;

    final type = asString(body['type']).trim().toUpperCase();
    if (type != 'IN' && type != 'OUT') {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'type must be one of the following values: IN, OUT',
      );
    }
    final product = _productById(asInt(body['productId']));
    if (product.isEmpty || product['isActive'] == false) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'productId must be an active product',
      );
    }
    final productName = asString(product['name']);
    if (product['trackInventory'] == false) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        '"$productName" is a service and is not held in stock.',
      );
    }
    final warehouse = _warehouseById(asInt(body['warehouseId']));
    if (warehouse.isEmpty || warehouse['isActive'] == false) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'warehouseId must be an active warehouse',
      );
    }
    final rawQuantity = asDouble(body['quantity']);
    final quantity = rawQuantity.truncate();
    if (quantity <= 0 || quantity != rawQuantity) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'quantity must be a positive whole number',
      );
    }
    final unitCost = body['unitCost'] == null
        ? asDouble(product['costPrice'])
        : asDouble(body['unitCost']);
    if (unitCost < 0) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'unitCost must not be negative',
      );
    }

    if (type == 'OUT') {
      final onHand = _onHand(asInt(product['id']), asInt(warehouse['id']));
      if (quantity > onHand) {
        return DemoResponse.error(
          409,
          'INSUFFICIENT_STOCK',
          'Only $onHand of "$productName" in ${asString(warehouse['name'])}.',
        );
      }
    }

    // A date of today is stamped with the time it was recorded, so the
    // register keeps the order things happened in.
    final now = _clock();
    final sent = asDateOrNull(body['date']);
    final date = sent == null ||
            (sent.year == now.year &&
                sent.month == now.month &&
                sent.day == now.day)
        ? now
        : sent;

    final movement = _recordMovement(
      product: product,
      warehouse: warehouse,
      type: type,
      quantity: quantity,
      // An issue leaves at the average cost; only a receipt brings its own.
      unitCost: type == 'IN' ? unitCost : asDouble(product['costPrice']),
      date: date,
      reference: asStringOrNull(body['reference'])?.trim(),
      notes: asStringOrNull(body['notes'])?.trim(),
      account: account,
    );

    final stock = asInt(product['stockLevel']);
    if (type == 'OUT' && stock <= asInt(product['reorderPoint'])) {
      final label = asString(product['nameAr'], fallback: productName);
      _notify(
        'مخزون منخفض',
        '«$label» وصل إلى $stock — تحت حد إعادة الطلب.',
      );
    }
    return DemoResponse.created(_movementJson(movement));
  }

  /// Appends one row to the register (newest first) and, unless
  /// [updateProduct] is false, moves the product's stock level and — on a
  /// receipt — its moving average cost.
  Map<String, dynamic> _recordMovement({
    required Map<String, dynamic> product,
    required Map<String, dynamic> warehouse,
    required String type,
    required int quantity,
    required double unitCost,
    required DateTime date,
    String? reference,
    String? notes,
    DemoAccount? account,
    bool updateProduct = true,
  }) {
    if (updateProduct) {
      final stock = asInt(product['stockLevel']);
      if (type == 'IN') {
        final cost = asDouble(product['costPrice']);
        final average = stock <= 0
            ? unitCost
            : (stock * cost + quantity * unitCost) / (stock + quantity);
        product['costPrice'] = _money(average);
        product['stockLevel'] = stock + quantity;
      } else {
        product['stockLevel'] = stock - quantity;
      }
    }
    final id = _nextMovementId++;
    final movement = <String, dynamic>{
      'id': id,
      'movementNumber': 'SM-${date.year}-${id.toString().padLeft(5, '0')}',
      'date': _iso(date),
      'type': type,
      'productId': product['id'],
      'warehouseId': warehouse['id'],
      'quantity': '$quantity',
      'unitCost': _money(unitCost),
      'reference': (reference == null || reference.isEmpty) ? null : reference,
      'notes': (notes == null || notes.isEmpty) ? null : notes,
      'createdById': account == null ? null : int.parse(account.id),
      'createdByName': account?.nameAr,
    };
    _movements.insert(0, movement);
    return movement;
  }

  /// Books a till sale's units out of the warehouses that hold them, the
  /// default store first. The caller has already moved the stock level.
  void _issueForSale(
    Map<String, dynamic> product,
    int quantity, {
    required String reference,
    required DemoAccount account,
    required DateTime date,
  }) {
    if (_warehouses.isEmpty) return;
    final productId = asInt(product['id']);
    int rank(Map<String, dynamic> w) => w['isDefault'] == true ? 0 : 1;
    final ordered = [..._warehouses]..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : asInt(a['id']).compareTo(asInt(b['id']));
      });

    var left = quantity;
    for (final warehouse in ordered) {
      if (left <= 0) break;
      final onHand = _onHand(productId, asInt(warehouse['id']));
      final take = left < onHand ? left : onHand;
      if (take <= 0) continue;
      _recordMovement(
        product: product,
        warehouse: warehouse,
        type: 'OUT',
        quantity: take,
        unitCost: asDouble(product['costPrice']),
        date: date,
        reference: reference,
        notes: 'بيع — نقاط البيع',
        account: account,
        updateProduct: false,
      );
      left -= take;
    }
    if (left > 0) {
      // More sold than the register holds (stock set outside it): book the
      // rest on the default store rather than lose it.
      _recordMovement(
        product: product,
        warehouse: ordered.first,
        type: 'OUT',
        quantity: left,
        unitCost: asDouble(product['costPrice']),
        date: date,
        reference: reference,
        notes: 'بيع — نقاط البيع',
        account: account,
        updateProduct: false,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Banking
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> _bankLinesFor(
    int accountId,
    Map<String, dynamic> query,
  ) {
    final from = asDateOrNull(query['from']);
    final lines = _bankLines[accountId] ?? const <Map<String, dynamic>>[];
    return lines.where((l) {
      final d = asDateOrNull(l['transactionDate']);
      return from == null || d == null || !d.isBefore(from);
    }).toList();
  }

  void _addBankLine({
    required int accountId,
    required double amount,
    required bool credit,
    required String description,
    DateTime? date,
    bool reconciled = false,
  }) {
    _bankLines.putIfAbsent(accountId, () => []).insert(0, {
      'id': _nextBankLineId++,
      'transactionDate': _iso(date ?? _now),
      'description': description,
      // This endpoint reports minor units (halalas), like the real one.
      'amount': (amount.abs() * 100).round().toString(),
      'type': credit ? 'CREDIT' : 'DEBIT',
      'status': reconciled ? 'RECONCILED' : 'UNRECONCILED',
      'currency': 'SAR',
    });
    for (final a in _bankAccounts) {
      if (a['id'] == accountId) {
        final balance = asDouble(a['currentBalance']) + (credit ? amount : -amount);
        a['currentBalance'] = _money(balance);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // HR & expenses
  // ---------------------------------------------------------------------------

  /// The claim line categories the live DTO accepts.
  static const List<String> _expenseCategories = [
    'TRAVEL',
    'MEALS',
    'ACCOMMODATION',
    'SUPPLIES',
    'COMMUNICATION',
    'TRAINING',
    'ENTERTAINMENT',
    'OTHER',
  ];

  /// Company-wide figures (the dashboard, the sales report) need a report
  /// grant over the whole company: a role limited to its own records — an
  /// employee, a sales rep — gets a 403, as does one without reports at all.
  static DemoResponse? _companyFiguresGuard(AccessPolicy policy) {
    if (policy.seesCompanyFigures) return null;
    return DemoResponse.error(
      403,
      'FORBIDDEN',
      'Company figures are not part of your role.',
    );
  }

  static bool _ownOnly(AccessPolicy policy, ErpEntity entity) =>
      policy.can(AccessRequest(entity, ErpAction.list)).grant ==
      Grant.ownOnly;

  List<Map<String, dynamic>> _visibleEmployees(
    DemoAccount account,
    AccessPolicy policy,
  ) {
    if (!_ownOnly(policy, ErpEntity.employee)) return _employees;
    return _employees.where((e) => e['id'] == account.employeeId).toList();
  }

  List<Map<String, dynamic>> _visibleClaims(
    DemoAccount account,
    AccessPolicy policy,
  ) {
    if (!_ownOnly(policy, ErpEntity.expenseClaim)) return _claims;
    return _claims.where((c) => c['employeeId'] == account.employeeId).toList();
  }

  DemoResponse _withClaim(
    String rawId,
    DemoResponse Function(Map<String, dynamic> claim) run,
  ) {
    final id = int.tryParse(rawId);
    for (final claim in _claims) {
      if (id != null && claim['id'] == id) return run(claim);
    }
    return DemoResponse.error(404, 'NOT_FOUND', 'Expense claim not found.');
  }

  DemoResponse _viewClaim(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> claim,
  ) {
    final denied = _guard(policy, ErpEntity.expenseClaim, ErpAction.view);
    if (denied != null) return denied;
    // Someone limited to their own claims learns nothing about the others —
    // not even that they exist.
    if (_ownOnly(policy, ErpEntity.expenseClaim) &&
        claim['employeeId'] != account.employeeId) {
      return DemoResponse.error(404, 'NOT_FOUND', 'Expense claim not found.');
    }
    return DemoResponse.ok(claim);
  }

  /// `POST /hr/expense-claims/{id}/approve|reject|reimburse`.
  ///
  /// A claim is filed `PENDING` (submitted), decided by someone other than
  /// whoever filed it, and an approved claim is paid out (`REIMBURSED`) from
  /// the main account — the reference machine's approve → post.
  DemoResponse _claimAction(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> claim,
    String verb,
    Map<String, dynamic> body,
  ) {
    final action = switch (verb.trim().toLowerCase()) {
      'approve' => ErpAction.approve,
      'reject' => ErpAction.reject,
      'reimburse' || 'pay' || 'post' => ErpAction.post,
      _ => null,
    };
    if (action == null) {
      return DemoResponse.error(404, 'NOT_FOUND', 'Unknown action "$verb".');
    }

    final state = DocumentState.fromApi(asStringOrNull(claim['status']));
    final createdBy = asStringOrNull(claim['createdById']);
    final total = asDouble(claim['totalAmount']);
    final denied = _guard(
      policy,
      ErpEntity.expenseClaim,
      action,
      state: state,
      createdBy: createdBy,
      submittedBy: createdBy,
      amount: total,
    );
    if (denied != null) return denied;

    // Nobody decides on money claimed for themselves, whoever typed it in.
    if (account.employeeId != null &&
        claim['employeeId'] == account.employeeId) {
      return DemoResponse.error(
        403,
        'FORBIDDEN',
        'You cannot decide on your own expense claim.',
      );
    }

    final reason = asString(body['reason']).trim();
    if (action == ErpAction.reject && reason.isEmpty) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'reason should not be empty',
      );
    }

    final next = state.next(action);
    final status = switch (next) {
      DocumentState.approved => 'APPROVED',
      DocumentState.rejected => 'REJECTED',
      DocumentState.posted => 'REIMBURSED',
      _ => null,
    };
    if (status == null) {
      return DemoResponse.error(
        409,
        'INVALID_STATE',
        '${action.label(false)} is not allowed from ${state.label(false)}.',
      );
    }

    final number = asString(claim['claimNumber']);
    final who = account.nameAr;
    final employeeName = asString(asMap(claim['employees'])['name']);
    final at = _clock();
    claim['status'] = status;
    claim['decidedById'] = int.parse(account.id);
    claim['decidedByName'] = who;
    claim['decidedAt'] = _iso(at);

    switch (action) {
      case ErpAction.approve:
        _notify(
          'تم اعتماد المصروف $number',
          'اعتمد $who مطالبة $employeeName بقيمة ${_money(total)} ر.س.',
        );
      case ErpAction.reject:
        claim['rejectionReason'] = reason;
        _notify('تم رفض المصروف $number', 'رفضها $who: $reason');
      case ErpAction.post:
        claim['reimbursedAt'] = _iso(at);
        _addBankLine(
          accountId: 1,
          amount: total,
          credit: false,
          description: 'صرف مطالبة مصروف $number — $employeeName',
          date: at,
        );
        _notify(
          'تم صرف المصروف $number',
          'صُرف ${_money(total)} ر.س إلى $employeeName من الحساب الرئيسي.',
        );
      default:
        break;
    }
    return DemoResponse.ok(claim);
  }

  DemoResponse _createClaim(
    DemoAccount account,
    AccessPolicy policy,
    Map<String, dynamic> body,
  ) {
    final denied = _guard(policy, ErpEntity.expenseClaim, ErpAction.create);
    if (denied != null) return denied;

    final employeeId = asInt(body['employeeId']);
    Map<String, dynamic>? employee;
    for (final e in _employees) {
      if (e['id'] == employeeId) employee = e;
    }
    if (employee == null) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'employeeId must be an existing employee',
      );
    }
    if (_ownOnly(policy, ErpEntity.expenseClaim) &&
        employeeId != account.employeeId) {
      return DemoResponse.error(
        403,
        'FORBIDDEN',
        'You can only file expense claims for yourself.',
      );
    }

    final input = asMapList(body['lines']);
    if (input.isEmpty) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'lines must contain at least 1 element',
      );
    }
    // The same line rules the live DTO enforces (probed 2026-07-30).
    var total = 0.0;
    final lines = <Map<String, dynamic>>[];
    for (final l in input) {
      final category = asString(l['category']).trim().toUpperCase();
      if (!_expenseCategories.contains(category)) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'lines.category must be one of the following values: '
              '${_expenseCategories.join(', ')}',
        );
      }
      final description = asString(l['description']).trim();
      if (description.length < 2) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'lines.description must be longer than or equal to 2 characters',
        );
      }
      final amount = asDouble(l['amount']);
      if (amount < 0.01) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'lines.amount must not be less than 0.01',
        );
      }
      if (asDateOrNull(l['date']) == null) {
        return DemoResponse.error(
          400,
          'VALIDATION_ERROR',
          'lines.date must be a valid ISO 8601 date string',
        );
      }
      total += amount;
      lines.add({
        'id': _nextClaimLineId++,
        'expenseType': category,
        'description': description,
        'amount': _money(amount),
        'date': l['date'],
      });
    }
    final id = _nextClaimId++;
    final claim = <String, dynamic>{
      'id': id,
      'claimNumber': 'EC-${id.toString().padLeft(5, '0')}',
      'employeeId': employeeId,
      'claimDate': asString(body['date'], fallback: _iso(_now)),
      'totalAmount': _money(_round(total)),
      'status': 'PENDING',
      'notes': body['description'],
      'createdById': int.parse(account.id),
      'createdByName': account.nameAr,
      'employees': {
        'name': employee['nameAr'],
        'employeeNumber': employee['employeeNumber'],
      },
      'lines': lines,
    };
    _claims.insert(0, claim);
    _notify(
      'طلب مصروف جديد',
      'قدّم ${asString(employee['nameAr'])} مصروفًا بقيمة ${_money(total)} ر.س.',
    );
    return DemoResponse.created(claim);
  }

  // ---------------------------------------------------------------------------
  // Notifications
  // ---------------------------------------------------------------------------

  void _notify(String title, String body, {DateTime? at}) {
    _notifications.insert(0, {
      'id': '${_nextNotificationId++}',
      'title': title,
      'body': body,
      'createdAt': _iso(at ?? DateTime.now()),
    });
    if (_notifications.length > _maxNotifications) {
      _notifications.removeRange(_maxNotifications, _notifications.length);
    }
  }

  bool _isRead(Map<String, dynamic> n, DemoAccount account) =>
      _readBy[asString(n['id'])]?.contains(account.id) ?? false;

  int _unreadCount(DemoAccount account) =>
      _notifications.where((n) => !_isRead(n, account)).length;

  Map<String, dynamic> _notificationPage(
    DemoAccount account,
    Map<String, dynamic> query,
  ) {
    final unreadOnly = asBool(query['unreadOnly']);
    final rows = _notifications
        .where((n) => !unreadOnly || !_isRead(n, account))
        .toList();
    var start = asInt(query['cursor']);
    if (start < 0 || start > rows.length) start = 0;
    var limit = asInt(query['limit'], fallback: 20);
    if (limit < 1) limit = 1;
    if (limit > 200) limit = 200;
    final end = start + limit > rows.length ? rows.length : start + limit;
    return {
      'data': [
        for (final n in rows.sublist(start, end))
          {...n, 'isRead': _isRead(n, account)},
      ],
      'nextCursor': end < rows.length ? '$end' : null,
    };
  }

  // ---------------------------------------------------------------------------
  // CFO 360
  // ---------------------------------------------------------------------------

  DemoResponse _cfo360(
    DemoAccount account,
    String method,
    List<String> path,
    Map<String, dynamic> body,
  ) {
    if (!account.modules.contains('cfo360')) {
      return DemoResponse.error(
        403,
        'MODULE_DISABLED',
        'CFO 360 is not enabled for this account.',
      );
    }
    final asOf = _iso(DateTime.now());
    switch ((method, path)) {
      case ('GET', ['platform', 'overview']):
        return DemoResponse.ok(demoCfoOverview(asOf));
      case ('GET', ['controls', 'critical']):
        return DemoResponse.ok(demoCfoControls(asOf));
      case ('GET', ['platform', 'services']):
        return DemoResponse.ok(demoCfoServices());
      case ('GET', ['platform', 'catalogue']):
        return DemoResponse.ok(demoCfoCatalogue());
      case ('GET', ['team']):
        return DemoResponse.ok(demoCfoTeam());
      case ('GET', ['team', 'workload']):
        return DemoResponse.ok(demoCfoWorkload());
      case ('GET', ['engagements']):
        return DemoResponse.ok(_engagements);
      case ('GET', ['engagements', 'composer']):
        return DemoResponse.ok(demoCfoComposer(_openEngagements));
      case ('GET', ['engagements', 'sla', 'watch']):
        return DemoResponse.ok(demoCfoSlaWatch());
      case ('GET', ['operations', 'recipes']):
        return DemoResponse.ok(demoCfoRecipes());
      case ('GET', ['operations', 'runs']):
        return DemoResponse.ok(demoCfoRuns());
      case ('POST', ['engagements']):
        return _createEngagement(account, body);
    }
    return DemoResponse.error(404, 'NOT_FOUND', 'Not part of the demo.');
  }

  int get _openEngagements => _engagements
      .where(
        (e) => !const {'CLOSED', 'CANCELLED'}.contains(asString(e['status'])),
      )
      .length;

  DemoResponse _createEngagement(
    DemoAccount account,
    Map<String, dynamic> body,
  ) {
    final title = asString(body['title']).trim();
    if (title.length < 3) {
      return DemoResponse.error(
        400,
        'VALIDATION_ERROR',
        'title must be longer than or equal to 3 characters',
      );
    }
    final serviceKey = asString(body['serviceKey']);
    final departmentKey = asString(body['departmentKey']);
    Map<String, dynamic>? service;
    Map<String, dynamic>? department;
    for (final d in asMapList(demoCfoServices()['departments'])) {
      if (d['key'] != departmentKey) continue;
      department = d;
      for (final s in asMapList(d['services'])) {
        if (s['key'] == serviceKey) service = s;
      }
    }
    if (service == null || department == null) {
      return DemoResponse.ok({'outcome': 'REJECTED'});
    }
    if (service['status'] != 'ACTIVE') {
      return DemoResponse.ok({'outcome': 'BLOCKED'});
    }
    final type = asString(body['engagementType'], fallback: 'ADVISORY');
    final typeName = _typeNames[type] ?? (type, type);
    final engagement = _engagement(
      title: title,
      status: 'DISCOVERY',
      typeKey: type,
      typeNameEn: typeName.$1,
      typeNameAr: typeName.$2,
      service: service,
      department: department,
      targetEnd: _now.add(const Duration(days: 21)),
      tasks: (3, 0, 0),
    );
    _engagements.insert(0, engagement);
    _notify(
      'ارتباط جديد في CFO 360',
      'طلب ${account.nameAr} «$title».',
    );
    return DemoResponse.created({
      'outcome': 'CREATED',
      'engagement': engagement,
    });
  }

  static const Map<String, (String, String)> _typeNames = {
    'ADVISORY': ('Advisory', 'استشارة'),
    'PROJECT': ('Project', 'مشروع'),
    'REVIEW': ('Review', 'مراجعة'),
  };

  Map<String, dynamic> _engagement({
    required String title,
    required String status,
    required String typeKey,
    required String typeNameEn,
    required String typeNameAr,
    required Map<String, dynamic> service,
    required Map<String, dynamic> department,
    required DateTime targetEnd,
    required (int total, int done, int blocked) tasks,
  }) {
    final id = _nextEngagementId++;
    return {
      'id': id,
      'engagementNumber': 'ENG-${_now.year}-${id.toString().padLeft(4, '0')}',
      'title': title,
      'titleAr': title,
      'status': status,
      'engagementType': typeKey,
      'engagementTypeNameEn': typeNameEn,
      'engagementTypeNameAr': typeNameAr,
      'serviceNameEn': service['nameEn'],
      'serviceNameAr': service['nameAr'],
      'departmentNameEn': department['nameEn'],
      'departmentNameAr': department['nameAr'],
      'ownerRoleNameEn': 'Virtual CFO',
      'ownerRoleNameAr': 'المدير المالي الافتراضي',
      'targetEndDate': _iso(targetEnd),
      'tasks': {'total': tasks.$1, 'done': tasks.$2, 'blocked': tasks.$3},
    };
  }

  // ---------------------------------------------------------------------------
  // Persistence — see DemoDatabase
  // ---------------------------------------------------------------------------

  /// Bumped whenever the stored shape changes: an older snapshot is set aside
  /// and the sample company is seeded afresh.
  /// 3 added the users table; a version-2 save is still read (its accounts
  /// are seeded, its company kept).
  static const int snapshotVersion = 3;

  /// The whole company as plain JSON-encodable data.
  Map<String, dynamic> snapshot() => {
        'version': snapshotVersion,
        'savedAt': _iso(DateTime.now()),
        'users': _users,
        'customers': _customers,
        'products': _products,
        'invoices': _invoices,
        'bankAccounts': _bankAccounts,
        'bankLines': {
          for (final entry in _bankLines.entries) '${entry.key}': entry.value,
        },
        'employees': _employees,
        'claims': _claims,
        'notifications': _notifications,
        'readBy': {
          for (final entry in _readBy.entries) entry.key: entry.value.toList(),
        },
        'engagements': _engagements,
        'posSales': _posSales,
        'warehouses': _warehouses,
        'movements': _movements,
        'counters': {
          'invoice': _nextInvoiceId,
          'line': _nextLineId,
          'bankLine': _nextBankLineId,
          'claim': _nextClaimId,
          'claimLine': _nextClaimLineId,
          'notification': _nextNotificationId,
          'engagement': _nextEngagementId,
          'posSale': _nextPosSaleId,
          'product': _nextProductId,
          'warehouse': _nextWarehouseId,
          'movement': _nextMovementId,
        },
      };

  /// Replaces the company with one saved by [snapshot].
  ///
  /// Returns false — and changes nothing — when [data] is not a snapshot this
  /// build can read (another version, or damaged).
  bool restore(Map<String, dynamic> data) {
    final version = asInt(data['version']);
    if (version != snapshotVersion && version != 2) return false;
    final counters = asMap(data['counters']);
    if (counters.isEmpty || asMapList(data['products']).isEmpty) return false;

    // Fresh growable copies: the backend inserts into these lists.
    void fill(List<Map<String, dynamic>> target, Object? source) => target
      ..clear()
      ..addAll(asMapList(source));

    fill(_users, data['users']);
    // A save from before the users table: same company, accounts seeded.
    if (_users.isEmpty) _seedUsers();
    fill(_customers, data['customers']);
    fill(_products, data['products']);
    fill(_invoices, data['invoices']);
    fill(_bankAccounts, data['bankAccounts']);
    fill(_employees, data['employees']);
    fill(_claims, data['claims']);
    fill(_notifications, data['notifications']);
    fill(_engagements, data['engagements']);
    fill(_posSales, data['posSales']);
    fill(_warehouses, data['warehouses']);
    fill(_movements, data['movements']);

    _bankLines.clear();
    asMap(data['bankLines']).forEach((key, value) {
      final id = int.tryParse(key);
      if (id != null) _bankLines[id] = List.of(asMapList(value));
    });
    _readBy.clear();
    asMap(data['readBy']).forEach((key, value) {
      if (value is List) _readBy[key] = {for (final v in value) '$v'};
    });
    _replies.clear();

    int next(String key) => asInt(counters[key], fallback: 1);
    _nextInvoiceId = next('invoice');
    _nextLineId = next('line');
    _nextBankLineId = next('bankLine');
    _nextClaimId = next('claim');
    _nextClaimLineId = next('claimLine');
    _nextNotificationId = next('notification');
    _nextEngagementId = next('engagement');
    _nextPosSaleId = next('posSale');
    _nextProductId = next('product');
    _nextWarehouseId = next('warehouse');
    _nextMovementId = next('movement');
    // Logins and staff added since this company was saved.
    _addMissingSeedRows();
    return true;
  }

  /// Throws everything away and seeds the sample company again.
  void reseed() {
    for (final list in [
      _users,
      _customers,
      _products,
      _invoices,
      _bankAccounts,
      _employees,
      _claims,
      _notifications,
      _engagements,
      _posSales,
      _warehouses,
      _movements,
    ]) {
      list.clear();
    }
    _bankLines.clear();
    _readBy.clear();
    _replies.clear();
    _nextInvoiceId = 1;
    _nextLineId = 1;
    _nextBankLineId = 1;
    _nextClaimId = 1;
    _nextClaimLineId = 1;
    _nextNotificationId = 1;
    _nextEngagementId = 1;
    _nextPosSaleId = 1;
    _nextProductId = 1;
    _nextWarehouseId = 1;
    _nextMovementId = 1;
    _seed();
  }

  // ---------------------------------------------------------------------------
  // Seed data — a sample contracting company
  // ---------------------------------------------------------------------------

  static String _iso(DateTime d) => d.toUtc().toIso8601String();

  DateTime _daysAgo(int days) => DateTime(_now.year, _now.month, _now.day)
      .subtract(Duration(days: days))
      .add(const Duration(hours: 10));

  void _seed() {
    _seedUsers();
    _seedCustomers();
    _seedProducts();
    _seedWarehouses();
    _seedStockMovements();
    _seedInvoices();
    _seedBanking();
    _seedEmployeesAndClaims();
    _seedEngagements();
    _seedNotifications();
  }

  /// The sign-in accounts: one per sample persona (password
  /// [kDemoAccountPassword]) and the client account
  /// ([kClientAccountPassword]).
  void _seedUsers() {
    _users
      ..clear()
      ..addAll([
        for (final account in kDemoAccounts)
          _userRow(account, kDemoAccountPassword),
        _userRow(kClientAccount, kClientAccountPassword),
      ]);
  }

  void _seedCustomers() {
    const rows = [
      ('شركة النخبة للتجارة', '300111222300003', 'info@nukhba.sa', 200000, 30),
      ('مؤسسة الأفق للمقاولات', '300222333400003', 'ap@ufuq.sa', 150000, 45),
      ('مجموعة الراية القابضة', '300333444500003', 'finance@raya.sa', 500000, 60),
      ('شركة البناء الحديث', '300444555600003', 'pay@binaa.sa', 120000, 30),
      ('مصنع الخليج للبلاستيك', '300555666700003', 'ar@gulfplast.sa', 80000, 30),
      ('شركة الواحة للخدمات', '300666777800003', 'acc@waha.sa', 60000, 15),
      ('مكتب السلام الهندسي', '300777888900003', 'office@salam.sa', 40000, 30),
      ('شركة المدار اللوجستية', '300888999000003', 'billing@madar.sa', 90000, 30),
    ];
    var id = 1;
    for (final (name, vat, email, limit, terms) in rows) {
      _customers.add({
        'id': id,
        'name': name,
        'vatNumber': vat,
        'email': email,
        'phone': '+9665${(50000000 + id * 1234567).toString().substring(0, 8)}',
        'creditLimit': _money(limit.toDouble()),
        'balance': '0.00',
        'paymentTermsDays': terms,
      });
      id++;
    }
  }

  void _seedProducts() {
    const rows = [
      ('CEM-50', 'Portland cement 50kg', 'أسمنت بورتلاندي 50 كجم', 'مواد بناء', 18.0, 24.5, 200, 640),
      ('STL-12', 'Rebar 12mm (ton)', 'حديد تسليح 12 مم (طن)', 'مواد بناء', 2650.0, 3100.0, 10, 42),
      ('BLK-20', 'Concrete block 20cm', 'بلوك خرساني 20 سم', 'مواد بناء', 2.1, 3.25, 1000, 750),
      ('SND-01', 'Washed sand (m³)', 'رمل مغسول (م³)', 'مواد بناء', 45.0, 70.0, 50, 310),
      ('PNT-18', 'Exterior paint 18L', 'دهان خارجي 18 لتر', 'تشطيبات', 160.0, 235.0, 30, 12),
      ('TIL-60', 'Porcelain tile 60x60 (m²)', 'بلاط بورسلان 60×60 (م²)', 'تشطيبات', 38.0, 59.0, 150, 520),
      ('PIP-04', 'PVC pipe 4" (6m)', 'ماسورة PVC 4 بوصة (6 م)', 'سباكة', 42.0, 65.0, 40, 0),
      ('CBL-16', 'Copper cable 16mm (m)', 'كابل نحاس 16 مم (م)', 'كهرباء', 21.0, 32.0, 300, 1800),
      ('SRV-ENG', 'Site engineering (day)', 'إشراف هندسي (يوم)', 'خدمات', 0.0, 1500.0, 0, 999),
      ('SRV-TRN', 'Crane rental (hour)', 'تأجير رافعة (ساعة)', 'خدمات', 0.0, 450.0, 0, 999),
    ];
    const units = {
      'CEM-50': 'BAG',
      'STL-12': 'TON',
      'BLK-20': 'EA',
      'SND-01': 'M3',
      'PNT-18': 'EA',
      'TIL-60': 'M2',
      'PIP-04': 'EA',
      'CBL-16': 'M',
      'SRV-ENG': 'DAY',
      'SRV-TRN': 'HR',
    };
    var id = 1;
    for (final (sku, name, nameAr, category, cost, price, reorder, stock)
        in rows) {
      _products.add({
        'id': id++,
        'sku': sku,
        'name': name,
        'nameAr': nameAr,
        'category': category,
        'costPrice': _money(cost),
        'sellingPrice': _money(price),
        'reorderPoint': '$reorder',
        'safetyStock': '0',
        'unitOfMeasure': units[sku] ?? 'EA',
        'isActive': true,
        // Services are sold but never stocked.
        'trackInventory': category != 'خدمات',
        'stockLevel': stock,
      });
    }
    _nextProductId = id;
  }

  void _seedWarehouses() {
    const rows = [
      ('WH-RUH', 'Main store — Riyadh', 'المستودع الرئيسي — الرياض',
          'الرياض، حي السلي'),
      ('WH-JED', 'Site store — Jeddah', 'مستودع موقع جدة',
          'جدة، طريق الملك عبدالعزيز'),
      ('WH-DMM', 'Eastern store — Dammam', 'مستودع الدمام',
          'الدمام، المدينة الصناعية الثانية'),
    ];
    for (final (code, name, nameAr, location) in rows) {
      final id = _nextWarehouseId++;
      _warehouses.add({
        'id': id,
        'code': code,
        'name': name,
        'nameAr': nameAr,
        'location': location,
        'isDefault': id == 1,
        'isActive': true,
      });
    }
  }

  /// Three months of receipts, issues and a transfer. Each stocked product
  /// opens with the balance that makes its register add up to the stock
  /// level it was seeded with, so the per-warehouse figures always reconcile.
  void _seedStockMovements() {
    // (product, warehouse, daysAgo, type, quantity, unitCost, reference, note)
    const moves = <(int, int, int, String, int, double, String, String)>[
      (1, 1, 60, 'IN', 400, 17.5, 'GRN-2026-0012', 'استلام من مصنع اليمامة'),
      (1, 1, 45, 'OUT', 300, 17.75, 'MI-2026-0031', 'صرف لمشروع برج الراية'),
      (1, 1, 30, 'OUT', 120, 17.75, 'ST-2026-0004', 'تحويل إلى مستودع جدة'),
      (1, 2, 30, 'IN', 120, 17.75, 'ST-2026-0004', 'تحويل من المستودع الرئيسي'),
      (1, 2, 8, 'OUT', 60, 17.75, 'MI-2026-0044', 'صرف لموقع جدة'),
      (1, 1, 4, 'IN', 200, 18.2, 'GRN-2026-0019', 'استلام دفعة جديدة'),
      (2, 1, 50, 'IN', 20, 2600, 'GRN-2026-0014', 'استلام من مصنع الحديد الوطني'),
      (2, 1, 20, 'OUT', 8, 2650, 'MI-2026-0038', 'صرف لمشروع برج الراية'),
      (3, 1, 55, 'IN', 2000, 2.05, 'GRN-2026-0013', 'استلام بلوك من مصنع الرياض'),
      (3, 1, 35, 'OUT', 1500, 2.1, 'MI-2026-0033', 'صرف لمشروع مجمع الأفق'),
      (3, 1, 14, 'OUT', 600, 2.1, 'MI-2026-0040', 'صرف لمشروع برج الراية'),
      (4, 2, 40, 'IN', 200, 44, 'GRN-2026-0016', 'توريد رمل لموقع جدة'),
      (4, 2, 10, 'OUT', 90, 45, 'MI-2026-0042', 'صرف لأعمال الخرسانة'),
      (5, 1, 70, 'IN', 40, 158, 'GRN-2026-0010', 'استلام دهانات من الجزيرة'),
      (5, 1, 33, 'OUT', 30, 160, 'MI-2026-0034', 'صرف لأعمال التشطيب'),
      (5, 1, 6, 'OUT', 18, 160, 'MI-2026-0045', 'صرف لأعمال التشطيب'),
      (6, 3, 28, 'IN', 300, 37.5, 'GRN-2026-0017', 'استلام بلاط لمستودع الدمام'),
      (6, 1, 16, 'OUT', 180, 38, 'MI-2026-0039', 'صرف لمشروع مجمع الأفق'),
      (7, 1, 25, 'OUT', 35, 42, 'MI-2026-0036', 'صرف لأعمال السباكة'),
      (7, 1, 3, 'OUT', 25, 42, 'MI-2026-0046', 'صرف لأعمال السباكة'),
      (8, 1, 20, 'IN', 1500, 20.5, 'GRN-2026-0018', 'استلام كابلات نحاس'),
      (8, 1, 9, 'OUT', 700, 21, 'MI-2026-0041', 'صرف لأعمال الكهرباء'),
    ];

    final net = <int, int>{};
    for (final (product, _, _, type, quantity, _, _, _) in moves) {
      net[product] = (net[product] ?? 0) + (type == 'IN' ? quantity : -quantity);
    }
    final rows = <(int, int, int, String, int, double, String, String)>[
      for (final p in _products)
        if (p['trackInventory'] != false)
          (
            asInt(p['id']),
            1,
            90,
            'IN',
            asInt(p['stockLevel']) - (net[asInt(p['id'])] ?? 0),
            asDouble(p['costPrice']),
            'OB-${_now.year}',
            'رصيد افتتاحي',
          ),
      ...moves,
    ]
      // Oldest first, so the register ends newest first.
      ..sort((a, b) => b.$3.compareTo(a.$3));

    for (final (productId, warehouseId, daysAgo, type, quantity, cost, ref,
            note) in rows) {
      if (quantity <= 0) continue;
      _recordMovement(
        product: _productById(productId),
        warehouse: _warehouseById(warehouseId),
        type: type,
        quantity: quantity,
        unitCost: cost,
        date: _daysAgo(daysAgo),
        reference: ref,
        notes: note,
        updateProduct: false,
      );
    }
  }

  void _seedInvoices() {
    // (customer, daysAgo, status, createdBy, submittedBy, branch,
    //  lines [(product, quantity)], paidShare, dueInDays, notes)
    final rows = <(
      int,
      int,
      String,
      int,
      int?,
      int,
      List<(int, double)>,
      double,
      int,
      String?,
    )>[
      // Billed today, so the dashboard's "this month" is never empty — not
      // even on the 1st, when everything else is last month's.
      (2, 0, 'PAID', 5, 5, 1, [(1, 250), (3, 1200)], 1, 30, 'تحصيل نقدي'),
      (4, 0, 'PARTIALLY_PAID', 5, 5, 1, [(2, 6), (6, 80)], 0.4, 30, null),
      (1, 1, 'DRAFT', 5, null, 1, [(1, 120), (3, 800)], 0, 30, null),
      (6, 3, 'DRAFT', 3, null, 2, [(9, 4)], 0, 15, 'Ref: PO-7731'),
      (4, 2, 'SUBMITTED', 5, 5, 1, [(5, 20), (6, 150)], 0, 30, null),
      (3, 4, 'SUBMITTED', 5, 5, 1, [(2, 18), (4, 60)], 0, 60, 'مشروع برج الراية'),
      (8, 5, 'SUBMITTED', 5, 5, 2, [(10, 16), (9, 3)], 0, 30, 'فرع جدة'),
      (2, 6, 'APPROVED', 5, 5, 1, [(1, 300), (4, 40)], 0, 45, null),
      (7, 8, 'REJECTED', 5, 5, 1, [(9, 10)], 0, 30,
          'سبب الرفض: سعر الإشراف أعلى من العقد'),
      (5, 9, 'POSTED', 5, 5, 1, [(7, 25), (8, 400)], 0, 30, null),
      (4, 52, 'POSTED', 5, 5, 1, [(6, 220), (5, 14)], 0, 30, 'متأخرة السداد'),
      (3, 20, 'PARTIALLY_PAID', 5, 5, 1, [(2, 9)], 0.5, 60, null),
      (1, 12, 'PAID', 5, 5, 1, [(1, 200), (3, 1500)], 1, 30, null),
      (2, 40, 'PAID', 5, 5, 1, [(2, 6), (4, 30)], 1, 45, null),
      (6, 70, 'PAID', 5, 5, 2, [(10, 30)], 1, 15, null),
      (8, 100, 'PAID', 5, 5, 2, [(9, 12), (10, 8)], 1, 30, null),
      (3, 130, 'PAID', 5, 5, 1, [(2, 14), (1, 400)], 1, 60, null),
      (5, 165, 'PAID', 5, 5, 1, [(8, 900), (7, 30)], 1, 30, null),
      (1, 200, 'PAID', 5, 5, 1, [(6, 300)], 1, 30, null),
      (2, 240, 'PAID', 5, 5, 1, [(2, 11)], 1, 45, null),
      (4, 280, 'PAID', 5, 5, 1, [(1, 500), (4, 90)], 1, 30, null),
      (7, 310, 'PAID', 5, 5, 1, [(9, 20)], 1, 30, null),
      (3, 335, 'PAID', 5, 5, 1, [(2, 20)], 1, 60, null),
      (5, 30, 'REVERSED', 5, 5, 1, [(8, 200)], 0, 30,
          'عُكست: خطأ في الكميات'),
      (6, 15, 'CANCELLED', 5, null, 2, [(10, 5)], 0, 15, null),
    ];

    // Oldest first, so ids and numbers grow with the date.
    rows.sort((a, b) => b.$2.compareTo(a.$2));
    for (final (
          customer,
          daysAgo,
          status,
          createdBy,
          submittedBy,
          branch,
          items,
          paidShare,
          dueIn,
          notes
        ) in rows) {
      final date = _daysAgo(daysAgo);
      final built = _buildLines([
        for (final (productId, quantity) in items)
          {
            'productId': productId,
            'description': asString(_productById(productId)['nameAr']),
            'quantity': quantity,
            'unitPrice': asDouble(_productById(productId)['sellingPrice']),
          },
      ], (_) {});
      if (built == null) continue;
      final (lines, totals) = built;
      final total = asDouble(totals['total']);
      final id = _nextInvoiceId++;
      _invoices.insert(0, {
        'id': id,
        'invoiceNumber':
            'INV-${date.year}-${id.toString().padLeft(4, '0')}',
        'date': _iso(date),
        'dueDate': _iso(date.add(Duration(days: dueIn))),
        'customerId': customer,
        ...totals,
        'paidAmount': _money(_round(total * paidShare)),
        'status': status,
        'notes': notes,
        'lines': lines,
        'createdById': createdBy,
        'submittedById': submittedBy,
        'branchId': branch,
        'reversalOfId': null,
      });
    }
  }

  void _seedBanking() {
    _bankAccounts.addAll([
      {
        'id': 1,
        'accountName': 'الحساب الجاري الرئيسي',
        'bankName': 'مصرف الراجحي',
        'accountNumber': '****4521',
        'iban': 'SA0380000000608010167519',
        'currency': 'SAR',
        'openingBalance': '650000.00',
        'currentBalance': '650000.00',
        'isActive': true,
        'isDefault': true,
      },
      {
        'id': 2,
        'accountName': 'حساب المشاريع',
        'bankName': 'البنك الأهلي السعودي',
        'accountNumber': '****9087',
        'iban': 'SA4410000001234567891234',
        'currency': 'SAR',
        'openingBalance': '420000.00',
        'currentBalance': '420000.00',
        'isActive': true,
        'isDefault': false,
      },
      {
        'id': 3,
        'accountName': 'حساب الرواتب',
        'bankName': 'بنك الرياض',
        'accountNumber': '****3310',
        'iban': 'SA1520000002345678901234',
        'currency': 'SAR',
        'openingBalance': '180000.00',
        'currentBalance': '180000.00',
        'isActive': true,
        'isDefault': false,
      },
    ]);

    const moves = [
      (1, 2, 48530.75, true, 'تحصيل من شركة النخبة للتجارة', false),
      (1, 4, 12650.00, false, 'سداد مورد — مصنع الحديد الوطني', false),
      (1, 9, 3200.00, false, 'رسوم كهرباء الموقع', true),
      (1, 13, 86250.00, true, 'تحصيل من مؤسسة الأفق للمقاولات', true),
      (1, 21, 5400.00, false, 'إيجار معدات', true),
      (2, 3, 150000.00, true, 'دفعة مقدمة — مشروع برج الراية', false),
      (2, 11, 64300.00, false, 'مواد بناء — مشروع برج الراية', true),
      (2, 27, 22800.00, false, 'مقاول باطن — أعمال كهرباء', true),
      (3, 6, 96500.00, false, 'رواتب الشهر', true),
      (3, 7, 100000.00, true, 'تحويل من الحساب الجاري', true),
    ];
    // Oldest first, so the newest movement ends at the top of each feed.
    final ordered = moves.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    for (final (account, daysAgo, amount, credit, text, reconciled) in ordered) {
      _addBankLine(
        accountId: account,
        amount: amount,
        credit: credit,
        description: text,
        date: _daysAgo(daysAgo),
        reconciled: reconciled,
      );
    }
  }

  /// The staff list, in id order (EMP-007… are the department logins).
  static const _seedStaff = [
    ('EMP-001', 'Faisal Al-Qahtani', 'فيصل القحطاني', 'المالية', 'المدير المالي'),
    ('EMP-002', 'Noura Al-Dosari', 'نورة الدوسري', 'المالية', 'محاسبة'),
    ('EMP-003', 'Ahmed Al-Ghamdi', 'أحمد الغامدي', 'المشاريع', 'مهندس موقع'),
    ('EMP-004', 'Reem Al-Zahrani', 'ريم الزهراني', 'الموارد البشرية', 'أخصائية موارد بشرية'),
    ('EMP-005', 'Omar Al-Shehri', 'عمر الشهري', 'التشغيل', 'مدير التشغيل'),
    ('EMP-006', 'Yousef Al-Harthi', 'يوسف الحارثي', 'المشاريع', 'مراقب عمال'),
    ('EMP-007', 'Khalid Al-Omari', 'خالد العمري', 'المبيعات', 'مندوب مبيعات'),
    ('EMP-008', 'Saad Al-Otaibi', 'سعد العتيبي', 'المستودعات', 'أمين مستودع'),
    ('EMP-009', 'Mona Al-Subaie', 'منى السبيعي', 'نقاط البيع', 'كاشير'),
  ];

  /// Adds every seed staff member and sign-in account a save is missing
  /// (matched by employee number / email), leaving existing rows untouched —
  /// so a company saved by an earlier version gains the new logins.
  void _addMissingSeedRows() {
    var nextEmployeeId = _employees.fold<int>(
          0,
          (max, e) => asInt(e['id']) > max ? asInt(e['id']) : max,
        ) +
        1;
    for (final (index, (number, name, nameAr, department, title))
        in _seedStaff.indexed) {
      if (_employees.any((e) => e['employeeNumber'] == number)) continue;
      // Seed ids are fixed (accounts point at them); fall back to the next
      // free one only if that id is somehow taken.
      final seedId = index + 1;
      final taken = _employees.any((e) => asInt(e['id']) == seedId);
      _employees.add({
        'id': taken ? nextEmployeeId++ : seedId,
        'employeeNumber': number,
        'name': name,
        'nameAr': nameAr,
        'department': department,
        'jobTitle': title,
        'isActive': true,
        'companyId': 1,
      });
    }
    _employees.sort((a, b) => asInt(a['id']).compareTo(asInt(b['id'])));

    for (final account in [...kDemoAccounts, kClientAccount]) {
      if (_users.any((u) => u['email'] == account.email)) continue;
      _users.add(
        _userRow(
          account,
          identical(account, kClientAccount)
              ? kClientAccountPassword
              : kDemoAccountPassword,
        ),
      );
    }
  }

  void _seedEmployeesAndClaims() {
    _addMissingSeedRows();

    // (employee, daysAgo, status, purpose, lines [(category, text, amount)])
    const claims = [
      // Today's, for the same reason as today's invoices.
      (6, 0, 'APPROVED', 'مستلزمات الموقع', [
        ('SUPPLIES', 'أشرطة تحذير وأقماع مرورية', 230.0),
        ('TRAVEL', 'نقل مواد إلى الموقع', 180.0),
      ]),
      (3, 2, 'PENDING', 'زيارة موقع جدة', [
        ('TRAVEL', 'تذكرة طيران الرياض — جدة', 850.0),
        ('ACCOMMODATION', 'فندق ليلتين', 640.0),
        ('MEALS', 'وجبات أثناء الرحلة', 185.0),
        ('TRAVEL', 'تاكسي من وإلى المطار', 120.0),
      ]),
      (3, 18, 'APPROVED', 'وجبات فريق الموقع', [
        ('MEALS', 'غداء فريق العمل', 320.0),
        ('MEALS', 'قهوة ومياه للموقع', 95.0),
      ]),
      (6, 5, 'PENDING', 'مستلزمات سلامة', [
        ('SUPPLIES', 'خوذ وقفازات', 410.0),
        ('SUPPLIES', 'سترات عاكسة', 260.0),
      ]),
      (2, 9, 'REIMBURSED', 'دورة تدريبية', [
        ('TRAINING', 'دورة IFRS', 1800.0),
        ('TRAVEL', 'مواصلات أيام الدورة', 150.0),
      ]),
      (5, 25, 'APPROVED', 'ضيافة عميل', [
        ('ENTERTAINMENT', 'عشاء عمل مع مجموعة الراية', 560.0),
      ]),
      (1, 40, 'REJECTED', 'اتصالات', [
        ('COMMUNICATION', 'باقة جوال', 300.0),
      ]),
      (5, 1, 'PENDING', 'رحلة عمل إلى الدمام', [
        ('TRAVEL', 'وقود السيارة', 220.0),
        ('ACCOMMODATION', 'فندق ليلة واحدة', 380.0),
        ('MEALS', 'عشاء عمل', 140.0),
      ]),
      (4, 3, 'PENDING', 'مستلزمات مكتب الموارد البشرية', [
        ('SUPPLIES', 'ورق طباعة وأحبار', 275.0),
        ('COMMUNICATION', 'بطاقات شحن للمكتب', 100.0),
      ]),
      (2, 6, 'PENDING', 'اشتراكات ورسوم', [
        ('COMMUNICATION', 'إنترنت ميداني للموقع', 199.0),
        ('OTHER', 'رسوم توثيق عقود', 350.0),
      ]),
      (6, 12, 'APPROVED', 'نقل العمال', [
        ('TRAVEL', 'حافلة نقل العمال لأسبوع', 1200.0),
        ('MEALS', 'وجبات العمال', 640.0),
      ]),
      (3, 30, 'REIMBURSED', 'أدوات قياس', [
        ('SUPPLIES', 'جهاز قياس مسافات ليزري', 540.0),
        ('SUPPLIES', 'ميزان ماء', 85.0),
      ]),
      (1, 15, 'APPROVED', 'اجتماع مجلس الإدارة', [
        ('ENTERTAINMENT', 'ضيافة الاجتماع', 780.0),
        ('OTHER', 'طباعة ملفات المجلس', 160.0),
      ]),
    ];
    // Who typed each claim in: the employee's own account, or HR for staff
    // with no sign-in (employee 6).
    const filedBy = {1: 3, 2: 5, 3: 8, 4: 6, 5: 4, 6: 6};
    const accountNames = {
      1: 'خالد العتيبي',
      3: 'فيصل القحطاني',
    };

    final ordered = claims.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    for (final (employeeId, daysAgo, status, note, lines) in ordered) {
      final employee = _employees[employeeId - 1];
      final date = _daysAgo(daysAgo);
      final claimId = _nextClaimId++;
      final createdBy = filedBy[employeeId] ?? 6;
      // The CFO's own claims are decided by the owner.
      final decidedBy = employeeId == 1 ? 1 : 3;
      // Decided the day after filing — or by now, for a claim filed today.
      final nextDay = date.add(const Duration(days: 1));
      final decidedAt = nextDay.isAfter(_now) ? _now : nextDay;
      _claims.insert(0, {
        'id': claimId,
        'claimNumber': 'EC-${claimId.toString().padLeft(5, '0')}',
        'employeeId': employeeId,
        'claimDate': _iso(date),
        'totalAmount': _money(lines.fold<double>(0, (s, l) => s + l.$3)),
        'status': status,
        'notes': note,
        'createdById': createdBy,
        'createdByName': createdBy == 6
            ? 'ريم الزهراني'
            : asString(employee['nameAr']),
        if (status != 'PENDING') ...{
          'decidedById': decidedBy,
          'decidedByName': accountNames[decidedBy],
          'decidedAt': _iso(decidedAt),
        },
        if (status == 'REJECTED')
          'rejectionReason': 'الباقة غير مشمولة في سياسة المصروفات',
        if (status == 'REIMBURSED')
          'reimbursedAt': _iso(date.add(const Duration(days: 2))),
        'employees': {
          'name': employee['nameAr'],
          'employeeNumber': employee['employeeNumber'],
        },
        'lines': [
          for (var i = 0; i < lines.length; i++)
            {
              'id': _nextClaimLineId++,
              'expenseType': lines[i].$1,
              'description': lines[i].$2,
              'amount': _money(lines[i].$3),
              // Spread over the days before the claim, newest line last.
              'date': _iso(
                date.subtract(Duration(days: lines.length - 1 - i)),
              ),
            },
        ],
      });
    }
  }

  void _seedEngagements() {
    final departments = asMapList(demoCfoServices()['departments']);
    Map<String, dynamic> service(int d, int s) =>
        asMapList(departments[d]['services'])[s];

    final seeds = [
      ('إقفال شهر سبتمبر', 'IN_PROGRESS', 'PROJECT', 1, 0, 9, (8, 5, 1)),
      ('حزمة مجلس الإدارة للربع الثالث', 'IN_PROGRESS', 'PROJECT', 0, 1, 14, (6, 2, 0)),
      ('مراجعة توقعات النقد', 'DISCOVERY', 'REVIEW', 2, 0, 20, (3, 0, 0)),
      ('الملخص التنفيذي لشهر أغسطس', 'CLOSED', 'ADVISORY', 0, 0, -20, (4, 4, 0)),
    ];
    for (final (title, status, type, d, s, endIn, tasks) in seeds.reversed) {
      final names = _typeNames[type] ?? (type, type);
      _engagements.insert(
        0,
        _engagement(
          title: title,
          status: status,
          typeKey: type,
          typeNameEn: names.$1,
          typeNameAr: names.$2,
          service: service(d, s),
          department: departments[d],
          targetEnd: _now.add(Duration(days: endIn)),
          tasks: tasks,
        ),
      );
    }
  }

  void _seedNotifications() {
    final rows = [
      (26, 'مرحبًا بك في النسخة التجريبية',
          'كل البيانات هنا تجريبية. جرّب الإنشاء والاعتماد والترحيل بحرية.'),
      (5, 'فاتورة متأخرة السداد',
          'فاتورة شركة البناء الحديث تجاوزت تاريخ الاستحقاق.'),
      (3, 'مخزون منخفض', 'دهان خارجي 18 لتر وماسورة PVC تحت حد إعادة الطلب.'),
      (1, 'فواتير بانتظار الاعتماد', 'يوجد 3 فواتير مقدّمة بانتظار اعتمادك.'),
    ];
    for (final (hoursAgo, title, body) in rows) {
      _notify(title, body, at: _now.subtract(Duration(hours: hoursAgo)));
    }
  }
}
