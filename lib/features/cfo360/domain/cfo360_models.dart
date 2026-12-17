/// CFO 360 — the finance-office add-on of Plans ERP.
///
/// Every model here mirrors a response captured from the website
/// (admin.plansksa.cloud, demo CFO account, 29 Oct 2026). Parsing is tolerant:
/// a missing field degrades to an empty/neutral value, never a crash, and
/// money arrives as Decimal strings ("5400.00") or numbers alike.
library;

import 'package:saudiaaaa/core/utils/json_parse.dart';

/// Picks the Arabic or English variant, falling back to the other one.
String bi(bool isArabic, String? en, String? ar) {
  final a = (ar ?? '').trim();
  final e = (en ?? '').trim();
  if (isArabic) return a.isNotEmpty ? a : e;
  return e.isNotEmpty ? e : a;
}

double? _money(Object? v) => v == null ? null : asDouble(v);
int? _intOrNull(Object? v) => v == null ? null : asInt(v);

List<String> _strings(Object? v) => v is List
    ? v.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList()
    : const [];

Map<String, int> _counts(Object? v) {
  final out = <String, int>{};
  asMap(v).forEach((k, value) => out[k] = asInt(value));
  return out;
}

// ---------------------------------------------------------------------------
// Executive overview — GET /cfo360/platform/overview
// ---------------------------------------------------------------------------

class CfoFigure {
  const CfoFigure({
    required this.key,
    required this.labelEn,
    required this.labelAr,
    required this.currency,
    this.value,
    this.reason,
    this.caveatsEn = const [],
    this.caveatsAr = const [],
    this.tied,
    this.residualDifference,
  });

  factory CfoFigure.fromJson(Map<String, dynamic> j) {
    final tie = asMap(j['tieOut']);
    return CfoFigure(
      key: asString(j['key']),
      labelEn: asString(j['labelEn']),
      labelAr: asString(j['labelAr']),
      currency: asString(j['currency'], fallback: 'SAR'),
      value: _money(j['value']),
      reason: asStringOrNull(j['reason']),
      caveatsEn: _strings(j['caveatsEn']),
      caveatsAr: _strings(j['caveatsAr']),
      tied: tie.isEmpty ? null : asBool(tie['tied']),
      residualDifference: _money(tie['residualDifference']),
    );
  }

  final String key;
  final String labelEn;
  final String labelAr;
  final String currency;

  /// Null when the figure can't be computed; [reason] then says why
  /// (e.g. `NO_BANK_ACCOUNTS`).
  final double? value;
  final String? reason;
  final List<String> caveatsEn;
  final List<String> caveatsAr;

  /// Whether the figure ties to its ledger control account (null = not
  /// checked).
  final bool? tied;
  final double? residualDifference;

  String label(bool isArabic) => bi(isArabic, labelEn, labelAr);
  List<String> caveats(bool isArabic) =>
      isArabic && caveatsAr.isNotEmpty ? caveatsAr : caveatsEn;
}

class CfoOverview {
  const CfoOverview({
    required this.companyName,
    required this.currency,
    required this.packageCode,
    required this.packageNameEn,
    required this.packageNameAr,
    required this.onboardingStatus,
    required this.completedSections,
    required this.totalSections,
    required this.servicesTotal,
    required this.servicesActive,
    required this.servicesPaused,
    required this.figures,
    required this.engagementsByStatus,
    required this.tasksByStatus,
    required this.deliverablesByStatus,
    this.asOf,
  });

