import '../../shared/enums/data_status.dart';

class EoqResultModel {
  const EoqResultModel({
    this.id,
    required this.parameterId,
    required this.itemId,
    required this.version,
    required this.qStar,
    required this.qFinal,
    required this.orderFrequency,
    required this.intervalDays,
    required this.tic,
    required this.status,
    this.isActive = false,
    required this.savedAt,
    // Nullable sesuai rancangan Bab III (Tabel 3.4): terisi hanya bila
    // seluruh parameter pendukung SS/ROP pada eoq_parameters sudah
    // diisi data yang dikonfirmasi pengelola. NULL = "belum dihitung",
    // BUKAN nol.
    this.safetyStock,
    this.reorderPoint,
  });

  final int? id;
  final int parameterId, itemId, version;
  final double qStar, orderFrequency, intervalDays;
  final int qFinal, tic;
  final DataStatus status;
  final bool isActive;
  final String savedAt;

  /// Safety stock (Persamaan 2.5) — null bila input belum dikonfirmasi.
  final int? safetyStock;

  /// Reorder point (Persamaan 2.6) — null bila input belum dikonfirmasi.
  final int? reorderPoint;

  /// ROP dapat dipakai sebagai pemicu pesan ulang hanya bila tersedia.
  bool get hasReorder {
    final point = reorderPoint;
    return point != null && point > 0;
  }

  factory EoqResultModel.fromMap(Map<String, Object?> m) => EoqResultModel(
    id: m['id'] as int?,
    parameterId: m['parameter_id'] as int,
    itemId: m['item_id'] as int,
    version: m['version'] as int,
    qStar: (m['q_star'] as num).toDouble(),
    qFinal: m['q_final'] as int,
    orderFrequency: (m['order_frequency'] as num).toDouble(),
    intervalDays: (m['interval_days'] as num).toDouble(),
    tic: m['tic'] as int,
    status: DataStatusX.fromDb(m['status'] as String),
    isActive: (m['is_active'] as int) == 1,
    savedAt: m['saved_at'] as String,
    safetyStock: m['safety_stock'] as int?,
    reorderPoint: m['reorder_point'] as int?,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'parameter_id': parameterId,
    'item_id': itemId,
    'version': version,
    'q_star': qStar,
    'q_final': qFinal,
    'order_frequency': orderFrequency,
    'interval_days': intervalDays,
    'tic': tic,
    'status': status.db,
    'is_active': isActive ? 1 : 0,
    'saved_at': savedAt,
    'safety_stock': safetyStock,
    'reorder_point': reorderPoint,
  };
}
