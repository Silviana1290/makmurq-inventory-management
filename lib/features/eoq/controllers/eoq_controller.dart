import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/eoq_parameter_model.dart';
import '../../../data/models/eoq_result_model.dart';
import '../../../data/models/item_model.dart';
import '../../../data/repositories/eoq_repository.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/data_status.dart';
import '../services/eoq_calculator.dart';
import '../services/replenishment_service.dart';
import '../services/seasonal_plan_service.dart';

class EoqDraft {
  EoqDraft({
    required this.item,
    required this.period,
    required this.demand,
    required this.orderCost,
    required this.itemCost,
    required this.holdingRate,
    required this.demandStatus,
    required this.orderCostStatus,
    required this.itemCostStatus,
    required this.holdingRateStatus,
    this.actualQty,
    this.leadTimeDays,
    this.serviceLevel,
    this.demandStats,
    this.costShipping = 0,
    this.costCommunication = 0,
    this.costHandling = 0,
    this.costAdmin = 0,
    this.costOther = 0,
    this.costPercent = 0,
    this.costNote,
  });

  final ItemModel item;
  final String period;

  final double demand;
  final double orderCost;
  final double itemCost;
  final double holdingRate;

  final DataStatus demandStatus;
  final DataStatus orderCostStatus;
  final DataStatus itemCostStatus;
  final DataStatus holdingRateStatus;

  final double? actualQty;
  final int? leadTimeDays;
  final int? serviceLevel;
  final DemandStats? demandStats;

  /// Rincian komponen biaya pemesanan.
  final int costShipping;
  final int costCommunication;
  final int costHandling;
  final int costAdmin;
  final int costOther;

  /// Persentase tambahan pada biaya pesan akhir (revisi semhas no. 1).
  final double costPercent;

  int get costSubtotal =>
      costShipping + costCommunication + costHandling + costAdmin + costOther;
  int get costPercentValue => (costSubtotal * costPercent / 100).round();

  final String? costNote;

  /// Rincian komponen biaya pemesanan untuk catatan.
  String get costBreakdownText =>
      'S = ongkir $costShipping + komunikasi $costCommunication + '
          'pengelolaan $costHandling + administrasi $costAdmin + '
          'lain-lain $costOther = $costSubtotal; '
          '+ ${costPercent.toStringAsFixed(costPercent % 1 == 0 ? 0 : 1)}% '
          '($costPercentValue) = ${costSubtotal + costPercentValue}';

  double get holdingCost => itemCost * holdingRate;

  DataStatus get overallStatus => DataStatusX.worst([
    demandStatus,
    orderCostStatus,
    itemCostStatus,
    holdingRateStatus,
  ]);

  EoqInput toInput() => EoqInput(
    demand: demand,
    orderCost: orderCost,
    itemCost: itemCost,
    holdingRate: holdingRate,
  );

  EoqParameterModel toParameter({int? userId}) {
    // Lead time hanya digunakan jika nilainya tersedia dan lebih dari nol.
    final int? validLeadTime = leadTimeDays != null && leadTimeDays! > 0
        ? leadTimeDays
        : null;

    return EoqParameterModel(
      itemId: item.id!,
      period: period,

      // D disimpan sebagai desimal penuh (REAL).
      // Pembulatan hanya dilakukan pada tampilan/rekomendasi.
      // S, C, H tetap rupiah utuh (INTEGER).
      demand: demand,
      orderCost: orderCost.round(),
      itemCost: itemCost.round(),
      holdingRate: holdingRate,
      holdingCost: holdingCost.round(),

      demandStatus: demandStatus,
      orderCostStatus: orderCostStatus,
      itemCostStatus: itemCostStatus,
      holdingRateStatus: holdingRateStatus,

      note: 'Dibuat dari data aplikasi; i sesuai input pengguna.',

      costShipping: costShipping,
      costCommunication: costCommunication,
      costHandling: costHandling,
      costAdmin: costAdmin,
      costOther: costOther,
      costPercent: costPercent,
      costNote: costNote ?? costBreakdownText,

      // Parameter pendukung Safety Stock dan Reorder Point.
      // Hanya terisi jika lead time sudah dikonfirmasi.
      leadTimeDays: validLeadTime,
      serviceLevel: serviceLevel,
      zValue: ReplenishmentService.zFor(serviceLevel),
      avgDailyDemand: demandStats?.dailyMean,
      demandStddev: demandStats?.stdDevDaily,

      createdBy: userId,
      createdAt: DateFormatter.iso(DateTime.now()),
    );
  }
}

