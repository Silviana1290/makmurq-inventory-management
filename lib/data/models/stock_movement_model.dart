import '../../shared/enums/movement_type.dart';

class StockMovementModel {
  const StockMovementModel({
    this.id,
    required this.itemId,
    this.itemName,
    required this.type,
    required this.qty,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.refType,
    this.refId,
    this.note,
    required this.occurredAt,
    this.createdBy,
  });

  final int? id;
  final int itemId;
  final String? itemName; // hasil join
  final MovementType type;
  final int qty; // bertanda untuk penyesuaian, positif untuk masuk/keluar
  final int balanceBefore, balanceAfter;
  final String refType; // 'pembelian' | 'manual' | 'koreksi'
  final int? refId;
  final String? note;
  final String occurredAt;
  final int? createdBy;

  bool get isMasuk => type == MovementType.masuk;

  factory StockMovementModel.fromMap(Map<String, Object?> m) =>
      StockMovementModel(
        id: m['id'] as int?,
        itemId: m['item_id'] as int,
        itemName: m['item_name'] as String?,
        type: MovementTypeX.fromDb(m['type'] as String),
        qty: m['qty'] as int,
        balanceBefore: m['balance_before'] as int,
        balanceAfter: m['balance_after'] as int,
        refType: m['ref_type'] as String,
        refId: m['ref_id'] as int?,
        note: m['note'] as String?,
        occurredAt: m['occurred_at'] as String,
        createdBy: m['created_by'] as int?,
      );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'item_id': itemId,
    'type': type.db,
    'qty': qty,
    'balance_before': balanceBefore,
    'balance_after': balanceAfter,
    'ref_type': refType,
    'ref_id': refId,
    'note': note,
    'occurred_at': occurredAt,
    'created_by': createdBy,
  };
}
