import '../../shared/enums/payment_method.dart';

class PurchaseModel {
  const PurchaseModel({
    this.id,
    required this.invoiceNo,
    required this.supplierId,
    this.supplierName,
    required this.purchaseDate,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
    required this.paymentMethod,
    this.note,
    required this.createdAt,
    this.lineCount = 0,
  });

  final int? id;
  final String invoiceNo;
  final int supplierId;
  final String? supplierName; // hasil join
  final String purchaseDate; // ISO tanggal
  final int subtotal, shippingCost, total;
  final PaymentMethod paymentMethod;
  final String? note;
  final String createdAt;
  final int lineCount; // hasil join purchase_details (tampilan daftar)

  factory PurchaseModel.fromMap(Map<String, Object?> m) => PurchaseModel(
    id: m['id'] as int?,
    invoiceNo: m['invoice_no'] as String,
    supplierId: m['supplier_id'] as int,
    supplierName: m['supplier_name'] as String?,
    purchaseDate: m['purchase_date'] as String,
    subtotal: m['subtotal'] as int,
    shippingCost: m['shipping_cost'] as int,
    total: m['total'] as int,
    paymentMethod: PaymentMethodX.fromDb(m['payment_method'] as String),
    note: m['note'] as String?,
    createdAt: m['created_at'] as String,
    lineCount: (m['line_count'] as int?) ?? 0,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'invoice_no': invoiceNo,
    'supplier_id': supplierId,
    'purchase_date': purchaseDate,
    'subtotal': subtotal,
    'shipping_cost': shippingCost,
    'total': total,
    'payment_method': paymentMethod.db,
    'note': note,
    'created_at': createdAt,
  };
}
