class DatabaseConstants {
  DatabaseConstants._();
  static const dbName = 'toko_makmur.db';
  static const dbVersion = 7;
}

/// Nama tabel — pakai konstanta ini di repository, jangan string mentah.
class Tables {
  Tables._();
  static const users = 'users';
  static const items = 'items';
  static const suppliers = 'suppliers';
  static const purchases = 'purchases';
  static const purchaseDetails = 'purchase_details';
  static const stockMovements = 'stock_movements';
  static const eoqParameters = 'eoq_parameters';
  static const eoqResults = 'eoq_results';
  static const auditLogs = 'audit_log';
  static const sales = 'sales';
  static const saleDetails = 'sale_details';
}
