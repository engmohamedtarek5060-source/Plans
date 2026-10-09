import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/responsive/responsive_center.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_cubit.dart';

/// Shown when the server assigns a role this build does not know.
///
/// Guessing a destination would put someone on screens they can't use (or
/// shouldn't see), so the app says so plainly and offers a way out.
class UnsupportedRoleScreen extends ConsumerWidget {
  const UnsupportedRoleScreen({required this.rawRole, super.key});

  /// The role string exactly as the server sent it, for support tickets.
  final String rawRole;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final shownRole = rawRole.trim().isEmpty ? '—' : rawRole.trim();

    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: ResponsiveCenter(
            child: EmptyState(
              icon: Icons.lock_person_outlined,
              title: AppStrings.unsupportedRoleTitle(isArabic),
              subtitle: AppStrings.unsupportedRoleBody(isArabic, shownRole),
              actionLabel: AppStrings.logout(isArabic),
              onAction: () => context.read<AuthCubit>().logout(),
            ),
          ),
        ),
      ),
    );
  }
}