  factory CfoOverview.fromJson(Map<String, dynamic> j) {
    final company = asMap(j['company']);
    final package = asMap(j['package']);
    final onboarding = asMap(j['onboarding']);
    final services = asMap(j['services']);
    final pending = asMap(j['pending']);
    Map<String, int> pend(String k) => _counts(asMap(pending[k])['value']);
    return CfoOverview(
      asOf: asDateOrNull(j['asOf']),
      companyName: bi(
        true,
        asStringOrNull(company['name']),
        asStringOrNull(company['nameAr']),
      ),
      currency: asString(company['currency'], fallback: 'SAR'),
      packageCode: asString(package['code']),
      packageNameEn: asString(package['nameEn']),
      packageNameAr: asString(package['nameAr']),
      onboardingStatus: asString(onboarding['status']),
      completedSections: asInt(onboarding['completedSections']),
      totalSections: asInt(onboarding['totalSections']),
      servicesTotal: asInt(services['total']),
      servicesActive: asInt(services['active']),
      servicesPaused: asInt(services['paused']),
      figures: asMapList(j['figures']).map(CfoFigure.fromJson).toList(),
      engagementsByStatus: pend('engagementsByStatus'),
      tasksByStatus: pend('tasksByStatus'),
      deliverablesByStatus: pend('deliverablesByStatus'),
    );
  }

  final DateTime? asOf;
  final String companyName;
  final String currency;
  final String packageCode;
  final String packageNameEn;
  final String packageNameAr;
  final String onboardingStatus;
  final int completedSections;
  final int totalSections;
  final int servicesTotal;
  final int servicesActive;
  final int servicesPaused;
  final List<CfoFigure> figures;
  final Map<String, int> engagementsByStatus;
  final Map<String, int> tasksByStatus;
  final Map<String, int> deliverablesByStatus;

  String packageName(bool isArabic) =>
      bi(isArabic, packageNameEn, packageNameAr);
}

// ---------------------------------------------------------------------------
// Critical control failures — GET /cfo360/controls/critical
// ---------------------------------------------------------------------------

class ControlCheck {
  const ControlCheck({
    required this.id,
    required this.areaEn,
    required this.areaAr,
    required this.titleEn,
    required this.titleAr,
    required this.severity,
    required this.verdict,
    this.reasonEn,
    this.reasonAr,
    this.exposure,
    this.count,
  });

  factory ControlCheck.fromJson(Map<String, dynamic> j) {
    final area = asMap(j['areaLabel']);
    final ev = asMap(j['evaluation']);
    return ControlCheck(
      id: asString(j['id']),
      areaEn: asString(area['en'], fallback: asString(j['area'])),
      areaAr: asString(area['ar']),
      titleEn: asString(j['title']),
      titleAr: asString(j['titleAr']),
      severity: asString(j['severity']).toUpperCase(),
      verdict: asString(ev['verdict']).toUpperCase(),
      reasonEn: asStringOrNull(ev['reason']),
      reasonAr: asStringOrNull(ev['reasonAr']),
      exposure: _money(ev['exposure']),
      count: _intOrNull(ev['count']),
    );
  }

  final String id;
  final String areaEn;
  final String areaAr;
  final String titleEn;
  final String titleAr;

  /// `CRITICAL`, `HIGH`, …
  final String severity;

  /// `FAIL`, `PASS`, `UNKNOWN`, …
  final String verdict;
  final String? reasonEn;
  final String? reasonAr;
  final double? exposure;
  final int? count;

  bool get failed => verdict == 'FAIL';
  String area(bool isArabic) => bi(isArabic, areaEn, areaAr);
  String title(bool isArabic) => bi(isArabic, titleEn, titleAr);
  String reason(bool isArabic) => bi(isArabic, reasonEn, reasonAr);
}

class CriticalControls {
  const CriticalControls({
    required this.currency,
    required this.items,
    this.evaluatedAt,
  });

  factory CriticalControls.fromJson(Map<String, dynamic> j) => CriticalControls(
        evaluatedAt: asDateOrNull(j['evaluatedAt']),
        currency: asString(j['currency'], fallback: 'SAR'),
        items: asMapList(j['items']).map(ControlCheck.fromJson).toList(),
      );

  final DateTime? evaluatedAt;
  final String currency;
  final List<ControlCheck> items;
}

// ---------------------------------------------------------------------------
// My finance office — GET /cfo360/platform/services
// ---------------------------------------------------------------------------

class FinanceService {
  const FinanceService({
    required this.key,
    required this.nameEn,
    required this.nameAr,
    required this.purposeEn,
    required this.purposeAr,
    required this.status,
    required this.allowedByPackage,
    this.minimumPackage,
    this.slaHours,
  });

