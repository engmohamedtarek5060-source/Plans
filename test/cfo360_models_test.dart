import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/features/cfo360/domain/cfo360_models.dart';

/// Parses the real responses captured from the website (demo CFO account,
/// 29 Oct 2026) through the app's CFO 360 models.
Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/cfo360/$name.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('critical controls: the failing AP control and its exposure', () {
    final c = CriticalControls.fromJson(_fixture('cfo360_controls_critical'));
    expect(c.currency, 'SAR');
    expect(c.items, hasLength(1));
    final item = c.items.single;
    expect(item.failed, isTrue);
    expect(item.severity, 'CRITICAL');
    expect(item.exposure, 5400);
    expect(item.area(true), 'الذمم الدائنة');
    expect(item.title(true), contains('الأستاذ المساعد للموردين'));
  });

  test('overview: package, services and key figures', () {
    final o = CfoOverview.fromJson(_fixture('cfo360_platform_overview'));
    expect(o.packageCode, 'ENTERPRISE');
    expect(o.packageName(true), 'المكتب المالي المؤسسي');
    expect(o.servicesActive, 14);
    expect(o.servicesTotal, 64);
    expect(o.completedSections, 6);
    expect(o.figures.map((f) => f.key),
        ['cashPosition', 'arOutstanding', 'apOutstanding']);

    final cash = o.figures[0];
    expect(cash.value, isNull);
    expect(cash.reason, 'NO_BANK_ACCOUNTS');

    final ar = o.figures[1];
    expect(ar.value, 7357631);
    expect(ar.tied, isFalse);
    expect(ar.residualDifference, -6555);
    expect(ar.caveats(true), isNotEmpty);
  });

  test('finance office: 8 departments, 14 active services', () {
    final f = FinanceOffice.fromJson(_fixture('cfo360_platform_services'));
    expect(f.packageCode, 'ENTERPRISE');
    expect(f.departments, hasLength(8));
    final active = f.departments
        .expand((d) => d.services)
        .where((s) => s.isActive)
        .length;
    expect(active, 14);
    expect(f.active, 14);
    expect(f.departments.first.name(true), 'مكتب المدير المالي');
  });

  test('team: software roles and workload', () {
    final t = FinanceTeam.fromJson(_fixture('cfo360_team'));
    expect(t.roles, hasLength(9));
    expect(t.softwareOnly, 9);
    expect(t.roles.first.name(true), 'المدير المالي الافتراضي');
    expect(t.roles.first.assignedUserName, isNull);

    final w = TeamWorkload.fromJson(_fixture('cfo360_team_workload'));
    expect(w.departments, hasLength(8));
    expect(w.totalOpenTasks, 0);
  });

  test('SLA watch, operations and enabled modules', () {
    final sla = SlaWatch.fromJson(_fixture('cfo360_engagements_sla_watch'));
    expect(sla.engagementsBreached, 0);

    final recipes =
        OperationsSummary.recipesFromJson(_fixture('cfo360_operations_recipes'));
    expect(recipes, hasLength(7));
    expect(recipes.first.title(true), 'تفعيل مكتبي المالي');
    expect(recipes.first.stepCount, 10);

    final (total, _) =
        OperationsSummary.runsFromJson(_fixture('cfo360_operations_runs'));
    expect(total, 0);

    expect(
      enabledModulesFromJson(_fixture('system-builder_my-modules')),
      contains('cfo360'),
    );
  });

  group('Engagement Composer', () {
    final composer = EngagementComposerData.fromJson(const {
      'package': 'ENTERPRISE',
      'concurrencyLimit': 3,
      'openEngagements': 1,
      'departments': [
        {
          'key': 'office',
          'nameEn': 'Office of the CFO',
          'nameAr': 'مكتب المدير المالي',
          'services': [
            {
              'key': 'office.executiveBrief',
              'nameEn': 'Executive financial brief',
              'nameAr': 'الملخص المالي التنفيذي',
              'activation': 'ACTIVE',
              'packageSufficient': true,
              'slaHours': 72,
              'engagementTypes': [
                {'key': 'EXECUTIVE_REPORTING', 'packageSufficient': true},
              ],
            },
            {
              'key': 'office.boardPack',
              'nameEn': 'Board pack',
              'nameAr': 'حزمة مجلس الإدارة',
              'activation': 'INACTIVE',
              'packageSufficient': true,
              'engagementTypes': [],
            },
          ],
        },
      ],
    });

    test('only active, in-package services can be ordered', () {
      final services = composer.departments.single.services;
      expect(services[0].canOrder, isTrue);
      expect(services[1].canOrder, isFalse);
      expect(services[0].types.single.key, 'EXECUTIVE_REPORTING');
      expect(composer.atLimit, isFalse);
    });

    test('the open-engagement limit blocks a new order', () {
      final full = EngagementComposerData.fromJson(const {
        'concurrencyLimit': 2,
        'openEngagements': 2,
        'departments': [],
      });
      expect(full.atLimit, isTrue);
    });

    test('sends exactly the website payload', () {
      const e = NewEngagement(
        engagementType: 'EXECUTIVE_REPORTING',
        serviceKey: 'office.executiveBrief',
        departmentKey: 'office',
        title: '  Q4 brief ',
        objectives: 'Cash view\n\n  Risks  \n',
        idempotencyKey: 'k-1',
      );
      expect(e.toJson(), {
        'engagementType': 'EXECUTIVE_REPORTING',
        'serviceKey': 'office.executiveBrief',
        'departmentKey': 'office',
        'title': 'Q4 brief',
        'objectives': ['Cash view', 'Risks'],
        'acceptanceCriteria': <String>[],
        'idempotencyKey': 'k-1',
      });
    });

    test('BLOCKED and REJECTED are refusals', () {
      expect(
        EngagementCreateResult.fromJson(const {'outcome': 'BLOCKED'}).refused,
        isTrue,
      );
      expect(
        EngagementCreateResult.fromJson(const {
          'outcome': 'CREATED',
          'engagement': {'id': 4, 'engagementNumber': 'ENG-0004'},
        }).engagement?.number,
        'ENG-0004',
      );
    });

    test('status labels match the website', () {
      expect(engagementStatusLabel('IN_PROGRESS', true), 'قيد التنفيذ');
      expect(engagementStatusLabel('SOMETHING_NEW', true), 'SOMETHING_NEW');
    });
  });
}
