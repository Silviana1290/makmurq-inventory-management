class SaleDetailModel {
  const SaleDetailModel({
    this.id,
    this.saleId = 0,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.qty,
    required this.unitPrice,
    this.costPrice = 0,
  });

  final int? id;
  final int saleId, itemId, qty, unitPrice;

  /// Harga pokok per satuan saat transaksi (disalin dari harga beli barang).
  final int costPrice;
  final String itemName, unit;

  int get lineTotal => qty * unitPrice;
  int get lineProfit => qty * (unitPrice - costPrice);

  factory SaleDetailModel.fromMap(Map<String, Object?> m) => SaleDetailModel(
    id: m['id'] as int?,
    saleId: m['sale_id'] as int,
    itemId: m['item_id'] as int,
    itemName: m['item_name'] as String,
    unit: m['unit'] as String,
    qty: m['qty'] as int,
    unitPrice: m['unit_price'] as int,
    costPrice: (m['cost_price'] as int?) ?? 0,
  );
}
