import '../../shared/enums/data_status.dart';

class EoqParameterModel {
  const EoqParameterModel({
    this.id,
    required this.itemId,
    required this.period,
    required this.demand,
    required this.orderCost,
    required this.itemCost,
    required this.holdingRate,
    required this.holdingCost,
    this.demandStatus = DataStatus.perluKonfirmasi,
    this.orderCostStatus = DataStatus.perluKonfirmasi,
    this.itemCostStatus = DataStatus.faktual,
    this.holdingRateStatus = DataStatus.simulasi,
    this.note,
    this.createdBy,
    required this.createdAt,
    this.costShipping = 0,
    this.costCommunication = 0,
    this.costHandling = 0,
    this.costAdmin = 0,
    this.costOther = 0,
    this.costPercent = 0,
    this.costNote,
    // Parameter pendukung SS/ROP — Tabel 3.4 (revisi Bab III).
    // Semuanya nullable: tetap NULL selama data lead time, simpangan baku,
    // dan tingkat layanan belum dikonfirmasi pengelola (batasan 1.4 butir 5).
    this.leadTimeDays,
    this.avgDailyDemand,
    this.demandStddev,
    this.serviceLevel,
    this.zValue,
  });

  final int? id;
  final int itemId;
  final String period; // mis. '02/2026' atau '2025'

  /// D disimpan sebagai desimal penuh (REAL); subbab 4.4.1: pembulatan ke
  /// unit kemasan terdekat hanya dilakukan pada tampilan/rekomendasi.
  final double demand;
  final int orderCost, itemCost, holdingCost;
  final double holdingRate;
  final DataStatus demandStatus,
      orderCostStatus,
      itemCostStatus,
      holdingRateStatus;
  final String? note;
  final int? createdBy;
  final String createdAt;

  /// Rincian komponen biaya pemesanan S — revisi penguji no. 1:
  /// S = ongkir + komunikasi + pengelolaan + administrasi + lain-lain.
  /// order_cost menyimpan TOTAL (jumlah seluruh komponen).
  final int costShipping, costCommunication, costHandling, costAdmin, costOther;

  /// Revisi seminar hasil no. 1: persentase tambahan (%) pada biaya akhir.
  /// S akhir = subtotal komponen × (1 + costPercent/100).
  final double costPercent;
  final String? costNote;

  /// Parameter pendukung safety stock & reorder point (Persamaan 2.5-2.6).
  final int? leadTimeDays; // hari, dari catatan pemasok
  final double? avgDailyDemand; // d̄ permintaan harian
  final double? demandStddev; // σ_d dari histori yang memadai
  final int? serviceLevel; // persen, hasil kesepakatan pengelola
  final double? zValue; // nilai Z yang sesuai serviceLevel

  /// Kelima parameter pendukung harus terisi dan valid sebelum
  /// SS/ROP boleh dihitung dan disimpan sebagai hasil.
  bool get hasReorderInputs =>
      leadTimeDays != null &&
      leadTimeDays! > 0 &&
      avgDailyDemand != null &&
      avgDailyDemand! > 0 &&
      demandStddev != null &&
      demandStddev! > 0 &&
      serviceLevel != null &&
      zValue != null;

  /// Subtotal komponen sebelum persentase.
  int get orderCostSubtotal =>
      costShipping + costCommunication + costHandling + costAdmin + costOther;

  /// Nilai rupiah dari persentase tambahan.
  int get orderCostPercentValue =>
      (orderCostSubtotal * costPercent / 100).round();

  /// S akhir = subtotal + persentase tambahan.
  int get orderCostTotal => orderCostSubtotal + orderCostPercentValue;

  DataStatus get worstStatus => DataStatusX.worst([
    demandStatus,
    orderCostStatus,
    itemCostStatus,
    holdingRateStatus,
  ]);

  factory EoqParameterModel.fromMap(Map<String, Object?> m) =>
      EoqParameterModel(
        id: m['id'] as int?,
        itemId: m['item_id'] as int,
        period: m['period'] as String,
        demand: (m['demand'] as num).toDouble(),
        orderCost: m['order_cost'] as int,
        itemCost: m['item_cost'] as int,
        holdingRate: (m['holding_rate'] as num).toDouble(),
        holdingCost: m['holding_cost'] as int,
        demandStatus: DataStatusX.fromDb(m['demand_status'] as String),
        orderCostStatus: DataStatusX.fromDb(m['order_cost_status'] as String),
        itemCostStatus: DataStatusX.fromDb(m['item_cost_status'] as String),
        holdingRateStatus: DataStatusX.fromDb(
          m['holding_rate_status'] as String,
        ),
        note: m['note'] as String?,
        createdBy: m['created_by'] as int?,
        createdAt: m['created_at'] as String,
        costShipping: (m['cost_shipping'] as int?) ?? 0,
        costCommunication: (m['cost_communication'] as int?) ?? 0,
        costHandling: (m['cost_handling'] as int?) ?? 0,
        costAdmin: (m['cost_admin'] as int?) ?? 0,
        costOther: (m['cost_other'] as int?) ?? 0,
        costPercent: (m['cost_percent'] as num?)?.toDouble() ?? 0,
        costNote: m['cost_note'] as String?,
        leadTimeDays: m['lead_time_days'] as int?,
        avgDailyDemand: (m['avg_daily_demand'] as num?)?.toDouble(),
        demandStddev: (m['demand_stddev'] as num?)?.toDouble(),
        serviceLevel: m['service_level'] as int?,
        zValue: (m['z_value'] as num?)?.toDouble(),
      );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'item_id': itemId,
    'period': period,
    'demand': demand,
    'order_cost': orderCost,
    'item_cost': itemCost,
    'holding_rate': holdingRate,
    'holding_cost': holdingCost,
    'demand_status': demandStatus.db,
    'order_cost_status': orderCostStatus.db,
    'item_cost_status': itemCostStatus.db,
    'holding_rate_status': holdingRateStatus.db,
    'note': note,
    'created_by': createdBy,
    'created_at': createdAt,
    'cost_shipping': costShipping,
    'cost_communication': costCommunication,
    'cost_handling': costHandling,
    'cost_admin': costAdmin,
    'cost_other': costOther,
    'cost_percent': costPercent,
    'cost_note': costNote,
    'lead_time_days': leadTimeDays,
    'avg_daily_demand': avgDailyDemand,
    'demand_stddev': demandStddev,
    'service_level': serviceLevel,
    'z_value': zValue,
  };
}
