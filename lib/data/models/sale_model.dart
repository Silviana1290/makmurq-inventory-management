import '../../shared/enums/payment_method.dart';

class SaleModel {
  const SaleModel({
    this.id,
    this.invoiceNo = '',
    required this.saleDate,
    this.customerName,
    this.subtotal = 0,
    this.discount = 0,
    this.total = 0,
    required this.paymentMethod,
    this.status = 'selesai',
    this.note,
    required this.createdAt,
    this.lineCount = 0,
    this.profit = 0,
  });

  final int? id;
  final String invoiceNo;
  final String saleDate; // ISO
  final String? customerName;
  final int subtotal, discount, total;
  final PaymentMethod paymentMethod;

  /// 'selesai' | 'batal'
  final String status;
  final String? note;
  final String createdAt;
  final int lineCount; // hasil join (tampilan daftar)
  final int profit; // total - harga pokok - diskon (hasil join)

  bool get isCancelled => status == 'batal';

  factory SaleModel.fromMap(Map<String, Object?> m) => SaleModel(
    id: m['id'] as int?,
    invoiceNo: m['invoice_no'] as String,
    saleDate: m['sale_date'] as String,
    customerName: m['customer_name'] as String?,
    subtotal: m['subtotal'] as int,
    discount: m['discount'] as int,
    total: m['total'] as int,
    paymentMethod: PaymentMethodX.fromDb(m['payment_method'] as String),
    status: (m['status'] as String?) ?? 'selesai',
    note: m['note'] as String?,
    createdAt: m['created_at'] as String,
    lineCount: (m['line_count'] as int?) ?? 0,
    profit: (m['profit'] as num?)?.toInt() ?? 0,
  );
}