  factory FinanceService.fromJson(Map<String, dynamic> j) => FinanceService(
        key: asString(j['key']),
        nameEn: asString(j['nameEn']),
        nameAr: asString(j['nameAr']),
        purposeEn: asString(j['purposeEn']),
        purposeAr: asString(j['purposeAr']),
        status: asString(j['status'], fallback: 'INACTIVE').toUpperCase(),
        allowedByPackage: asBool(j['allowedByPackage'], fallback: true),
        minimumPackage: asStringOrNull(j['minimumPackage']),
        slaHours: _intOrNull(j['effectiveSlaHours'] ?? j['defaultSlaHours']),
      );

  final String key;
  final String nameEn;
  final String nameAr;
  final String purposeEn;
  final String purposeAr;

  /// `ACTIVE`, `PAUSED`, `INACTIVE`, …
  final String status;
  final bool allowedByPackage;
  final String? minimumPackage;
  final int? slaHours;

  bool get isActive => status == 'ACTIVE';
  String name(bool isArabic) => bi(isArabic, nameEn, nameAr);
  String purpose(bool isArabic) => bi(isArabic, purposeEn, purposeAr);
}

class ServiceDepartment {
  const ServiceDepartment({
    required this.key,
    required this.nameEn,
    required this.nameAr,
    required this.missionEn,
    required this.missionAr,
    required this.activeCount,
    required this.services,
  });

  factory ServiceDepartment.fromJson(Map<String, dynamic> j) {
    final services = asMapList(j['services']).map(FinanceService.fromJson);
    return ServiceDepartment(
      key: asString(j['key']),
      nameEn: asString(j['nameEn']),
      nameAr: asString(j['nameAr']),
      missionEn: asString(j['missionEn']),
      missionAr: asString(j['missionAr']),
      activeCount: j['activeCount'] == null
          ? services.where((s) => s.isActive).length
          : asInt(j['activeCount']),
      services: services.toList(),
    );
  }

  final String key;
  final String nameEn;
  final String nameAr;
  final String missionEn;
  final String missionAr;
  final int activeCount;
  final List<FinanceService> services;

  String name(bool isArabic) => bi(isArabic, nameEn, nameAr);
  String mission(bool isArabic) => bi(isArabic, missionEn, missionAr);
}

class FinanceOffice {
  const FinanceOffice({
    required this.packageCode,
    required this.total,
    required this.active,
    required this.paused,
    required this.departments,
  });

  factory FinanceOffice.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['summary']);
    return FinanceOffice(
      packageCode: asString(j['package']),
      total: asInt(s['total']),
      active: asInt(s['active']),
      paused: asInt(s['paused']),
      departments:
          asMapList(j['departments']).map(ServiceDepartment.fromJson).toList(),
    );
  }

  final String packageCode;
  final int total;
  final int active;
  final int paused;
  final List<ServiceDepartment> departments;
}

// ---------------------------------------------------------------------------
// My finance team — GET /cfo360/team and /cfo360/team/workload
// ---------------------------------------------------------------------------

class TaskQueue {
  const TaskQueue({
    this.open = 0,
    this.inProgress = 0,
    this.blocked = 0,
    this.overdue = 0,
    this.dueSoon = 0,
    this.critical = 0,
  });

  factory TaskQueue.fromJson(Map<String, dynamic> j) => TaskQueue(
        open: asInt(j['open']),
        inProgress: asInt(j['inProgress']),
        blocked: asInt(j['blocked']),
        overdue: asInt(j['overdue']),
        dueSoon: asInt(j['dueSoon']),
        critical: asInt(j['critical']),
      );

  final int open;
  final int inProgress;
  final int blocked;
  final int overdue;
  final int dueSoon;
  final int critical;
}

class TeamRole {
  const TeamRole({
    required this.roleKey,
    required this.nameEn,
    required this.nameAr,
    required this.departmentNameEn,
    required this.departmentNameAr,
    required this.responsibilitiesEn,
    required this.responsibilitiesAr,
    required this.isSoftwareRole,
    required this.queue,
    required this.ownedEngagements,
    this.automationCeiling,
    this.assignedUserName,
  });

