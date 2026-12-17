import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/section_header.dart';
import 'package:saudiaaaa/core/widgets/status_badge.dart';
import 'package:saudiaaaa/features/cfo360/domain/cfo360_models.dart';
import 'package:saudiaaaa/features/cfo360/presentation/cfo360_providers.dart';
import 'package:saudiaaaa/features/cfo360/presentation/screens/engagement_composer_screen.dart';

/// CFO 360 — the finance office, with the website's tabs:
/// executive overview · my finance office · my finance team · engagements ·
/// financial operations.
class Cfo360Screen extends ConsumerWidget {
  const Cfo360Screen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;

    final tabs = [
      (isArabic ? 'النظرة التنفيذية' : 'Executive overview', Icons.dashboard_outlined),
      (isArabic ? 'مكتبي المالي' : 'My finance office', Icons.apartment_outlined),
      (isArabic ? 'فريقي المالي' : 'My finance team', Icons.groups_outlined),
      (isArabic ? 'الارتباطات النشطة' : 'Engagements', Icons.work_outline_rounded),
      (isArabic ? 'العمليات المالية' : 'Financial operations', Icons.account_tree_outlined),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isArabic ? 'CFO 360 — المكتب المالي' : 'CFO 360 — Finance office'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final (label, icon) in tabs)
                Tab(text: label, icon: Icon(icon, size: 18)),
            ],
          ),
        ),
        body: PremiumBackground(
          child: TabBarView(
            children: [
              _OverviewTab(isArabic: isArabic),
              _OfficeTab(isArabic: isArabic),
              _TeamTab(isArabic: isArabic),
              _EngagementsTab(isArabic: isArabic),
              _OperationsTab(isArabic: isArabic),
            ],
          ),
        ),
      ),
    );
  }
}

// --- shared --------------------------------------------------------------------

/// A pull-to-refresh list that shows the server's own error (403 included).
class _TabList extends StatelessWidget {
  const _TabList({required this.onRefresh, required this.children});

  final Future<void> Function() onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppSpacing.screenPadding,
          children: children,
        ),
      );
}

Widget _error(Object error, bool isArabic, VoidCallback onRetry) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: ErrorState(
        message: describeError(error, isArabic),
        retryLabel: AppStrings.retry(isArabic),
        onRetry: onRetry,
      ),
    );

const Widget _loading = Padding(
  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
  child: Center(child: CircularProgressIndicator()),
);

String _money(double v, bool isArabic) =>
    Formatters.currency(v, locale: isArabic ? 'ar' : 'en');

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: colors.textSecondary, fontSize: 12),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color ?? colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _statGrid(List<Widget> stats) => LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth > 560 ? 4 : 2;
        final w = (c.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [for (final s in stats) SizedBox(width: w, child: s)],
        );
      },
    );