/// Payload antarhalaman melalui go_router extra.
class EoqPayload {
  EoqPayload({required this.draft, this.result, this.reorder});

  final EoqDraft draft;
  final EoqResult? result;

  /// Hasil Safety Stock dan Reorder Point jika lead time tersedia.
  final ReorderModel? reorder;
}

/// Provider riwayat hasil EOQ berdasarkan barang.
final eoqHistoryProvider = FutureProvider.autoDispose
    .family<List<EoqResultModel>, int>(
      (ref, itemId) => ref.watch(eoqRepositoryProvider).getHistory(itemId),
);

/// Provider hasil EOQ aktif berdasarkan barang.
final eoqActiveResultProvider = FutureProvider.autoDispose
    .family<EoqResultModel?, int>(
      (ref, itemId) => ref.watch(eoqRepositoryProvider).getActiveResult(itemId),
);

class EoqController extends StateNotifier<bool> {
  EoqController(this._repo) : super(false);

  final EoqRepository _repo;

  Future<String?> saveVersion(EoqDraft draft, {int? userId}) async {
    state = true;

    try {
      final result = EoqCalculator.calculate(
        draft.toInput(),
        actualQty: draft.actualQty,
      );

      // Safety Stock dan Reorder Point bersifat opsional.
      // Perhitungan hanya dilakukan jika data pendukung tersedia.
      final int? validLeadTime =
      draft.leadTimeDays != null && draft.leadTimeDays! > 0
          ? draft.leadTimeDays
          : null;

      final ReorderModel? reorder = ReplenishmentService.compute(
        dailyMean: draft.demandStats?.dailyMean,
        demandStddev: draft.demandStats?.stdDevDaily,
        leadTimeDays: validLeadTime,
        serviceLevel: draft.serviceLevel,
      );

      await _repo.saveVersion(
        parameter: draft.toParameter(userId: userId),
        result: EoqResultModel(
          parameterId: 0, // Diisi repository saat penyimpanan.
          itemId: draft.item.id!,
          version: 0, // Diisi repository saat penyimpanan.

          qStar: result.qStar,
          qFinal: result.qFinal,
          orderFrequency: result.frequencyPerYear,
          intervalDays: result.intervalDays,
          tic: result.totalCostWithPurchase.round(),

          status: draft.overallStatus,
          savedAt: DateFormatter.iso(DateTime.now()),

          // NULL berarti belum dihitung, bukan nol.
          safetyStock: reorder?.safetyStock,
          reorderPoint: reorder?.reorderPoint,
        ),
      );

      return null;
    } catch (e) {
      return e.toString();
    } finally {
      state = false;
    }
  }
}

/// Provider controller EOQ.
final eoqControllerProvider = StateNotifierProvider<EoqController, bool>(
      (ref) => EoqController(ref.watch(eoqRepositoryProvider)),
);

/// Nilai default holding rate sesuai konstanta aplikasi.
const defaultHoldingRate = AppConstants.holdingRateDefault;

class SavedEoqDetail {
  const SavedEoqDetail({
    required this.result,
    required this.parameter,
    required this.item,
    this.plan,
  });
  final EoqResultModel result;
  final EoqParameterModel parameter;
  final ItemModel item;

  /// Rencana bulanan musiman versi ini (null bila belum ada penjualan).
  final SeasonalPlan? plan;
}

final savedEoqDetailProvider = FutureProvider.autoDispose.family<SavedEoqDetail?, int>((ref, id) async {
  final repo = ref.watch(eoqRepositoryProvider);
  final result = await repo.getResultById(id);
  if (result == null) return null;
  final parameter = await repo.getParameterById(result.parameterId);
  if (parameter == null) return null;
  final item = await ref.watch(itemRepositoryProvider).getById(result.itemId);
  if (item == null) return null;
  final periods = await repo.monthlyDemandAt(
    result.itemId,
    until: result.savedAt,
  );
  final plan = SeasonalPlanService.build(
    periods: periods,
    annualDemand: parameter.demand,
    q: result.qFinal,
  );
  return SavedEoqDetail(
    result: result,
    parameter: parameter,
    item: item,
    plan: plan,
  );
});