  factory TeamRole.fromJson(Map<String, dynamic> j) {
    final user = asMap(j['assignedUser']);
    return TeamRole(
      roleKey: asString(j['roleKey']),
      nameEn: asString(j['nameEn']),
      nameAr: asString(j['nameAr']),
      departmentNameEn: asString(j['departmentNameEn']),
      departmentNameAr: asString(j['departmentNameAr']),
      responsibilitiesEn: _strings(j['responsibilitiesEn']),
      responsibilitiesAr: _strings(j['responsibilitiesAr']),
      isSoftwareRole: asBool(j['isSoftwareRole'], fallback: true),
      automationCeiling: asStringOrNull(j['automationCeiling']),
      assignedUserName: user.isEmpty
          ? null
          : (asStringOrNull(user['name']) ?? asStringOrNull(user['email'])),
      queue: TaskQueue.fromJson(asMap(j['queue'])),
      ownedEngagements: asInt(j['ownedEngagements']),
    );
  }

  final String roleKey;
  final String nameEn;
  final String nameAr;
  final String departmentNameEn;
  final String departmentNameAr;
  final List<String> responsibilitiesEn;
  final List<String> responsibilitiesAr;

  /// A software role covered by no person yet.
  final bool isSoftwareRole;
  final String? automationCeiling;
  final String? assignedUserName;
  final TaskQueue queue;
  final int ownedEngagements;

  String name(bool isArabic) => bi(isArabic, nameEn, nameAr);
  String department(bool isArabic) =>
      bi(isArabic, departmentNameEn, departmentNameAr);
  List<String> responsibilities(bool isArabic) =>
      isArabic && responsibilitiesAr.isNotEmpty
          ? responsibilitiesAr
          : responsibilitiesEn;
}

class FinanceTeam {
  const FinanceTeam({
    required this.disclosureEn,
    required this.disclosureAr,
    required this.roles,
    required this.coveredByPeople,
    required this.softwareOnly,
  });

  factory FinanceTeam.fromJson(Map<String, dynamic> j) => FinanceTeam(
        disclosureEn: asString(j['disclosureEn']),
        disclosureAr: asString(j['disclosureAr']),
        roles: asMapList(j['roles']).map(TeamRole.fromJson).toList(),
        coveredByPeople: asInt(j['coveredByPeople']),
        softwareOnly: asInt(j['softwareOnly']),
      );

  final String disclosureEn;
  final String disclosureAr;
  final List<TeamRole> roles;
  final int coveredByPeople;
  final int softwareOnly;

  String disclosure(bool isArabic) => bi(isArabic, disclosureEn, disclosureAr);
}

class WorkloadDepartment {
  const WorkloadDepartment({
    required this.key,
    required this.nameEn,
    required this.nameAr,
    required this.queue,
  });

  factory WorkloadDepartment.fromJson(Map<String, dynamic> j) =>
      WorkloadDepartment(
        key: asString(j['departmentKey']),
        nameEn: asString(j['nameEn']),
        nameAr: asString(j['nameAr']),
        queue: TaskQueue.fromJson(j),
      );

  final String key;
  final String nameEn;
  final String nameAr;
  final TaskQueue queue;

  String name(bool isArabic) => bi(isArabic, nameEn, nameAr);
}

class TeamWorkload {
  const TeamWorkload({required this.totalOpenTasks, required this.departments});

  factory TeamWorkload.fromJson(Map<String, dynamic> j) => TeamWorkload(
        totalOpenTasks: asInt(j['totalOpenTasks']),
        departments: asMapList(j['departments'])
            .map(WorkloadDepartment.fromJson)
            .toList(),
      );

  final int totalOpenTasks;
  final List<WorkloadDepartment> departments;
}

// ---------------------------------------------------------------------------
// Engagements — GET /cfo360/engagements, /sla/watch, /composer
// ---------------------------------------------------------------------------

