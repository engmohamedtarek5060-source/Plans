import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/access/erp_role.dart';
import 'package:saudiaaaa/core/access/permission_key.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';
import 'package:saudiaaaa/features/auth/domain/entities/account_role.dart';
import 'package:saudiaaaa/features/auth/domain/entities/auth_user.dart';

/// The acceptance list of the Plans ERP design (p.20) and the role rules of
/// pp.2–9, as executable checks against the client-side AccessPolicy.
AuthUser _user(
  String role, {
  String id = '1',
  AuthAccess access = AuthAccess.none,
}) =>
    AuthUser(
      id: id,
      email: '$role@test.local',
      fullName: role,
      fullNameAr: role,
      role: role,
      access: access,
    );

AccessPolicy _policy(
  String role, {
  String id = '1',
  AuthAccess access = AuthAccess.none,
}) =>
    AccessPolicy(_user(role, id: id, access: access));

const _owner = AuthAccess(isOwner: true);

void main() {
  group('role mapping', () {
    test('owner comes from the detailed flag, not from ADMIN alone', () {
      expect(ErpRole.forUser(_user('ADMIN')), ErpRole.admin);
      expect(ErpRole.forUser(_user('ADMIN', access: _owner)), ErpRole.owner);
      expect(
        ErpRole.forUser(
          _user('USER', access: const AuthAccess(tenantRole: 'VIEWER')),
        ),
        ErpRole.viewer,
      );
    });

    test('the web demo CFO and owner role names are understood', () {
      expect(AccountRole.fromApi('CFO'), AccountRole.financeManager);
      expect(AccountRole.fromApi('cfo'), AccountRole.financeManager);
      expect(AccountRole.fromApi('TENANT_OWNER'), AccountRole.admin);
      expect(ErpRole.forUser(_user('CFO')), ErpRole.accountant);
      // The owner flag is derived from the role when the payload is parsed.
      final owner = AuthUserModel.fromJson(const {
        'id': 1,
        'email': 'owner@test.local',
        'role': 'TENANT_OWNER',
      });
      expect(ErpRole.forUser(owner), ErpRole.owner);
    });

        test('an unknown role is denied everything', () {
      final policy = _policy('SOMETHING_NEW');
      expect(policy.role, isNull);
      expect(
        policy.allows(ErpEntity.salesInvoice, ErpAction.view),
        isFalse,
      );
    });

    test('signed out is denied everything', () {
      const policy = AccessPolicy(null);
      expect(
        policy.allows(ErpEntity.dashboard, ErpAction.view),
        isFalse,
      );
    });
  });

  group('p.20 acceptance list', () {
    test('Viewer cannot create, even though they can read', () {
      final viewer =
          _policy('USER', access: const AuthAccess(tenantRole: 'VIEWER'));
      expect(viewer.allows(ErpEntity.salesInvoice, ErpAction.list), isTrue);
      expect(viewer.allows(ErpEntity.salesInvoice, ErpAction.create), isFalse);
      expect(viewer.allows(ErpEntity.product, ErpAction.create), isFalse);
    });

    test("Viewer stays read-only even if the server grants a write", () {
      final viewer = _policy(
        'USER',
        access: const AuthAccess(
          tenantRole: 'VIEWER',
          permissions: ['sales-invoices:create'],
        ),
      );
      expect(viewer.allows(ErpEntity.salesInvoice, ErpAction.create), isFalse);
    });

    test("an employee cannot open another employee's payslip", () {
      final employee =
          _policy('USER', access: const AuthAccess(employeeId: 10));
      final own = employee.can(
        const AccessRequest(
          ErpEntity.payslip,
          ErpAction.view,
          ownerEmployeeId: 10,
        ),
      );
      final other = employee.can(
        const AccessRequest(
          ErpEntity.payslip,
          ErpAction.view,
          ownerEmployeeId: 11,
        ),
      );
      expect(own.grant, Grant.ownOnly);
      expect(other.isPermitted, isFalse);
    });

    test('a posted document cannot be deleted or edited — only reversed', () {
      final owner = _policy('ADMIN', access: _owner);
      for (final action in [ErpAction.delete, ErpAction.edit]) {
        final d = owner.can(
          AccessRequest(
            ErpEntity.salesInvoice,
            action,
            state: DocumentState.posted,
            createdByUserId: '99',
          ),
        );
        expect(d.isPermitted, isFalse, reason: '$action on posted');
      }
      expect(
        owner
            .can(
              const AccessRequest(
                ErpEntity.salesInvoice,
                ErpAction.reverse,
                state: DocumentState.posted,
                createdByUserId: '99',
              ),
            )
            .isPermitted,
        isTrue,
      );
    });

    test('a manager cannot approve their own transaction (SoD)', () {
      final manager = _policy('MANAGER', id: '5');
      final own = manager.can(
        const AccessRequest(
          ErpEntity.salesInvoice,
          ErpAction.approve,
          state: DocumentState.submitted,
          createdByUserId: '5',
        ),
      );
      final colleague = manager.can(
        const AccessRequest(
          ErpEntity.salesInvoice,
          ErpAction.approve,
          state: DocumentState.submitted,
          createdByUserId: '6',
        ),
      );
      expect(own.isPermitted, isFalse);
      expect(colleague.isPermitted, isTrue);
      expect(colleague.needsConfirmation, isTrue);
    });

    test('the owner is also bound by "no self-approval"', () {
      final owner = _policy('ADMIN', id: '1', access: _owner);
      expect(
        owner
            .can(
              const AccessRequest(
                ErpEntity.salesInvoice,
                ErpAction.post,
                state: DocumentState.approved,
                submittedByUserId: '1',
              ),
            )
            .isPermitted,
        isFalse,
      );
    });
  });

  group('role rules', () {
    test('Admin manages roles but cannot POST accounting (p.5)', () {
      final admin = _policy('ADMIN');
      expect(admin.allows(ErpEntity.role, ErpAction.create), isTrue);
      expect(
        admin.allows(
          ErpEntity.journalEntry,
          ErpAction.post,
          state: DocumentState.approved,
          createdByUserId: '2',
        ),
        isFalse,
      );
      expect(
        admin.allows(
          ErpEntity.salesInvoice,
          ErpAction.approve,
          state: DocumentState.submitted,
          createdByUserId: '2',
        ),
        isFalse,
      );
    });

    test('Manager in branch A cannot act on branch B (p.6)', () {
      final manager =
          _policy('MANAGER', access: const AuthAccess(branchIds: [1]));
      expect(
        manager
            .can(
              const AccessRequest(
                ErpEntity.stockTransfer,
                ErpAction.create,
                branchId: 2,
              ),
            )
            .isPermitted,
        isFalse,
      );
      expect(
        manager
            .can(
              const AccessRequest(
                ErpEntity.stockTransfer,
                ErpAction.create,
                branchId: 1,
              ),
            )
            .isPermitted,
        isTrue,
      );
    });

    test('approval limit hides approve above the limit', () {
      final manager =
          _policy('MANAGER', access: const AuthAccess(approvalLimit: 1000));
      AccessDecision approve(double amount) => manager.can(
            AccessRequest(
              ErpEntity.salesInvoice,
              ErpAction.approve,
              state: DocumentState.submitted,
              createdByUserId: '9',
              amount: amount,
            ),
          );
      expect(approve(999).isPermitted, isTrue);
      expect(approve(1001).isPermitted, isFalse);
    });

    test('Accountant creates invoices; posting is conditional (p.7)', () {
      final accountant = _policy('ACCOUNTANT');
      expect(
        accountant.allows(ErpEntity.salesInvoice, ErpAction.create),
        isTrue,
      );
      final post = accountant.can(
        const AccessRequest(
          ErpEntity.journalEntry,
          ErpAction.post,
          state: DocumentState.approved,
          createdByUserId: '2',
        ),
      );
      expect(post.grant, Grant.conditional);
    });

    test('HR prepares payroll but cannot approve or release it (p.8)', () {
      final hr = _policy('HR');
      expect(hr.allows(ErpEntity.payrollRun, ErpAction.create), isTrue);
      expect(
        hr.allows(
          ErpEntity.payrollRun,
          ErpAction.approve,
          state: DocumentState.submitted,
          createdByUserId: '2',
        ),
        isFalse,
      );
      expect(hr.allows(ErpEntity.payrollRun, ErpAction.release), isFalse);
    });

    test('sales staff create invoices but never approve them', () {
      final sales = _policy('SALES');
      expect(sales.allows(ErpEntity.salesInvoice, ErpAction.create), isTrue);
      expect(
        sales.allows(
          ErpEntity.salesInvoice,
          ErpAction.approve,
          state: DocumentState.submitted,
          createdByUserId: '2',
        ),
        isFalse,
      );
    });

    test('employees see only their own expense claims', () {
      final employee =
          _policy('USER', id: '3', access: const AuthAccess(employeeId: 30));
      expect(
        employee.can(
          const AccessRequest(ErpEntity.expenseClaim, ErpAction.create),
        ).grant,
        Grant.ownOnly,
      );
      expect(
        employee
            .can(
              const AccessRequest(
                ErpEntity.expenseClaim,
                ErpAction.view,
                ownerEmployeeId: 31,
              ),
            )
            .isPermitted,
        isFalse,
      );
      expect(employee.allows(ErpEntity.salesInvoice, ErpAction.list), isFalse);
    });
  });

  group('state machine (p.19)', () {
    test('draft → submitted → approved → posted → reversed', () {
      expect(
        DocumentState.draft.next(ErpAction.submit),
        DocumentState.submitted,
      );
      expect(
        DocumentState.submitted.next(ErpAction.approve),
        DocumentState.approved,
      );
      expect(
        DocumentState.submitted.next(ErpAction.reject),
        DocumentState.rejected,
      );
      expect(
        DocumentState.approved.next(ErpAction.post),
        DocumentState.posted,
      );
      expect(
        DocumentState.posted.next(ErpAction.reverse),
        DocumentState.reversed,
      );
    });

    test('creating never posts: a draft cannot jump to POST', () {
      expect(DocumentState.draft.next(ErpAction.post), isNull);
      expect(DocumentState.submitted.next(ErpAction.post), isNull);
    });

    test('an unknown status unlocks nothing', () {
      expect(DocumentState.fromApi('WHATEVER'), DocumentState.unknown);
      expect(DocumentState.unknown.allowedActions, isEmpty);
    });

    test('settlement statuses count as posted', () {
      expect(DocumentState.fromApi('PAID'), DocumentState.posted);
      expect(DocumentState.fromApi('draft'), DocumentState.draft);
    });
  });

  group('server permissions', () {
    test('replace the matrix but not the hard rules', () {
      final user = _policy(
        'USER',
        id: '4',
        access: const AuthAccess(
          permissions: ['sales-invoices:create', 'sales-invoices:approve'],
        ),
      );
      expect(user.allows(ErpEntity.salesInvoice, ErpAction.create), isTrue);
      expect(user.allows(ErpEntity.salesInvoice, ErpAction.delete), isFalse);
      // Granted approve, but still not on their own document.
      expect(
        user.allows(
          ErpEntity.salesInvoice,
          ErpAction.approve,
          state: DocumentState.submitted,
          createdByUserId: '4',
        ),
        isFalse,
      );
    });

    test('parse every accepted shape into one canonical key', () {
      expect(
        normalizePermissionKey('SALES_INVOICES.CREATE'),
        'sales-invoices:create',
      );
      expect(normalizePermissionKey('*'), '*:*');

      final access = AuthAccessModel.fromJson({
        'role': 'USER',
        'isOwner': false,
        'permissions': [
          'sales-invoices:create',
          {'resource': 'products', 'action': 'read'},
          {'key': 'customers.update'},
        ],
        'branches': [
          {'id': 2},
          {'id': 1},
        ],
        'approvalLimit': '5000.00',
        'employee': {'id': 12},
      });
      expect(access.permissions, [
        'customers:update',
        'products:read',
        'sales-invoices:create',
      ]);
      expect(access.branchIds, [1, 2]);
      expect(access.approvalLimit, 5000);
      expect(access.employeeId, 12);
    });

    test('access survives the secure-storage round trip', () {
      const access = AuthAccess(
        isOwner: true,
        permissions: ['sales-invoices:create'],
        branchIds: [3],
        approvalLimit: 250,
        employeeId: 8,
      );
      final restored = AuthUserModel.fromJson(
        AuthUserModel.toJson(_user('ADMIN', access: access)),
      );
      expect(restored.access, access);
    });
  });
}
