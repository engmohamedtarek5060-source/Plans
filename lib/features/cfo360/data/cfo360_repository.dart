import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_service.dart';
import 'package:saudiaaaa/features/cfo360/domain/cfo360_models.dart';

/// CFO 360 over the same endpoints the website uses (see [ApiEndpoints]).
class Cfo360Repository {
  const Cfo360Repository(this._api);

  final ApiService _api;

  Future<Set<String>> enabledModules() async =>
      enabledModulesFromJson(await _api.getObject(ApiEndpoints.myModules));

  Future<CfoOverview> overview() async =>
      CfoOverview.fromJson(await _api.getObject(ApiEndpoints.cfoOverview));

  Future<CriticalControls> criticalControls() async => CriticalControls.fromJson(
        await _api.getObject(ApiEndpoints.cfoCriticalControls),
      );

  Future<FinanceOffice> financeOffice() async =>
      FinanceOffice.fromJson(await _api.getObject(ApiEndpoints.cfoServices));

  Future<FinanceTeam> team() async =>
      FinanceTeam.fromJson(await _api.getObject(ApiEndpoints.cfoTeam));

  Future<TeamWorkload> workload() async =>
      TeamWorkload.fromJson(await _api.getObject(ApiEndpoints.cfoWorkload));

  Future<List<Engagement>> engagements() async =>
      (await _api.getList(ApiEndpoints.cfoEngagements))
          .map(Engagement.fromJson)
          .toList();

  Future<SlaWatch> slaWatch() async =>
      SlaWatch.fromJson(await _api.getObject(ApiEndpoints.cfoSlaWatch));

  Future<EngagementComposerData> composer() async =>
      EngagementComposerData.fromJson(
        await _api.getObject(ApiEndpoints.cfoEngagementComposer),
      );

  Future<EngagementTypeNames> engagementTypeNames() async =>
      engagementTypeNamesFromCatalogue(
        await _api.getObject(ApiEndpoints.cfoCatalogue),
      );

  /// The idempotency key travels in the body (as the website sends it) and as
  /// the `Idempotency-Key` header, so a re-sent submit creates one
  /// engagement.
  Future<EngagementCreateResult> createEngagement(NewEngagement e) async =>
      EngagementCreateResult.fromJson(
        await _api.postObject(
          ApiEndpoints.cfoEngagements,
          body: e.toJson(),
          idempotencyKey: e.idempotencyKey,
        ),
      );

  Future<OperationsSummary> operations() async {
    final results = await Future.wait([
      _api.getObject(ApiEndpoints.cfoRecipes),
      _api.getObject(ApiEndpoints.cfoRuns),
    ]);
    final (total, byStatus) = OperationsSummary.runsFromJson(results[1]);
    return OperationsSummary(
      recipes: OperationsSummary.recipesFromJson(results[0]),
      totalRuns: total,
      runsByStatus: byStatus,
    );
  }
}