/// Engagement statuses and their labels, as the website shows them.
const Map<String, (String, String)> engagementStatusLabels = {
  'DISCOVERY': ('Discovery', 'الاستكشاف'),
  'PROPOSAL': ('Proposal', 'العرض'),
  'CONTRACTED': ('Contracted', 'متعاقد عليه'),
  'ONBOARDING': ('Onboarding', 'التهيئة'),
  'ACTIVE': ('Active', 'نشط'),
  'IN_PROGRESS': ('In progress', 'قيد التنفيذ'),
  'QUALITY_REVIEW': ('Quality review', 'مراجعة الجودة'),
  'CLIENT_REVIEW': ('Client review', 'مراجعة العميل'),
  'DELIVERED': ('Delivered', 'تم التسليم'),
  'ACCEPTED': ('Accepted', 'مقبول'),
  'CLOSED': ('Closed', 'مغلق'),
  'ON_HOLD': ('On hold', 'معلّق'),
  'CANCELLED': ('Cancelled', 'ملغى'),
  'CHANGE_REQUESTED': ('Change requested', 'طلب تغيير'),
};

String engagementStatusLabel(String status, bool isArabic) {
  final l = engagementStatusLabels[status.toUpperCase()];
  if (l == null) return status;
  return isArabic ? l.$2 : l.$1;
}

class Engagement {
  const Engagement({
    required this.id,
    required this.number,
    required this.title,
    required this.status,
    required this.tasksTotal,
    required this.tasksDone,
    required this.tasksBlocked,
    this.titleAr,
    this.typeNameEn,
    this.typeNameAr,
    this.serviceNameEn,
    this.serviceNameAr,
    this.departmentNameEn,
    this.departmentNameAr,
    this.ownerRoleNameEn,
    this.ownerRoleNameAr,
    this.targetEndDate,
  });

  factory Engagement.fromJson(Map<String, dynamic> j) {
    final tasks = asMap(j['tasks']);
    return Engagement(
      id: asInt(j['id']),
      number: asString(j['engagementNumber']),
      title: asString(j['title']),
      titleAr: asStringOrNull(j['titleAr']),
      status: asString(j['status'], fallback: 'DISCOVERY').toUpperCase(),
      typeNameEn: asStringOrNull(j['engagementTypeNameEn']),
      typeNameAr: asStringOrNull(j['engagementTypeNameAr']),
      serviceNameEn: asStringOrNull(j['serviceNameEn']),
      serviceNameAr: asStringOrNull(j['serviceNameAr']),
      departmentNameEn: asStringOrNull(j['departmentNameEn']),
      departmentNameAr: asStringOrNull(j['departmentNameAr']),
      ownerRoleNameEn: asStringOrNull(j['ownerRoleNameEn']),
      ownerRoleNameAr: asStringOrNull(j['ownerRoleNameAr']),
      targetEndDate: asDateOrNull(j['targetEndDate']),
      tasksTotal: asInt(tasks['total']),
      tasksDone: asInt(tasks['done']),
      tasksBlocked: asInt(tasks['blocked']),
    );
  }

  final int id;
  final String number;
  final String title;
  final String? titleAr;
  final String status;
  final String? typeNameEn;
  final String? typeNameAr;
  final String? serviceNameEn;
  final String? serviceNameAr;
  final String? departmentNameEn;
  final String? departmentNameAr;
  final String? ownerRoleNameEn;
  final String? ownerRoleNameAr;
  final DateTime? targetEndDate;
  final int tasksTotal;
  final int tasksDone;
  final int tasksBlocked;

  String displayTitle(bool isArabic) => bi(isArabic, title, titleAr);
  String service(bool isArabic) => bi(isArabic, serviceNameEn, serviceNameAr);
  String type(bool isArabic) => bi(isArabic, typeNameEn, typeNameAr);
  String owner(bool isArabic) => bi(isArabic, ownerRoleNameEn, ownerRoleNameAr);
}

class SlaWatch {
  const SlaWatch({
    this.engagementsBreached = 0,
    this.engagementsDueSoon = 0,
    this.tasksBreached = 0,
    this.tasksDueSoon = 0,
  });

