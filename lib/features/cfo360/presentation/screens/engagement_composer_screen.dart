import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/idempotency.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/features/cfo360/domain/cfo360_models.dart';
import 'package:saudiaaaa/features/cfo360/presentation/cfo360_providers.dart';

/// Engagement Composer — orders a service from the finance office, exactly as
/// the website does: department → service → engagement type → title, scope,
/// exclusions, objectives and acceptance criteria → `POST /cfo360/engagements`.
///
/// The same rules as the website decide whether it can be submitted: the
/// service must be active and in the package, the type must be in the
/// package, the title at least 3 characters, and the package's limit of open
/// engagements not reached. The server re-checks all of it.
class EngagementComposerScreen extends ConsumerStatefulWidget {
  const EngagementComposerScreen({super.key});

  @override
  ConsumerState<EngagementComposerScreen> createState() =>
      _EngagementComposerScreenState();
}

class _EngagementComposerScreenState
    extends ConsumerState<EngagementComposerScreen> {
  final _title = TextEditingController();
  final _scope = TextEditingController();
  final _exclusions = TextEditingController();
  final _objectives = TextEditingController();
  final _criteria = TextEditingController();

  /// One key per composer session: a re-sent submit creates one engagement.
  final String _idempotencyKey = newIdempotencyKey();

  String? _departmentKey;
  String? _serviceKey;
  String? _typeKey;
  bool _submitting = false;

  @override
  void dispose() {
    _title.dispose();
    _scope.dispose();
    _exclusions.dispose();
    _objectives.dispose();
    _criteria.dispose();
    super.dispose();
  }

  ComposerDepartment? _department(EngagementComposerData d) {
    for (final dep in d.departments) {
      if (dep.key == _departmentKey) return dep;
    }
    return null;
  }

  ComposerService? _service(ComposerDepartment? dep) {
    if (dep == null) return null;
    for (final s in dep.services) {
      if (s.key == _serviceKey) return s;
    }
    return null;
  }

  ComposerType? _type(ComposerService? s) {
    if (s == null) return null;
    for (final t in s.types) {
      if (t.key == _typeKey) return t;
    }
    return null;
  }

  Future<void> _submit(EngagementComposerData data, bool isArabic) async {
    final dep = _department(data);
    final service = _service(dep);
    final type = _type(service);
    if (_submitting || dep == null || service == null || type == null) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final colors = context.appColors;

    setState(() => _submitting = true);
    try {
      final result = await ref.read(cfo360RepositoryProvider).createEngagement(
            NewEngagement(
              engagementType: type.key,
              serviceKey: service.key,
              departmentKey: dep.key,
              title: _title.text,
              scope: _scope.text,
              exclusions: _exclusions.text,
              objectives: _objectives.text,
              acceptanceCriteria: _criteria.text,
              idempotencyKey: _idempotencyKey,
            ),
          );
      if (!mounted) return;

      if (result.refused) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'رفض النظام طلب الارتباط (${result.outcome}).'
                  : 'The engagement was not accepted (${result.outcome}).',
            ),
            backgroundColor: colors.error,
          ),
        );
        setState(() => _submitting = false);
        return;
      }

      ref
        ..invalidate(cfoEngagementsProvider)
        ..invalidate(cfoSlaWatchProvider)
        ..invalidate(cfoOverviewProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم إنشاء الارتباط ${result.engagement?.number ?? ''}'
                : 'Engagement created ${result.engagement?.number ?? ''}',
          ),
          backgroundColor: colors.success,
        ),
      );
      navigator.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.localizedMessage(isArabic)),
          backgroundColor: colors.error,
        ),
      );
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final composer = ref.watch(cfoComposerProvider);
    final typeNames =
        ref.watch(cfoEngagementTypeNamesProvider).valueOrNull ?? const {};

    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isArabic ? 'ارتباط جديد' : 'New engagement'),
        ),
        body: PremiumBackground(
          child: composer.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorState(
              message: describeError(e, isArabic),
              retryLabel: AppStrings.retry(isArabic),
              onRetry: () => ref.invalidate(cfoComposerProvider),
            ),
            data: (data) => _form(context, data, typeNames, isArabic),
          ),
        ),
      ),
    );
  }

  Widget _form(
    BuildContext context,
    EngagementComposerData data,
    EngagementTypeNames typeNames,
    bool isArabic,
  ) {
    final colors = context.appColors;
    final dep = _department(data);
    final service = _service(dep);
    final type = _type(service);

    String typeLabel(String key) {
      final n = typeNames[key];
      if (n == null) return key;
      return bi(isArabic, n.$1, n.$2);
    }

    final canSubmit = !data.atLimit &&
        service != null &&
        service.canOrder &&
        type != null &&
        type.packageSufficient &&
        _title.text.trim().length >= NewEngagement.minTitleLength &&
        !_submitting;

    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: GlassSurface(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data.atLimit) ...[
                  Text(
                    isArabic
                        ? 'وصلت إلى حد الارتباطات المفتوحة في باقتك '
                            '(${data.openEngagements} / ${data.concurrencyLimit}). '
                            'أغلق ارتباطًا قبل طلب جديد.'
                        : 'You have reached your package limit of open '
                            'engagements (${data.openEngagements} / '
                            '${data.concurrencyLimit}). Close one first.',
                    style: TextStyle(color: colors.warning),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _departmentKey,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: isArabic ? 'الإدارة' : 'Department',
                  ),
                  items: [
                    for (final d in data.departments)
                      DropdownMenuItem(
                        value: d.key,
                        child: Text(
                          d.name(isArabic),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() {
                            _departmentKey = v;
                            _serviceKey = null;
                            _typeKey = null;
                          }),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  // Rebuilt per department so the previous choice can't linger.
                  key: ValueKey('service-$_departmentKey'),
                  initialValue: _serviceKey,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: isArabic ? 'الخدمة' : 'Service',
                  ),
                  items: [
                    for (final s in dep?.services ?? const <ComposerService>[])
                      DropdownMenuItem(
                        value: s.key,
                        enabled: s.canOrder,
                        child: Text(
                          s.canOrder
                              ? s.name(isArabic)
                              : '${s.name(isArabic)} — '
                                  '${isArabic ? 'غير متاحة' : 'not available'}',
                          overflow: TextOverflow.ellipsis,
                          style: s.canOrder
                              ? null
                              : TextStyle(color: colors.textTertiary),
                        ),
                      ),
                  ],
                  onChanged: _submitting || dep == null
                      ? null
                      : (v) => setState(() {
                            _serviceKey = v;
                            _typeKey = null;
                          }),
                ),
                if (service != null && service.slaHours != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    isArabic
                        ? 'مدة التنفيذ المتوقعة: ${service.slaHours} ساعة'
                        : 'Service level: ${service.slaHours} hours',
                    style: TextStyle(color: colors.textSecondary, fontSize: 12),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  key: ValueKey('type-$_serviceKey'),
                  initialValue: _typeKey,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: isArabic ? 'نوع الارتباط' : 'Engagement type',
                  ),
                  items: [
                    for (final t in service?.types ?? const <ComposerType>[])
                      DropdownMenuItem(
                        value: t.key,
                        enabled: t.packageSufficient,
                        child: Text(
                          t.packageSufficient
                              ? typeLabel(t.key)
                              : '${typeLabel(t.key)} — '
                                  '${isArabic ? 'خارج الباقة' : 'not in package'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _submitting || service == null
                      ? null
                      : (v) => setState(() => _typeKey = v),
                ),
                const SizedBox(height: AppSpacing.md),
                CustomTextField(
                  controller: _title,
                  label: isArabic ? 'العنوان (3 أحرف على الأقل)' : 'Title (3+ characters)',
                  prefixIcon: Icons.title_rounded,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppSpacing.md),
                CustomTextField(
                  controller: _scope,
                  label: isArabic ? 'النطاق (اختياري)' : 'Scope (optional)',
                  maxLines: 3,
                ),
                const SizedBox(height: AppSpacing.md),
                CustomTextField(
                  controller: _exclusions,
                  label: isArabic ? 'الاستثناءات (اختياري)' : 'Exclusions (optional)',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.md),
                CustomTextField(
                  controller: _objectives,
                  label: isArabic ? 'الأهداف — هدف في كل سطر' : 'Objectives — one per line',
                  maxLines: 4,
                ),
                const SizedBox(height: AppSpacing.md),
                CustomTextField(
                  controller: _criteria,
                  label: isArabic
                      ? 'معايير القبول — معيار في كل سطر'
                      : 'Acceptance criteria — one per line',
                  maxLines: 4,
                ),
                const SizedBox(height: AppSpacing.lg),
                CustomPrimaryButton(
                  label: isArabic ? 'إنشاء الارتباط' : 'Create engagement',
                  icon: Icons.send_rounded,
                  useGradient: true,
                  isLoading: _submitting,
                  onPressed: canSubmit ? () => _submit(data, isArabic) : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
