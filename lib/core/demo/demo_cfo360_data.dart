/// CFO 360 payloads for the demo company, in the shapes the website's
/// `/cfo360/*` endpoints return (see `cfo360_models.dart`).
library;

import 'package:saudiaaaa/core/utils/json_parse.dart';

const List<Map<String, dynamic>> _departments = [
  {
    'key': 'office',
    'nameEn': 'Office of the CFO',
    'nameAr': 'مكتب المدير المالي',
    'missionEn': 'Direction, performance and decisions at executive level.',
    'missionAr': 'التوجيه وقياس الأداء ودعم القرار على المستوى التنفيذي.',
    'services': [
      {
        'key': 'office.executiveBrief',
        'nameEn': 'Executive financial brief',
        'nameAr': 'الملخص المالي التنفيذي',
        'purposeEn': 'A monthly one-page view of performance, cash and risks.',
        'purposeAr': 'عرض شهري في صفحة واحدة للأداء والنقد والمخاطر.',
        'minimumPackage': 'DIGITAL',
        'effectiveSlaHours': 72,
        'status': 'ACTIVE',
        'allowedByPackage': true,
      },
      {
        'key': 'office.boardPack',
        'nameEn': 'Board pack',
        'nameAr': 'حزمة مجلس الإدارة',
        'purposeEn': 'Quarterly board reporting with commentary.',
        'purposeAr': 'تقارير ربع سنوية لمجلس الإدارة مع التعليق.',
        'minimumPackage': 'ENTERPRISE',
        'effectiveSlaHours': 120,
        'status': 'ACTIVE',
        'allowedByPackage': true,
      },
      {
        'key': 'office.financialStrategy',
        'nameEn': 'Financial strategy',
        'nameAr': 'الاستراتيجية المالية',
        'purposeEn': 'Targets, scenarios and capital allocation.',
        'purposeAr': 'المستهدفات والسيناريوهات وتوزيع رأس المال.',
        'minimumPackage': 'ENTERPRISE',
        'effectiveSlaHours': 240,
        'status': 'INACTIVE',
        'allowedByPackage': true,
      },
    ],
  },
  {
    'key': 'accounting',
    'nameEn': 'Accounting & Controllership',
    'nameAr': 'المحاسبة والرقابة المالية',
    'missionEn': 'A clean ledger, closed on time and reconciled.',
    'missionAr': 'دفاتر سليمة تُقفل في موعدها ومطابقة.',
    'services': [
      {
        'key': 'accounting.monthEndClose',
        'nameEn': 'Month-end close',
        'nameAr': 'الإقفال الشهري',
        'purposeEn': 'Close the books within five working days.',
        'purposeAr': 'إقفال الدفاتر خلال خمسة أيام عمل.',
        'minimumPackage': 'DIGITAL',
        'effectiveSlaHours': 120,
        'status': 'ACTIVE',
        'allowedByPackage': true,
      },
      {
        'key': 'accounting.reconciliations',
        'nameEn': 'Balance-sheet reconciliations',
        'nameAr': 'مطابقات الميزانية',
        'purposeEn': 'Bank, AR and AP tied to their control accounts.',
        'purposeAr': 'مطابقة البنوك والذمم المدينة والدائنة مع حساباتها الرقابية.',
        'minimumPackage': 'DIGITAL',
        'effectiveSlaHours': 48,
        'status': 'ACTIVE',
        'allowedByPackage': true,
      },
    ],
  },
  {
    'key': 'treasury',
    'nameEn': 'Treasury & Cash',
    'nameAr': 'الخزينة والنقد',
    'missionEn': 'Enough cash, in the right place, at the right time.',
    'missionAr': 'نقد كافٍ في المكان الصحيح وفي الوقت الصحيح.',
    'services': [
      {
        'key': 'treasury.cashForecast',
        'nameEn': '13-week cash forecast',
        'nameAr': 'توقعات النقد لـ 13 أسبوعًا',
        'purposeEn': 'Rolling weekly forecast of receipts and payments.',
        'purposeAr': 'توقعات أسبوعية متجددة للمقبوضات والمدفوعات.',
        'minimumPackage': 'MANAGED',
        'effectiveSlaHours': 72,
        'status': 'ACTIVE',
        'allowedByPackage': true,
      },
      {
        'key': 'treasury.paymentRuns',
        'nameEn': 'Supplier payment runs',
        'nameAr': 'دفعات الموردين',
        'purposeEn': 'Weekly payment proposals within approval limits.',
        'purposeAr': 'مقترحات دفع أسبوعية ضمن حدود الاعتماد.',
        'minimumPackage': 'MANAGED',
        'effectiveSlaHours': 24,
        'status': 'PAUSED',
        'allowedByPackage': true,
      },
    ],
  },
];