  factory SlaWatch.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['totals']);
    return SlaWatch(
      engagementsBreached: asInt(t['engagementsBreached']),
      engagementsDueSoon: asInt(t['engagementsDueSoon']),
      tasksBreached: asInt(t['tasksBreached']),
      tasksDueSoon: asInt(t['tasksDueSoon']),
    );
  }

  final int engagementsBreached;
  final int engagementsDueSoon;
  final int tasksBreached;
  final int tasksDueSoon;
}

/// One engagement type a service can be ordered as.
class ComposerType {
  const ComposerType({required this.key, required this.packageSufficient});

  final String key;
  final bool packageSufficient;
}

class ComposerService {
  const ComposerService({
    required this.key,
    required this.nameEn,
    required this.nameAr,
    required this.activation,
    required this.packageSufficient,
    required this.types,
    this.minPackage,
    this.slaHours,
  });

  factory ComposerService.fromJson(Map<String, dynamic> j) => ComposerService(
        key: asString(j['key']),
        nameEn: asString(j['nameEn']),
        nameAr: asString(j['nameAr']),
        activation: asString(j['activation']).toUpperCase(),
        packageSufficient: asBool(j['packageSufficient']),
        minPackage: asStringOrNull(j['minPackage']),
        slaHours: _intOrNull(j['slaHours']),
        types: asMapList(j['engagementTypes'])
            .map(
              (t) => ComposerType(
                key: asString(t['key']),
                packageSufficient: asBool(t['packageSufficient']),
              ),
            )
            .where((t) => t.key.isNotEmpty)
            .toList(),
      );

  final String key;
  final String nameEn;
  final String nameAr;

  /// `ACTIVE` when the service is switched on for the company.
  final String activation;
  final bool packageSufficient;
  final String? minPackage;
  final int? slaHours;
  final List<ComposerType> types;

  /// The website enables a service only when it is active and in package.
  bool get canOrder => activation == 'ACTIVE' && packageSufficient;
  String name(bool isArabic) => bi(isArabic, nameEn, nameAr);
}

class ComposerDepartment {
  const ComposerDepartment({
    required this.key,
    required this.nameEn,
    required this.nameAr,
    required this.services,
  });

  factory ComposerDepartment.fromJson(Map<String, dynamic> j) =>
      ComposerDepartment(
        key: asString(j['key']),
        nameEn: asString(j['nameEn']),
        nameAr: asString(j['nameAr']),
        services:
            asMapList(j['services']).map(ComposerService.fromJson).toList(),
      );

  final String key;
  final String nameEn;
  final String nameAr;
  final List<ComposerService> services;

  String name(bool isArabic) => bi(isArabic, nameEn, nameAr);
}

/// GET /cfo360/engagements/composer — what may be ordered right now.
class EngagementComposerData {
  const EngagementComposerData({
    required this.departments,
    required this.openEngagements,
    this.package,
    this.concurrencyLimit,
  });

  factory EngagementComposerData.fromJson(Map<String, dynamic> j) =>
      EngagementComposerData(
        package: asStringOrNull(j['package']),
        concurrencyLimit: _intOrNull(j['concurrencyLimit']),
        openEngagements: asInt(j['openEngagements']),
        departments: asMapList(j['departments'])
            .map(ComposerDepartment.fromJson)
            .toList(),
      );

  final String? package;
  final int? concurrencyLimit;
  final int openEngagements;
  final List<ComposerDepartment> departments;

  /// The package's limit of open engagements is reached.
  bool get atLimit {
    final limit = concurrencyLimit;
    return limit != null && openEngagements >= limit;
  }
}

/// Engagement-type names, from the catalogue (`engagementTypes[]`).
typedef EngagementTypeNames = Map<String, (String en, String ar)>;

EngagementTypeNames engagementTypeNamesFromCatalogue(Map<String, dynamic> j) => {
      for (final t in asMapList(j['engagementTypes']))
        asString(t['key']): (asString(t['nameEn']), asString(t['nameAr'])),
    };

/// What the Engagement Composer submits — exactly the website's payload:
/// `POST /cfo360/engagements {engagementType, serviceKey, departmentKey,
/// title, scope?, exclusions?, objectives[], acceptanceCriteria[],
/// idempotencyKey}`.
class NewEngagement {
  const NewEngagement({
    required this.engagementType,
    required this.serviceKey,
    required this.departmentKey,
    required this.title,
    required this.idempotencyKey,
    this.scope = '',
    this.exclusions = '',
    this.objectives = '',
    this.acceptanceCriteria = '',
  });

