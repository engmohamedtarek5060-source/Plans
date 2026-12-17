import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/responsive/responsive.dart';
import 'package:saudiaaaa/core/responsive/responsive_center.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_effects.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/widgets/animated_bottom_nav.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/inventory_screen.dart';
import 'package:saudiaaaa/features/more/presentation/screens/more_screen.dart';
import 'package:saudiaaaa/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:saudiaaaa/features/notifications/presentation/widgets/notifications_sheet.dart';
import 'package:saudiaaaa/features/sales/presentation/screens/sales_screen.dart';
import 'package:saudiaaaa/features/shell/presentation/providers/shell_provider.dart';
import 'package:saudiaaaa/features/treasury/presentation/screens/treasury_screen.dart';

class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  static const _screens = [
    DashboardScreen(),
    SalesScreen(),
    InventoryScreen(),
    TreasuryScreen(),
    MoreScreen(),
  ];

  static const _exitWindow = Duration(seconds: 2);

  /// The tabs (by their index in [_screens]) this role may use: a
  /// department login sees its own area only. Home and More are for all.
  static List<int> _visibleTabs(AccessPolicy policy) => [
        0,
        if (policy.allows(ErpEntity.salesInvoice, ErpAction.list)) 1,
        if (policy.allows(ErpEntity.product, ErpAction.list)) 2,
        if (policy.allows(ErpEntity.bankAccount, ErpAction.list)) 3,
        4,
      ];

  DateTime? _lastHomeBackAt;

  void _handleBack(int currentIndex, bool isArabic) {
    // From any other tab, land on Home first.
    if (currentIndex != 0) {
      _lastHomeBackAt = null;
      ref.read(shellIndexProvider.notifier).setIndex(0);
      return;
    }

    // On Home: first back shows a hint, second within the window exits.
    final now = DateTime.now();
    final previous = _lastHomeBackAt;
    if (previous != null && now.difference(previous) <= _exitWindow) {
      SystemNavigator.pop();
      return;
    }

    _lastHomeBackAt = now;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppStrings.pressBackAgainToExit(isArabic)),
          behavior: SnackBarBehavior.floating,
          duration: _exitWindow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final visibleTabs = _visibleTabs(ref.watch(accessPolicyProvider));
    final selected = ref.watch(shellIndexProvider);
    // A tab this role may not use (an action link, a role switch) lands on
    // Home instead.
    final currentIndex = visibleTabs.contains(selected) ? selected : 0;
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final allItems = [
      BottomNavItem(
        icon: Icons.grid_view_rounded,
        activeIcon: Icons.grid_view_rounded,
        label: AppStrings.navDashboard(isArabic),
      ),
      BottomNavItem(
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        label: AppStrings.navSales(isArabic),
      ),
      BottomNavItem(
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        label: AppStrings.navInventory(isArabic),
      ),
      BottomNavItem(
        icon: Icons.account_balance_wallet_outlined,
        activeIcon: Icons.account_balance_wallet_rounded,
        label: AppStrings.navTreasury(isArabic),
      ),
      BottomNavItem(
        icon: Icons.more_horiz_rounded,
        activeIcon: Icons.more_horiz_rounded,
        label: AppStrings.navMore(isArabic),
      ),
    ];
    final colors = context.appColors;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack(currentIndex, isArabic);
      },
      child: Scaffold(
        extendBody: true,
        body: PremiumBackground(
          child: Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: ResponsiveCenter(
                    child: GlassSurface(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              gradient: AppColors.brandGradient,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: AppEffects.glowShadow(
                                AppColors.brandPrimary,
                                blur: 14,
                              ),
                            ),
                            child: const Icon(
                              Icons.insights_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.appName(isArabic),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  isArabic ? 'الفرع الرئيسي' : 'Main Branch',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          _NotificationButton(colors: colors),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  // Leave room for the floating bottom nav; a touch less in
                  // landscape where vertical space is scarce.
                  padding: EdgeInsets.only(
                    bottom: context.isLandscape ? 72 : 88,
                  ),
                  child: AnimatedSwitcher(
                    duration: AppEffects.normal,
                    switchInCurve: AppEffects.easeOut,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.02),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey<int>(currentIndex),
                      // Every main screen is centered to a readable width on
                      // large screens; a no-op on phones.
                      child: ResponsiveCenter(child: _screens[currentIndex]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: AnimatedBottomNav(
          // The bar shows the visible tabs only; the provider keeps the full
          // tab index, so action links (ShellTabTarget) stay valid.
          currentIndex: visibleTabs.indexOf(currentIndex),
          onTap: (position) {
            _lastHomeBackAt = null;
            ref
                .read(shellIndexProvider.notifier)
                .setIndex(visibleTabs[position]);
          },
          items: [for (final tab in visibleTabs) allItems[tab]],
        ),
      ),
    );
  }
}

class _NotificationButton extends ConsumerWidget {
  const _NotificationButton({required this.colors});

  final AppColorExtension colors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Real unread count; resolves to 0 on any error (see the provider).
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    final bell = Icon(
      Icons.notifications_outlined,
      color: colors.textPrimary,
      size: 22,
    );

    return Material(
      color: colors.inputFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => NotificationsSheet.show(context),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs + 2),
          // Show the badge only when there is something unread.
          child: unread == 0
              ? bell
              : Badge(
                  label: Text(
                    unread > 99 ? '99+' : '$unread',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: AppColors.brandPrimary,
                  child: bell,
                ),
        ),
      ),
    );
  }
}
