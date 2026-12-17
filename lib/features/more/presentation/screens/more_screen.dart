import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/access/erp_role.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/demo/demo_database.dart';
import 'package:saudiaaaa/core/demo/demo_mode.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_effects.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/theme/theme_provider.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/core/widgets/section_header.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_state.dart';
import 'package:saudiaaaa/features/cfo360/presentation/cfo360_providers.dart';
import 'package:saudiaaaa/features/cfo360/presentation/screens/cfo360_screen.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';
import 'package:saudiaaaa/features/expenses/presentation/screens/expenses_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/reports/presentation/reports_strings.dart';
import 'package:saudiaaaa/features/reports/presentation/screens/reports_screen.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final colors = context.appColors;
    final themeMode = ref.watch(themeModeProvider);
    final cfoEnabled =
        ref.watch(enabledModulesProvider).valueOrNull?.contains('cfo360') ??
            false;
    // Button → Policy → Composer, like every other action: a role that may
    // not sell (accountant, viewer, HR) never sees the till.
    final canSell =
        canOfferErpAction(ref, ErpEntity.posSale, ErpAction.create);
    final canSeeStockRegister =
        canOfferErpAction(ref, ErpEntity.stockMovement, ErpAction.list);
    final canSeeReports = ReportsScreen.isAvailable(ref);
    final policy = ref.watch(accessPolicyProvider);
    // Each tile shows only for a role that can use it: a department login
    // sees its own area, not a row of greyed-out ones.
    final canSeeExpenses =
        canOfferErpAction(ref, ErpEntity.expenseClaim, ErpAction.list);
    // Approvals: claims waiting for whoever may decide on them.
    final canApprove =
        policy.allows(ErpEntity.expenseClaim, ErpAction.approve);
    // Wiping the sample company is for whoever runs it, not every login.
    final canResetData = kDemoMode &&
        (policy.role == ErpRole.owner || policy.role == ErpRole.admin);

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: AppSpacing.screenPadding,
      children: [
        ScreenHeader(
          title: AppStrings.settings(isArabic),
          subtitle: isArabic ? 'تخصيص التطبيق' : 'Customize your experience',
        ),
        const SizedBox(height: AppSpacing.lg),
        const _ProfileCard(),
        const SizedBox(height: AppSpacing.xl),
        SectionHeader(title: AppStrings.theme(isArabic)),
        _SettingsTile(
          icon: Icons.dark_mode_outlined,
          title: AppStrings.darkMode(isArabic),
          trailing: Switch.adaptive(
            value:
                themeMode == ThemeMode.dark ||
                (themeMode == ThemeMode.system &&
                    MediaQuery.platformBrightnessOf(context) ==
                        Brightness.dark),
            onChanged: (isDark) => ref
                .read(themeModeProvider.notifier)
                .setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light),
          ),
        ),
        _SettingsTile(
          icon: Icons.brightness_auto_outlined,
          title: AppStrings.systemMode(isArabic),
          onTap: () => ref
              .read(themeModeProvider.notifier)
              .setThemeMode(ThemeMode.system),
          trailing: Icon(
            themeMode == ThemeMode.system
                ? Icons.check_circle_rounded
                : Icons.circle_outlined,
            color: themeMode == ThemeMode.system
                ? AppColors.brandPrimary
                : colors.textTertiary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(title: AppStrings.language(isArabic)),
        _SettingsTile(
          icon: Icons.language_rounded,
          title: isArabic ? 'العربية' : 'English',
          subtitle: isArabic ? 'English' : 'العربية',
          onTap: () => ref.read(localeProvider.notifier).toggle(),
          trailing: const Icon(
            Icons.swap_horiz_rounded,
            color: AppColors.brandPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(title: isArabic ? 'العمليات' : 'Operations'),
        if (canSell)
          _SettingsTile(
            icon: Icons.point_of_sale_rounded,
            title: PosStrings.title(isArabic),
            subtitle: PosStrings.subtitle(isArabic),
            onTap: () => openErpAction(
              context,
              ref,
              ErpEntity.posSale,
              ErpAction.create,
              isArabic: isArabic,
            ),
          ),
        // Shown only when the company has the CFO 360 add-on, exactly as the
        // website gates its menu on /system-builder/my-modules.
        if (cfoEnabled)
          _SettingsTile(
            icon: Icons.account_balance_outlined,
            title: isArabic ? 'CFO 360 — المكتب المالي' : 'CFO 360 — Finance office',
            subtitle: isArabic
                ? 'الضوابط، الخدمات، الفريق والارتباطات'
                : 'Controls, services, team and engagements',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const Cfo360Screen()),
            ),
          ),
        if (canSeeExpenses)
          _SettingsTile(
            icon: Icons.receipt_long_outlined,
            title: AppStrings.expensesTitle(isArabic),
            subtitle: isArabic
                ? 'مطالبات المصروفات ببنودها واعتمادها'
                : 'Expense claims, their lines and approval',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ExpensesScreen()),
            ),
          ),
        if (canSeeStockRegister)
          _SettingsTile(
            icon: Icons.swap_vert_rounded,
            title: InventoryStrings.movements(isArabic),
            subtitle: InventoryStrings.registerSubtitle(isArabic),
            onTap: () => openErpAction(
              context,
              ref,
              ErpEntity.stockMovement,
              ErpAction.list,
              isArabic: isArabic,
            ),
          ),
        if (canApprove)
          _SettingsTile(
            icon: Icons.checklist_rounded,
            title: isArabic ? 'الموافقات' : 'Approvals',
            subtitle: isArabic
                ? 'مطالبات المصروفات بانتظار الاعتماد'
                : 'Expense claims awaiting approval',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ExpensesScreen(
                  initialStatus: ExpenseStatus.pending,
                ),
              ),
            ),
          ),
        if (canSeeReports)
          _SettingsTile(
            icon: Icons.bar_chart_rounded,
            title: ReportsStrings.title(isArabic),
            subtitle: ReportsStrings.tileSubtitle(isArabic),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ReportsScreen()),
            ),
          ),
        if (canResetData) ...[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: isArabic ? 'البيانات' : 'Data'),
          _SettingsTile(
            icon: Icons.restart_alt_rounded,
            title: isArabic
                ? 'إعادة ضبط البيانات التجريبية'
                : 'Reset the sample data',
            subtitle: isArabic
                ? 'يرجّع الشركة النموذجية لحالتها الأصلية'
                : 'Puts the sample company back as it started',
            onTap: () => _confirmReset(context, isArabic),
            isDestructive: true,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(title: AppStrings.logout(isArabic)),
        _SettingsTile(
          icon: Icons.logout_rounded,
          title: AppStrings.logout(isArabic),
          subtitle: isArabic ? 'العودة لصفحة الدخول' : 'Return to sign in',
          onTap: () => _confirmLogout(context, isArabic),
          isDestructive: true,
          trailing: Icon(Icons.chevron_right_rounded, color: colors.error),
        ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}

/// The signed-in account, straight from the auth session.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final state = context.watch<AuthCubit>().state;

    // Only reachable while authenticated, but stay defensive: a forced logout
    // can rebuild this frame before the shell is swapped out.
    if (state is! AuthAuthenticated) return const SizedBox.shrink();
    final user = state.user;

    final initial =
        user.fullName.trim().isEmpty ? '?' : user.fullName.trim()[0].toUpperCase();

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  user.email,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: colors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (user.company != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    user.company!.name,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: colors.textTertiary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (user.role.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.brandPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
              ),
              child: Text(
                user.accountRole.isSupported
                    ? user.accountRole.label(
                        Localizations.localeOf(context).languageCode == 'ar',
                      )
                    : user.role,
                style: const TextStyle(
                  color: AppColors.brandPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatefulWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.isDestructive = false,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isDestructive;
  final bool enabled;

  @override
  State<_SettingsTile> createState() => _SettingsTileState();
}

class _SettingsTileState extends State<_SettingsTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final iconColor = widget.isDestructive
        ? colors.error
        : AppColors.brandPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: GestureDetector(
        onTapDown: widget.onTap != null
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapUp: widget.onTap != null
            ? (_) => setState(() => _pressed = false)
            : null,
        onTapCancel: widget.onTap != null
            ? () => setState(() => _pressed = false)
            : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: AppEffects.fast,
          curve: AppEffects.easeOut,
          child: Opacity(
            opacity: widget.enabled ? 1 : 0.5,
            child: AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          iconColor.withValues(alpha: 0.18),
                          iconColor.withValues(alpha: 0.06),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(widget.icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: widget.isDestructive
                                    ? colors.error
                                    : colors.textPrimary,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks before signing out; a mis-tap on a field device shouldn't cost the
/// session (and with it any form the user was about to fill).
Future<void> _confirmLogout(BuildContext context, bool isArabic) async {
  final cubit = context.read<AuthCubit>();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppStrings.logoutConfirmTitle(isArabic)),
      content: Text(AppStrings.logoutConfirmBody(isArabic)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(AppStrings.cancel(isArabic)),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(AppStrings.logout(isArabic)),
        ),
      ],
    ),
  );
  if (confirmed ?? false) await cubit.logout();
}

/// Local mode only: puts the sample company back as it was seeded, then signs
/// out so every screen starts from the fresh data.
Future<void> _confirmReset(BuildContext context, bool isArabic) async {
  final cubit = context.read<AuthCubit>();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        isArabic ? 'إعادة ضبط البيانات؟' : 'Reset the sample data?',
      ),
      content: Text(
        isArabic
            ? 'كل ما أضفته على هذا الجهاز (فواتير، مخزون، مصروفات…) سيُحذف '
                'وترجع الشركة النموذجية كما كانت. سيتم تسجيل خروجك.'
            : 'Everything added on this device (invoices, stock, expenses…) '
                'is removed and the sample company starts over. You will be '
                'signed out.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(AppStrings.cancel(isArabic)),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(isArabic ? 'إعادة الضبط' : 'Reset'),
        ),
      ],
    ),
  );
  if (!(confirmed ?? false)) return;
  await DemoDatabase.instance.reset();
  await cubit.logout();
}