  static const int minTitleLength = 3;

  final String engagementType;
  final String serviceKey;
  final String departmentKey;
  final String title;
  final String scope;
  final String exclusions;

  /// One per line, as typed.
  final String objectives;
  final String acceptanceCriteria;
  final String idempotencyKey;

  static List<String> _lines(String v) => v
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  Map<String, dynamic> toJson() => {
        'engagementType': engagementType,
        'serviceKey': serviceKey,
        'departmentKey': departmentKey,
        'title': title.trim(),
        if (scope.trim().isNotEmpty) 'scope': scope.trim(),
        if (exclusions.trim().isNotEmpty) 'exclusions': exclusions.trim(),
        'objectives': _lines(objectives),
        'acceptanceCriteria': _lines(acceptanceCriteria),
        'idempotencyKey': idempotencyKey,
      };
}

/// The create reply: `{outcome, engagement}`. The website treats `BLOCKED`
/// and `REJECTED` as refusals.
class EngagementCreateResult {
  const EngagementCreateResult({required this.outcome, this.engagement});

  factory EngagementCreateResult.fromJson(Map<String, dynamic> j) {
    final e = asMap(j['engagement']);
    return EngagementCreateResult(
      outcome: asString(j['outcome']).toUpperCase(),
      engagement: e.isEmpty ? null : Engagement.fromJson(e),
    );
  }

  final String outcome;
  final Engagement? engagement;

  bool get refused => outcome == 'BLOCKED' || outcome == 'REJECTED';
}

// ---------------------------------------------------------------------------
// Financial operations — GET /cfo360/operations/recipes and /runs
// ---------------------------------------------------------------------------

class OperationRecipe {
  const OperationRecipe({
    required this.key,
    required this.letter,
    required this.titleEn,
    required this.titleAr,
    required this.objectiveEn,
    required this.objectiveAr,
    required this.stepCount,
    required this.highRisk,
    required this.adminOnly,
    required this.allowedByPackage,
    this.automationLevel,
  });

  factory OperationRecipe.fromJson(Map<String, dynamic> j) => OperationRecipe(
        key: asString(j['key']),
        letter: asString(j['letter']),
        titleEn: asString(j['titleEn']),
        titleAr: asString(j['titleAr']),
        objectiveEn: asString(j['objectiveEn']),
        objectiveAr: asString(j['objectiveAr']),
        stepCount: asMapList(j['steps']).length,
        highRisk: asBool(j['highRisk']),
        adminOnly: asBool(j['adminOnly']),
        allowedByPackage: asBool(j['allowedByPackage'], fallback: true),
        automationLevel: asStringOrNull(j['automationLevel']),
      );

  final String key;
  final String letter;
  final String titleEn;
  final String titleAr;
  final String objectiveEn;
  final String objectiveAr;
  final int stepCount;
  final bool highRisk;
  final bool adminOnly;
  final bool allowedByPackage;
  final String? automationLevel;

  String title(bool isArabic) => bi(isArabic, titleEn, titleAr);
  String objective(bool isArabic) => bi(isArabic, objectiveEn, objectiveAr);
}

class OperationsSummary {
  const OperationsSummary({
    required this.recipes,
    required this.totalRuns,
    required this.runsByStatus,
  });

  final List<OperationRecipe> recipes;
  final int totalRuns;
  final Map<String, int> runsByStatus;

  static List<OperationRecipe> recipesFromJson(Map<String, dynamic> j) =>
      asMapList(j['recipes']).map(OperationRecipe.fromJson).toList();

  static (int, Map<String, int>) runsFromJson(Map<String, dynamic> j) =>
      (asInt(j['total']), _counts(j['byStatus']));
}

/// GET /system-builder/my-modules → the enabled module slugs.
Set<String> enabledModulesFromJson(Map<String, dynamic> j) =>
    _strings(j['slugs']).map((s) => s.toLowerCase()).toSet();