Map<String, dynamic> demoCfoOverview(String asOf) => {
      'asOf': asOf,
      'company': {
        'name': 'Al-Riyada Contracting (demo)',
        'nameAr': 'شركة الريادة للمقاولات (تجريبي)',
        'currency': 'SAR',
      },
      'package': {
        'code': 'ENTERPRISE',
        'nameEn': 'Enterprise Finance Office',
        'nameAr': 'المكتب المالي المؤسسي',
      },
      'onboarding': {
        'status': 'SUBMITTED',
        'completedSections': 6,
        'totalSections': 6,
      },
      'services': {'total': 7, 'active': 5, 'paused': 1},
      'pending': {
        'engagementsByStatus': {
          'value': {'DISCOVERY': 1, 'IN_PROGRESS': 2},
        },
        'tasksByStatus': {
          'value': {'OPEN': 6, 'IN_PROGRESS': 3, 'BLOCKED': 1},
        },
        'deliverablesByStatus': {
          'value': {'DRAFT': 2, 'IN_REVIEW': 1},
        },
      },
      'figures': [
        {
          'key': 'cashPosition',
          'labelEn': 'Cash at bank (book)',
          'labelAr': 'النقد في البنوك (دفتري)',
          'currency': 'SAR',
          'value': '1284500.00',
          'caveatsEn': <String>[],
          'caveatsAr': <String>[],
        },
        {
          'key': 'arOutstanding',
          'labelEn': 'Receivables outstanding',
          'labelAr': 'الذمم المدينة القائمة',
          'currency': 'SAR',
          'value': '736420.00',
          'caveatsEn': ['Open documents at their current status.'],
          'caveatsAr': ['المستندات المفتوحة بحالتها الحالية.'],
          'tieOut': {'tied': false, 'residualDifference': '5400.00'},
        },
        {
          'key': 'apOutstanding',
          'labelEn': 'Payables outstanding',
          'labelAr': 'الذمم الدائنة القائمة',
          'currency': 'SAR',
          'value': '412980.50',
          'caveatsEn': <String>[],
          'caveatsAr': <String>[],
          'tieOut': {'tied': true, 'residualDifference': '0.00'},
        },
        {
          'key': 'revenueYtd',
          'labelEn': 'Revenue year to date',
          'labelAr': 'الإيرادات منذ بداية السنة',
          'currency': 'SAR',
          'value': null,
          'reason': 'PERIOD_NOT_CLOSED',
          'caveatsEn': <String>[],
          'caveatsAr': <String>[],
        },
      ],
    };

Map<String, dynamic> demoCfoControls(String asOf) => {
      'evaluatedAt': asOf,
      'currency': 'SAR',
      'items': [
        {
          'id': 'CFO-AP-02',
          'area': 'accounts_payable',
          'areaLabel': {'en': 'Accounts payable', 'ar': 'الذمم الدائنة'},
          'title': 'AP control account equals supplier subledger.',
          'titleAr': 'حساب الذمم الدائنة الرقابي يساوي الأستاذ المساعد للموردين.',
          'severity': 'CRITICAL',
          'evaluation': {
            'verdict': 'FAIL',
            'reason': 'Out of balance with control account 2110 by -5400.00.',
            'reasonAr': 'لا يطابق الحساب الرقابي 2110 بفرق -5400.00.',
            'exposure': '5400.00',
          },
        },
        {
          'id': 'CFO-BANK-01',
          'area': 'treasury',
          'areaLabel': {'en': 'Treasury', 'ar': 'الخزينة'},
          'title': 'Every bank account is reconciled within 30 days.',
          'titleAr': 'كل حساب بنكي مطابق خلال 30 يومًا.',
          'severity': 'CRITICAL',
          'evaluation': {
            'verdict': 'FAIL',
            'reason': '3 bank lines older than 30 days are unreconciled.',
            'reasonAr': '3 حركات بنكية أقدم من 30 يومًا غير مطابقة.',
            'count': 3,
          },
        },
        {
          'id': 'CFO-GL-01',
          'area': 'general_ledger',
          'areaLabel': {'en': 'General ledger', 'ar': 'الأستاذ العام'},
          'title': 'No journal is posted by the person who created it.',
          'titleAr': 'لا يرحّل القيد نفس الشخص الذي أنشأه.',
          'severity': 'CRITICAL',
          'evaluation': {'verdict': 'PASS'},
        },
      ],
    };

