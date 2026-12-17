import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/features/auth/domain/entities/auth_user.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_state.dart';

/// The signed-in user, mirrored from [AuthCubit] into Riverpod so the
/// Riverpod-side features can ask the [AccessPolicy] without a BuildContext.
///
/// Written only by [SessionBridge].
final sessionUserProvider = StateProvider<AuthUser?>((ref) => null);

/// The policy for the current user. Rebuilds whenever the session changes, so
/// every screen watching it re-evaluates its buttons after a re-login.
final accessPolicyProvider = Provider<AccessPolicy>(
  (ref) => AccessPolicy(ref.watch(sessionUserProvider)),
);

/// Keeps [sessionUserProvider] in step with [AuthCubit].
///
/// Sits under both the Bloc providers and the ProviderScope. It reads the
/// cubit's current state once (the session may already be restored by the
/// time this mounts) and then follows its stream.
class SessionBridge extends ConsumerStatefulWidget {
  const SessionBridge({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SessionBridge> createState() => _SessionBridgeState();
}

class _SessionBridgeState extends ConsumerState<SessionBridge> {
  StreamSubscription<AuthState>? _subscription;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<AuthCubit>();
    // Riverpod forbids writing a provider while the tree is building, and
    // initState runs during a build — so the first sync waits a microtask.
    final initial = cubit.state;
    scheduleMicrotask(() {
      if (mounted) _sync(initial);
    });
    _subscription = cubit.stream.listen(_sync);
  }

  void _sync(AuthState state) {
    final user = state is AuthAuthenticated ? state.user : null;
    final current = ref.read(sessionUserProvider);
    // AuthLoading must not wipe a live session (login screens pass through it
    // while the old user is still on screen).
    if (state is AuthLoading) return;
    if (current != user) {
      ref.read(sessionUserProvider.notifier).state = user;
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
