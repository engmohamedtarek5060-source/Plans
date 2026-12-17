import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/di/app_dependencies.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/features/cfo360/data/cfo360_repository.dart';
import 'package:saudiaaaa/features/cfo360/domain/cfo360_models.dart';

final cfo360RepositoryProvider = Provider<Cfo360Repository>(
  (ref) => Cfo360Repository(ref.watch(apiServiceProvider)),
);

/// The tenant's enabled modules. An error (no access, offline) is an empty
/// set, so a gated menu entry simply doesn't show.
final enabledModulesProvider = FutureProvider.autoDispose<Set<String>>((
  ref,
) async {
  try {
    return await ref.watch(cfo360RepositoryProvider).enabledModules();
  } on ApiException {
    return const <String>{};
  }
});

final cfoOverviewProvider = FutureProvider.autoDispose<CfoOverview>(
  (ref) => ref.watch(cfo360RepositoryProvider).overview(),
);

final cfoCriticalControlsProvider =
    FutureProvider.autoDispose<CriticalControls>(
  (ref) => ref.watch(cfo360RepositoryProvider).criticalControls(),
);

final cfoFinanceOfficeProvider = FutureProvider.autoDispose<FinanceOffice>(
  (ref) => ref.watch(cfo360RepositoryProvider).financeOffice(),
);

final cfoTeamProvider = FutureProvider.autoDispose<FinanceTeam>(
  (ref) => ref.watch(cfo360RepositoryProvider).team(),
);

final cfoWorkloadProvider = FutureProvider.autoDispose<TeamWorkload>(
  (ref) => ref.watch(cfo360RepositoryProvider).workload(),
);

final cfoEngagementsProvider = FutureProvider.autoDispose<List<Engagement>>(
  (ref) => ref.watch(cfo360RepositoryProvider).engagements(),
);

final cfoSlaWatchProvider = FutureProvider.autoDispose<SlaWatch>(
  (ref) => ref.watch(cfo360RepositoryProvider).slaWatch(),
);

final cfoComposerProvider =
    FutureProvider.autoDispose<EngagementComposerData>(
  (ref) => ref.watch(cfo360RepositoryProvider).composer(),
);

/// Type names are only labels: a failure leaves the raw keys on screen.
final cfoEngagementTypeNamesProvider =
    FutureProvider.autoDispose<EngagementTypeNames>((ref) async {
  try {
    return await ref.watch(cfo360RepositoryProvider).engagementTypeNames();
  } on ApiException {
    return const {};
  }
});

final cfoOperationsProvider = FutureProvider.autoDispose<OperationsSummary>(
  (ref) => ref.watch(cfo360RepositoryProvider).operations(),
);
