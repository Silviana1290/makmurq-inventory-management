class PurchaseDetailModel {
  const PurchaseDetailModel({
    this.id,
    required this.purchaseId,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
  });

  final int? id;
  final int purchaseId, itemId, qty, unitPrice, lineTotal;
  final String itemName, unit;

  factory PurchaseDetailModel.fromMap(Map<String, Object?> m) =>
      PurchaseDetailModel(
        id: m['id'] as int?,
        purchaseId: m['purchase_id'] as int,
        itemId: m['item_id'] as int,
        itemName: m['item_name'] as String,
        unit: m['unit'] as String,
        qty: m['qty'] as int,
        unitPrice: m['unit_price'] as int,
        lineTotal: m['line_total'] as int,
      );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'purchase_id': purchaseId,
    'item_id': itemId,
    'item_name': itemName,
    'unit': unit,
    'qty': qty,
    'unit_price': unitPrice,
    'line_total': lineTotal,
  };
}