// --- 1. Executive overview -------------------------------------------------------

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(cfoOverviewProvider);
    final controls = ref.watch(cfoCriticalControlsProvider);
    final colors = context.appColors;

    Future<void> refresh() async {
      ref
        ..invalidate(cfoOverviewProvider)
        ..invalidate(cfoCriticalControlsProvider);
      await ref.read(cfoOverviewProvider.future);
    }

    return _TabList(
      onRefresh: refresh,
      children: [
        Text(
          isArabic
              ? 'مكتبك المالي في لمحة. كل رقم يُقرأ مباشرة من النظام ويُظهر مصدره.'
              : 'Your finance office at a glance. Every number is read live from '
                  'the system and shows its source.',
          style: TextStyle(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        ...overview.when(
          loading: () => const [_loading],
          error: (e, _) =>
              [_error(e, isArabic, () => ref.invalidate(cfoOverviewProvider))],
          data: (o) => [
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                StatusBadge(
                  label: o.packageName(isArabic),
                  color: colors.success,
                ),
                if (o.companyName.isNotEmpty)
                  StatusBadge(
                    label: o.companyName,
                    color: AppColors.brandPrimary,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _statGrid([
              _Stat(
                label: isArabic ? 'الخدمات المفعّلة' : 'Active services',
                value: '${o.servicesActive} / ${o.servicesTotal}',
              ),
              _Stat(
                label: isArabic ? 'خدمات موقوفة' : 'Paused services',
                value: '${o.servicesPaused}',
              ),
              _Stat(
                label: isArabic ? 'اكتمال التهيئة' : 'Onboarding',
                value: '${o.completedSections} / ${o.totalSections}',
              ),
              _Stat(
                label: isArabic ? 'ارتباطات مفتوحة' : 'Open engagements',
                value:
                    '${o.engagementsByStatus.values.fold<int>(0, (a, b) => a + b)}',
              ),
            ]),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: isArabic ? 'إخفاقات الضوابط الحرجة' : 'Critical control failures',
          subtitle: isArabic
              ? 'ضوابط المخطط ذات الخطورة الحرجة التي أخفقت في فحص مباشر على دفاترك.'
              : 'Critical-severity controls that failed a live check on your books.',
        ),
        ...controls.when(
          loading: () => const [_loading],
          error: (e, _) => [
            _error(e, isArabic, () => ref.invalidate(cfoCriticalControlsProvider)),
          ],
          data: (c) => c.items.isEmpty
              ? [
                  EmptyState(
                    title: isArabic ? 'لا إخفاقات حرجة' : 'No critical failures',
                    subtitle: isArabic
                        ? 'كل الضوابط الحرجة اجتازت الفحص الأخير.'
                        : 'Every critical control passed its last check.',
                    icon: Icons.verified_outlined,
                  ),
                ]
              : [
                  for (final item in c.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _ControlCard(item: item, isArabic: isArabic),
                    ),
                ],
        ),
        const SizedBox(height: AppSpacing.md),
        SectionHeader(
          title: isArabic ? 'المؤشرات المالية الرئيسية' : 'Key financial figures',
          subtitle: isArabic
              ? 'تُقرأ من الأستاذ العام والدفاتر المساعدة عبر خدماتها المالكة.'
              : 'Read from the general ledger and subledgers through their owning '
                  'services.',
        ),
        ...overview.when(
          loading: () => const <Widget>[],
          error: (_, _) => const <Widget>[],
          data: (o) => [
            for (final f in o.figures)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _FigureCard(figure: f, isArabic: isArabic),
              ),
          ],
        ),
      ],
    );
  }
}

class _ControlCard extends StatelessWidget {
  const _ControlCard({required this.item, required this.isArabic});
  final ControlCheck item;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final exposure = item.exposure;
    return AppCard(
      borderColor: item.failed ? colors.error.withValues(alpha: 0.4) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.gpp_maybe_outlined, color: colors.error, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  item.title(isArabic),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            item.reason(isArabic),
            style: TextStyle(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusBadge(
                label: item.failed
                    ? (isArabic ? 'مخفق' : 'Failed')
                    : item.verdict,
                color: item.failed ? colors.error : colors.success,
                compact: true,
              ),
              StatusBadge(
                label: item.area(isArabic),
                color: AppColors.brandPrimary,
                compact: true,
              ),
              if (exposure != null)
                Text(
                  _money(exposure, isArabic),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: colors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FigureCard extends StatelessWidget {
  const _FigureCard({required this.figure, required this.isArabic});
  final CfoFigure figure;
  final bool isArabic;

  static String _reason(String? code, bool isArabic) => switch (code) {
        'NO_BANK_ACCOUNTS' =>
          isArabic ? 'لا توجد حسابات بنكية بعد.' : 'No bank accounts yet.',
        final String other => other,
        null => '',
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final value = figure.value;
    final caveats = figure.caveats(isArabic);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            figure.label(isArabic),
            style: TextStyle(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value == null ? '—' : _money(value, isArabic),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.start,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          if (value == null && figure.reason != null)
            Text(
              _reason(figure.reason, isArabic),
              style: TextStyle(color: colors.warning, fontSize: 12),
            ),
          if (figure.tied == false) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              isArabic
                  ? 'لا يطابق الحساب الرقابي — الفرق '
                      '${_money(figure.residualDifference ?? 0, isArabic)}'
                  : 'Does not tie to the control account — difference '
                      '${_money(figure.residualDifference ?? 0, isArabic)}',
              style: TextStyle(color: colors.warning, fontSize: 12),
            ),
          ],
          for (final c in caveats)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(
                '• $c',
                style: TextStyle(color: colors.textTertiary, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

// --- 2. My finance office --------------------------------------------------------

class _OfficeTab extends ConsumerWidget {
  const _OfficeTab({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final office = ref.watch(cfoFinanceOfficeProvider);
    final colors = context.appColors;

    return _TabList(
      onRefresh: () async {
        ref.invalidate(cfoFinanceOfficeProvider);
        await ref.read(cfoFinanceOfficeProvider.future);
      },
      children: office.when(
        loading: () => const [_loading],
        error: (e, _) => [
          _error(e, isArabic, () => ref.invalidate(cfoFinanceOfficeProvider)),
        ],
        data: (o) => [
          _statGrid([
            _Stat(
              label: isArabic ? 'الخدمات المفعّلة' : 'Active',
              value: '${o.active}',
              color: colors.success,
            ),
            _Stat(
              label: isArabic ? 'إجمالي الخدمات' : 'Total services',
              value: '${o.total}',
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          for (final d in o.departments)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(
                    d.name(isArabic),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    isArabic
                        ? '${d.activeCount} من ${d.services.length} مفعّلة'
                        : '${d.activeCount} of ${d.services.length} active',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  children: [
                    if (d.mission(isArabic).isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          d.mission(isArabic),
                          style: TextStyle(color: colors.textSecondary),
                        ),
                      ),
                    for (final s in d.services)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.name(isArabic)),
                        subtitle: Text(
                          s.purpose(isArabic),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: StatusBadge(
                          label: s.isActive
                              ? (isArabic ? 'مفعّلة' : 'Active')
                              : (!s.allowedByPackage
                                  ? (isArabic ? 'خارج الباقة' : 'Not in package')
                                  : (isArabic ? 'غير مفعّلة' : 'Inactive')),
                          color: s.isActive
                              ? colors.success
                              : colors.textTertiary,
                          compact: true,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// --- 3. My finance team ----------------------------------------------------------

class _TeamTab extends ConsumerWidget {
  const _TeamTab({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(cfoTeamProvider);
    final workload = ref.watch(cfoWorkloadProvider);
    final colors = context.appColors;

    return _TabList(
      onRefresh: () async {
        ref
          ..invalidate(cfoTeamProvider)
          ..invalidate(cfoWorkloadProvider);
        await ref.read(cfoTeamProvider.future);
      },
      children: [
        ...workload.when(
          loading: () => const <Widget>[],
          error: (_, _) => const <Widget>[],
          data: (w) => [
            _statGrid([
              _Stat(
                label: isArabic ? 'مهام مفتوحة' : 'Open tasks',
                value: '${w.totalOpenTasks}',
              ),
              _Stat(
                label: isArabic ? 'متأخرة' : 'Overdue',
                value:
                    '${w.departments.fold<int>(0, (a, d) => a + d.queue.overdue)}',
                color: colors.error,
              ),
            ]),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
        ...team.when(
          loading: () => const [_loading],
          error: (e, _) =>
              [_error(e, isArabic, () => ref.invalidate(cfoTeamProvider))],
          data: (t) => [
            Text(
              t.disclosure(isArabic),
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'يغطيها أشخاص: ${t.coveredByPeople} · أدوار برمجية فقط: ${t.softwareOnly}'
                  : 'Covered by people: ${t.coveredByPeople} · software only: '
                      '${t.softwareOnly}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final r in t.roles)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.name(isArabic),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge(
                            label: r.assignedUserName ??
                                (isArabic ? 'دور برمجي' : 'Software role'),
                            color: r.assignedUserName == null
                                ? colors.textTertiary
                                : colors.success,
                            compact: true,
                          ),
                        ],
                      ),
                      Text(
                        r.department(isArabic),
                        style: TextStyle(color: colors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final resp in r.responsibilities(isArabic).take(4))
                        Text(
                          '• $resp',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        isArabic
                            ? 'مفتوحة ${r.queue.open} · قيد التنفيذ ${r.queue.inProgress} · '
                                'متعثرة ${r.queue.blocked} · متأخرة ${r.queue.overdue}'
                            : 'Open ${r.queue.open} · in progress '
                                '${r.queue.inProgress} · blocked ${r.queue.blocked} '
                                '· overdue ${r.queue.overdue}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// --- 4. Engagements --------------------------------------------------------------

class _EngagementsTab extends ConsumerWidget {
  const _EngagementsTab({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(cfoEngagementsProvider);
    final sla = ref.watch(cfoSlaWatchProvider);
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'cfo360-new-engagement',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const EngagementComposerScreen(),
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: Text(isArabic ? 'ارتباط جديد' : 'New engagement'),
      ),
      body: _TabList(
        onRefresh: () async {
          ref
            ..invalidate(cfoEngagementsProvider)
            ..invalidate(cfoSlaWatchProvider);
          await ref.read(cfoEngagementsProvider.future);
        },
        children: [
          ...sla.when(
            loading: () => const <Widget>[],
            error: (_, _) => const <Widget>[],
            data: (s) => [
              _statGrid([
                _Stat(
                  label: isArabic ? 'ارتباطات تجاوزت المهلة' : 'Engagements breached',
                  value: '${s.engagementsBreached}',
                  color: s.engagementsBreached > 0 ? colors.error : null,
                ),
                _Stat(
                  label: isArabic ? 'تستحق قريبًا' : 'Due soon',
                  value: '${s.engagementsDueSoon}',
                  color: s.engagementsDueSoon > 0 ? colors.warning : null,
                ),
                _Stat(
                  label: isArabic ? 'مهام تجاوزت المهلة' : 'Tasks breached',
                  value: '${s.tasksBreached}',
                  color: s.tasksBreached > 0 ? colors.error : null,
                ),
                _Stat(
                  label: isArabic ? 'مهام تستحق قريبًا' : 'Tasks due soon',
                  value: '${s.tasksDueSoon}',
                ),
              ]),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
          ...list.when(
            loading: () => const [_loading],
            error: (e, _) => [
              _error(e, isArabic, () => ref.invalidate(cfoEngagementsProvider)),
            ],
            data: (items) => items.isEmpty
                ? [
                    EmptyState(
                      title: isArabic ? 'لا توجد ارتباطات' : 'No engagements yet',
                      subtitle: isArabic
                          ? 'اطلب خدمة من مكتبك المالي بزر «ارتباط جديد».'
                          : 'Order a service from your finance office with '
                              '"New engagement".',
                      icon: Icons.work_outline_rounded,
                    ),
                  ]
                : [
                    for (final e in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      e.displayTitle(isArabic),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  StatusBadge(
                                    label: engagementStatusLabel(e.status, isArabic),
                                    color: AppColors.brandPrimary,
                                    compact: true,
                                  ),
                                ],
                              ),
                              Text(
                                [
                                  e.number,
                                  e.service(isArabic),
                                  e.owner(isArabic),
                                ].where((s) => s.isNotEmpty).join(' · '),
                                style: TextStyle(color: colors.textSecondary),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              LinearProgressIndicator(
                                value: e.tasksTotal == 0
                                    ? 0
                                    : e.tasksDone / e.tasksTotal,
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                isArabic
                                    ? 'المهام ${e.tasksDone} / ${e.tasksTotal}'
                                        '${e.tasksBlocked > 0 ? ' · متعثرة ${e.tasksBlocked}' : ''}'
                                    : 'Tasks ${e.tasksDone} / ${e.tasksTotal}'
                                        '${e.tasksBlocked > 0 ? ' · blocked ${e.tasksBlocked}' : ''}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
          ),
          const SizedBox(height: 72), // room for the button
        ],
      ),
    );
  }
}

// --- 5. Financial operations -----------------------------------------------------

class _OperationsTab extends ConsumerWidget {
  const _OperationsTab({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ops = ref.watch(cfoOperationsProvider);
    final colors = context.appColors;

    return _TabList(
      onRefresh: () async {
        ref.invalidate(cfoOperationsProvider);
        await ref.read(cfoOperationsProvider.future);
      },
      children: ops.when(
        loading: () => const [_loading],
        error: (e, _) =>
            [_error(e, isArabic, () => ref.invalidate(cfoOperationsProvider))],
        data: (o) => [
          _statGrid([
            _Stat(
              label: isArabic ? 'العمليات المتاحة' : 'Operations available',
              value: '${o.recipes.length}',
            ),
            _Stat(
              label: isArabic ? 'مرات التشغيل' : 'Runs',
              value: '${o.totalRuns}',
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          for (final r in o.recipes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.brandPrimary,
                      child: Text(
                        r.letter,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title(isArabic),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            r.objective(isArabic),
                            style: TextStyle(color: colors.textSecondary),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              StatusBadge(
                                label: isArabic
                                    ? '${r.stepCount} خطوات'
                                    : '${r.stepCount} steps',
                                color: AppColors.brandPrimary,
                                compact: true,
                              ),
                              if (r.highRisk)
                                StatusBadge(
                                  label: isArabic ? 'عالية الخطورة' : 'High risk',
                                  color: colors.error,
                                  compact: true,
                                ),
                              if (r.adminOnly)
                                StatusBadge(
                                  label: isArabic ? 'للمسؤول فقط' : 'Admin only',
                                  color: colors.warning,
                                  compact: true,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Text(
            isArabic
                ? 'تشغيل العمليات يتم من لوحة الويب؛ التطبيق يعرضها ويعرض نتائجها.'
                : 'Operations are run from the web console; the app shows them '
                    'and their results.',
            style: TextStyle(color: colors.textTertiary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
