import 'package:saudiaaaa/core/access/permission_key.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/domain/entities/auth_user.dart';

/// Maps the backend user payload onto [AuthUser].
///
/// Shape (verified against POST /auth/login and GET /auth/me):
/// ```
/// {id:int, name:String, email:String, role:String,
///  twoFactorEnabled?:bool, company:{id:int, name:String, currency:String}}
/// ```
class AuthUserModel {
  const AuthUserModel._();

  static AuthUser fromJson(Map<String, dynamic> json) {
    final name = asString(json['name'], fallback: asString(json['email']));
    final company = asMap(json['company']);

    return AuthUser(
      // The API uses an int id; the domain models it as an opaque String.
      id: asString(json['id']),
      email: asString(json['email']),
      fullName: name,
      // No Arabic name exists server-side; reuse rather than invent one.
      fullNameAr: name,
      role: asString(json['role']),
      access: AuthAccessModel.fromJson(json),
      company: company.isEmpty
          ? null
          : AuthCompany(
              id: asInt(company['id']),
              name: asString(company['name']),
              currency: asString(company['currency'], fallback: 'SAR'),
            ),
    );
  }

  /// Round-trips the user through secure storage so a restarted app can show
  /// the account before /auth/me returns.
  static Map<String, dynamic> toJson(AuthUser user) => {
        'id': user.id,
        'name': user.fullName,
        'email': user.email,
        'role': user.role,
        ...AuthAccessModel.toJson(user.access),
        if (user.company != null)
          'company': {
            'id': user.company!.id,
            'name': user.company!.name,
            'currency': user.company!.currency,
          },
      };
}

/// The full login/register response: tokens plus the authenticated user.
class AuthSessionModel {
  const AuthSessionModel({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  final String accessToken;
  final String? refreshToken;
  final AuthUser user;

  /// Shape: `{token, accessToken, refreshToken, user:{...}}`, optionally
  /// wrapped as `{data: {...}}`. `token` and `accessToken` are duplicates
  /// today; prefer `accessToken` and fall back so either alone is enough.
  static AuthSessionModel fromJson(Map<String, dynamic> json) {
    final payload = asMap(json['data']).isNotEmpty ? asMap(json['data']) : json;
    final token = asStringOrNull(payload['accessToken']) ??
        asStringOrNull(payload['token']) ??
        '';

    return AuthSessionModel(
      accessToken: token,
      refreshToken: asStringOrNull(payload['refreshToken']),
      user: AuthUserModel.fromJson(asMap(payload['user'])),
    );
  }
}

/// Reads the optional detailed-access fields off the user payload.
///
/// The exact field names are not in the published contract yet, so this
/// accepts the shapes a NestJS/Prisma backend commonly sends and ignores
/// anything else. Absent fields keep [AuthAccess]'s safe defaults.
///
/// Accepted:
/// ```
/// isOwner | isTenantOwner : bool
/// tenantRole | userType   : "TENANT_OWNER" | "TENANT_ADMIN" | ...
/// permissions             : ["sales-invoices:create", ...]
///                         | [{resource:"sales-invoices", action:"create"}]
///                         | [{key:"sales-invoices.create"}]
///                         | {"sales-invoices": ["create","approve"]}
/// branchIds | branches    : [1,2] | [{id:1}, ...]
/// branchId                : int
/// approvalLimit           : number | "10000.00"
/// employeeId | employee   : int | {id:int}
/// allowSelfApproval       : bool
/// ```
class AuthAccessModel {
  const AuthAccessModel._();

  static const _ownerTenantRoles = {'TENANT_OWNER', 'OWNER', 'COMPANY_OWNER'};

  static AuthAccess fromJson(Map<String, dynamic> json) {
    final tenantRole = asStringOrNull(json['tenantRole']) ??
        asStringOrNull(json['userType']);
    final normalizedTenantRole = tenantRole?.trim().toUpperCase();
    final role = asString(json['role']).trim().toUpperCase();

    final employee = asMap(json['employee']);
    final employeeId = json['employeeId'] != null
        ? asInt(json['employeeId'])
        : (employee.isNotEmpty ? asInt(employee['id']) : null);

    final limitRaw = json['approvalLimit'];

    return AuthAccess(
      isOwner: asBool(json['isOwner']) ||
          asBool(json['isTenantOwner']) ||
          _ownerTenantRoles.contains(normalizedTenantRole) ||
          _ownerTenantRoles.contains(role),
      tenantRole: normalizedTenantRole,
      permissions: _permissions(json['permissions']),
      branchIds: _branchIds(json['branchIds'] ?? json['branches']),
      defaultBranchId:
          json['branchId'] == null ? null : asInt(json['branchId']),
      approvalLimit: limitRaw == null ? null : asDouble(limitRaw),
      employeeId: (employeeId == null || employeeId <= 0) ? null : employeeId,
      allowSelfApproval: asBool(json['allowSelfApproval']),
    );
  }

  static Map<String, dynamic> toJson(AuthAccess access) => {
        if (access.isOwner) 'isOwner': true,
        'tenantRole': ?access.tenantRole,
        if (access.permissions.isNotEmpty) 'permissions': access.permissions,
        if (access.branchIds.isNotEmpty) 'branchIds': access.branchIds,
        'branchId': ?access.defaultBranchId,
        'approvalLimit': ?access.approvalLimit,
        'employeeId': ?access.employeeId,
        if (access.allowSelfApproval) 'allowSelfApproval': true,
      };

  /// Normalises every accepted permission shape to `resource:action`,
  /// lower-case, so `AccessPolicy` compares one format.
  static List<String> _permissions(Object? raw) {
    final out = <String>{};

    void addKey(String? key) {
      if (key == null) return;
      final normalized = normalizePermissionKey(key);
      if (normalized.isNotEmpty) out.add(normalized);
    }

    if (raw is List) {
      for (final item in raw) {
        if (item is String) {
          addKey(item);
        } else if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          final resource = asStringOrNull(map['resource']) ??
              asStringOrNull(map['entity']) ??
              asStringOrNull(map['subject']);
          final action = asStringOrNull(map['action']);
          if (resource != null && action != null) {
            addKey('$resource:$action');
          } else {
            addKey(asStringOrNull(map['key']) ?? asStringOrNull(map['code']));
          }
        }
      }
    } else if (raw is Map) {
      raw.forEach((resource, actions) {
        if (actions is List) {
          for (final action in actions) {
            addKey('$resource:$action');
          }
        } else if (actions == true) {
          addKey('$resource:*');
        }
      });
    }

    return out.toList(growable: false)..sort();
  }

  static List<int> _branchIds(Object? raw) {
    if (raw is! List) return const [];
    final ids = <int>{};
    for (final item in raw) {
      final id = item is Map ? asInt(item['id']) : asInt(item);
      if (id > 0) ids.add(id);
    }
    return ids.toList(growable: false)..sort();
  }
}