Map<String, dynamic> demoCfoServices() => {
      'package': 'ENTERPRISE',
      'summary': {'total': 7, 'active': 5, 'paused': 1},
      'departments': _departments,
    };

Map<String, dynamic> demoCfoCatalogue() => {
      'engagementTypes': [
        {'key': 'ADVISORY', 'nameEn': 'Advisory', 'nameAr': 'استشارة'},
        {'key': 'PROJECT', 'nameEn': 'Project', 'nameAr': 'مشروع'},
        {'key': 'REVIEW', 'nameEn': 'Review', 'nameAr': 'مراجعة'},
      ],
    };

Map<String, dynamic> demoCfoComposer(int openEngagements) => {
      'package': 'ENTERPRISE',
      'concurrencyLimit': 6,
      'openEngagements': openEngagements,
      'departments': [
        for (final d in _departments)
          {
            'key': d['key'],
            'nameEn': d['nameEn'],
            'nameAr': d['nameAr'],
            'services': [
              for (final s in asMapList(d['services']))
                {
                  'key': s['key'],
                  'nameEn': s['nameEn'],
                  'nameAr': s['nameAr'],
                  'activation': s['status'],
                  'packageSufficient': true,
                  'minPackage': s['minimumPackage'],
                  'slaHours': s['effectiveSlaHours'],
                  'engagementTypes': const [
                    {'key': 'ADVISORY', 'packageSufficient': true},
                    {'key': 'PROJECT', 'packageSufficient': true},
                    {'key': 'REVIEW', 'packageSufficient': true},
                  ],
                },
            ],
          },
      ],
    };

Map<String, dynamic> _queue(int open, int inProgress, int blocked) => {
      'open': open,
      'inProgress': inProgress,
      'blocked': blocked,
      'overdue': blocked,
      'dueSoon': inProgress,
      'critical': blocked,
    };

Map<String, dynamic> demoCfoTeam() => {
      'disclosureEn': 'These are software roles, not people, unless one of '
          'your users is assigned to them.',
      'disclosureAr': 'هذه أدوار برمجية وليست أشخاصًا، إلا إذا عُيّن لها أحد '
          'مستخدمي شركتك.',
      'coveredByPeople': 1,
      'softwareOnly': 3,
      'roles': [
        {
          'roleKey': 'VIRTUAL_CFO',
          'nameEn': 'Virtual CFO',
          'nameAr': 'المدير المالي الافتراضي',
          'departmentNameEn': 'Office of the CFO',
          'departmentNameAr': 'مكتب المدير المالي',
          'responsibilitiesEn': ['Executive briefs', 'Board reporting'],
          'responsibilitiesAr': ['الملخصات التنفيذية', 'تقارير مجلس الإدارة'],
          'isSoftwareRole': false,
          'automationCeiling': 'RECOMMEND',
          'assignedUser': {'name': 'فيصل القحطاني'},
          'queue': _queue(2, 1, 0),
          'ownedEngagements': 2,
        },
        {
          'roleKey': 'FINANCIAL_CONTROLLER',
          'nameEn': 'Financial controller',
          'nameAr': 'المراقب المالي',
          'departmentNameEn': 'Accounting & Controllership',
          'departmentNameAr': 'المحاسبة والرقابة المالية',
          'responsibilitiesEn': ['Month-end close', 'Reconciliations'],
          'responsibilitiesAr': ['الإقفال الشهري', 'المطابقات'],
          'isSoftwareRole': true,
          'automationCeiling': 'PREPARE',
          'queue': _queue(3, 1, 1),
          'ownedEngagements': 1,
        },
        {
          'roleKey': 'TREASURER',
          'nameEn': 'Treasurer',
          'nameAr': 'أمين الخزينة',
          'departmentNameEn': 'Treasury & Cash',
          'departmentNameAr': 'الخزينة والنقد',
          'responsibilitiesEn': ['Cash forecast', 'Payment runs'],
          'responsibilitiesAr': ['توقعات النقد', 'دفعات الموردين'],
          'isSoftwareRole': true,
          'automationCeiling': 'PREPARE',
          'queue': _queue(1, 1, 0),
          'ownedEngagements': 0,
        },
        {
          'roleKey': 'TAX_MANAGER',
          'nameEn': 'Tax & Zakat manager',
          'nameAr': 'مدير الضرائب والزكاة',
          'departmentNameEn': 'Accounting & Controllership',
          'departmentNameAr': 'المحاسبة والرقابة المالية',
          'responsibilitiesEn': ['VAT returns', 'Zakat filing'],
          'responsibilitiesAr': ['إقرارات ضريبة القيمة المضافة', 'إقرار الزكاة'],
          'isSoftwareRole': true,
          'automationCeiling': 'PREPARE',
          'queue': _queue(0, 0, 0),
          'ownedEngagements': 0,
        },
      ],
    };

