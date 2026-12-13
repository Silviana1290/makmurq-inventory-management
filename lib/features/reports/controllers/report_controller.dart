enum ReportType { stok, pembelian, penjualan, mutasi, eoq }

class ReportRequest {
  const ReportRequest({
    required this.type,
    required this.label,
    this.fromIso,
    this.toIso,
    this.itemId,
  });
  final ReportType type;
  final String label; // mis. '02/2026'
  final String? fromIso, toIso;
  final int? itemId;
}