Map<String, dynamic> demoCfoWorkload() => {
      'totalOpenTasks': 6,
      'departments': [
        {
          'departmentKey': 'office',
          'nameEn': 'Office of the CFO',
          'nameAr': 'مكتب المدير المالي',
          ..._queue(2, 1, 0),
        },
        {
          'departmentKey': 'accounting',
          'nameEn': 'Accounting & Controllership',
          'nameAr': 'المحاسبة والرقابة المالية',
          ..._queue(3, 1, 1),
        },
        {
          'departmentKey': 'treasury',
          'nameEn': 'Treasury & Cash',
          'nameAr': 'الخزينة والنقد',
          ..._queue(1, 1, 0),
        },
      ],
    };

Map<String, dynamic> demoCfoSlaWatch() => {
      'engagements': <Map<String, dynamic>>[],
      'tasks': <Map<String, dynamic>>[],
      'totals': {
        'engagementsBreached': 0,
        'engagementsDueSoon': 1,
        'tasksBreached': 1,
        'tasksDueSoon': 2,
      },
    };

Map<String, dynamic> _step(String key, String en, String ar) =>
    {'key': key, 'titleEn': en, 'titleAr': ar};

Map<String, dynamic> demoCfoRecipes() => {
      'recipes': [
        {
          'key': 'month-end-close',
          'letter': 'A',
          'titleEn': 'Close the month',
          'titleAr': 'إقفال الشهر',
          'objectiveEn': 'Run the close checklist and lock the period.',
          'objectiveAr': 'تنفيذ قائمة الإقفال وقفل الفترة.',
          'highRisk': false,
          'adminOnly': false,
          'allowedByPackage': true,
          'automationLevel': 'PREPARE',
          'steps': [
            _step('accruals', 'Post accruals', 'ترحيل المستحقات'),
            _step('recon', 'Reconcile banks', 'مطابقة البنوك'),
            _step('lock', 'Lock the period', 'قفل الفترة'),
          ],
        },
        {
          'key': 'payment-run',
          'letter': 'B',
          'titleEn': 'Weekly supplier payment run',
          'titleAr': 'دفعة الموردين الأسبوعية',
          'objectiveEn': 'Propose payments due this week within limits.',
          'objectiveAr': 'اقتراح المدفوعات المستحقة هذا الأسبوع ضمن الحدود.',
          'highRisk': true,
          'adminOnly': false,
          'allowedByPackage': true,
          'automationLevel': 'RECOMMEND',
          'steps': [
            _step('due', 'List due bills', 'حصر الفواتير المستحقة'),
            _step('approve', 'Route for approval', 'إرسال للاعتماد'),
          ],
        },
        {
          'key': 'vat-return',
          'letter': 'C',
          'titleEn': 'Prepare the VAT return',
          'titleAr': 'إعداد إقرار ضريبة القيمة المضافة',
          'objectiveEn': 'Tie output and input VAT to the ledger.',
          'objectiveAr': 'مطابقة ضريبة المخرجات والمدخلات مع الدفاتر.',
          'highRisk': false,
          'adminOnly': true,
          'allowedByPackage': true,
          'automationLevel': 'PREPARE',
          'steps': [
            _step('collect', 'Collect VAT lines', 'تجميع بنود الضريبة'),
            _step('review', 'Review exceptions', 'مراجعة الاستثناءات'),
          ],
        },
      ],
    };

Map<String, dynamic> demoCfoRuns() => {
      'items': <Map<String, dynamic>>[],
      'byStatus': {'COMPLETED': 4, 'RUNNING': 1},
      'total': 5,
    };
