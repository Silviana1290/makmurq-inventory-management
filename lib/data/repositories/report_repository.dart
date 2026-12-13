import 'package:sqflite/sqflite.dart';

import '../../core/constants/database_constants.dart';

class DashboardSummary {
  const DashboardSummary({
    required this.totalStock,
    required this.itemCount,
    required this.lowStockCount,
    required this.lowStockItems,
    required this.purchasePerNote,
    required this.recentPurchases,
    required this.totalPurchaseValue,
    required this.supplierCount,
    required this.purchaseCount,
    required this.saleCount,
    this.reorderAlerts = const [],
    this.stockCoverage = const [],
    this.lastStockAddedAt,
  });

  final int totalStock;
  final int itemCount;
  final int lowStockCount;
  final int totalPurchaseValue;
  final int supplierCount, purchaseCount, saleCount;

  final List<Map<String, Object?>> lowStockItems;

  // Data pembelian per nota: invoice_no dan total.
  final List<Map<String, Object?>> purchasePerNote;

  // Data pembelian terbaru: invoice_no, purchase_date, dan total.
  final List<Map<String, Object?>> recentPurchases;

  /// Revisi penguji no. 3: barang yang stoknya sudah mencapai
  /// titik pemesanan ulang (ROP) dari hasil EOQ aktif.
  final List<Map<String, Object?>> reorderAlerts;

  /// Desain antarmuka hal. 2: daftar cakupan stok. Baris berisi name, stock,
  /// unit, dan coverage_days (REAL atau NULL bila belum dapat dihitung).
  final List<Map<String, Object?>> stockCoverage;

  /// Waktu mutasi masuk terbaru, bukan tanggal nota yang mungkin lebih lama.
  final String? lastStockAddedAt;
}

class ReportRepository {
  ReportRepository(this._db);

  final Future<Database> _db;

  /// Mengambil satu nilai integer dari hasil query.
  Future<int> _int(Database db, String sql, [List<Object?>? args]) async {
    return Sqflite.firstIntValue(await db.rawQuery(sql, args)) ?? 0;
  }

  /// Ringkasan data untuk dashboard.
  Future<DashboardSummary> dashboard() async {
    final db = await _db;

    final totalStock = await _int(
      db,
      'SELECT COALESCE(SUM(stock), 0) '
      'FROM ${Tables.items} '
      'WHERE is_active = 1',
    );

    final itemCount = await _int(
      db,
      'SELECT COUNT(*) '
      'FROM ${Tables.items} '
      'WHERE is_active = 1',
    );

    final lowStockItems = await db.rawQuery(
      'SELECT id, name, code, stock, min_stock, unit '
      'FROM ${Tables.items} '
      'WHERE is_active = 1 AND stock <= min_stock '
      'ORDER BY stock ASC '
      'LIMIT 5',
    );

    final lowStockCount = await _int(
      db,
      'SELECT COUNT(*) '
      'FROM ${Tables.items} '
      'WHERE is_active = 1 AND stock <= min_stock',
    );

    final perNote = await db.rawQuery(
      'SELECT invoice_no, total '
      'FROM ${Tables.purchases} '
      'ORDER BY id DESC '
      'LIMIT 7',
    );

    final recent = await db.rawQuery(
      'SELECT invoice_no, purchase_date, total '
      'FROM ${Tables.purchases} '
      'ORDER BY id DESC '
      'LIMIT 3',
    );

    final latestStockRows = await db.rawQuery(
      "SELECT occurred_at FROM ${Tables.stockMovements} "
      "WHERE type = 'masuk' ORDER BY occurred_at DESC, id DESC LIMIT 1",
    );
    final lastStockAddedAt = latestStockRows.isEmpty
        ? null
        : latestStockRows.first['occurred_at'] as String?;

    final totalValue = await _int(
      db,
      'SELECT COALESCE(SUM(total), 0) '
      'FROM ${Tables.purchases}',
    );
    final supplierCount = await _int(db, 'SELECT COUNT(*) FROM ${Tables.suppliers} WHERE is_active = 1');
    final purchaseCount = await _int(db, 'SELECT COUNT(*) FROM ${Tables.purchases}');
    final saleCount = await _int(db, "SELECT COUNT(*) FROM ${Tables.sales} WHERE status != 'batal'");

    // Revisi penguji no. 3: barang di bawah titik pemesanan ulang.
    // reorder_point nullable — NULL (belum ada data lead time terkonfirmasi)
    // tidak boleh dianggap ROP = 0.
    final reorderAlerts = await db.rawQuery(
      'SELECT i.id AS item_id, i.code, i.name, i.unit, i.stock, '
      'r.reorder_point, r.safety_stock, r.q_final, '
      'prm.lead_time_days, prm.service_level, prm.z_value '
      'FROM ${Tables.eoqResults} r '
      'JOIN ${Tables.eoqParameters} prm ON prm.id = r.parameter_id '
      'JOIN ${Tables.items} i ON i.id = r.item_id '
      'WHERE r.is_active = 1 AND r.reorder_point IS NOT NULL '
      'AND i.is_active = 1 AND i.stock <= r.reorder_point '
      'ORDER BY (i.stock - r.reorder_point) ASC',
    );

    // Desain antarmuka hal. 2: daftar cakupan stok.
    // Cakupan = saldo ÷ laju pemakaian harian (d̄ dari parameter hasil EOQ
    // aktif; tanpa hasil EOQ aktif → tidak dihitung, ditampilkan '-').
    final coverage = await db.rawQuery(
      'SELECT i.id AS item_id, i.code, i.name, i.stock, i.unit, '
      'prm.avg_daily_demand, prm.demand AS annual_demand, '
      'CASE WHEN prm.avg_daily_demand IS NOT NULL AND prm.avg_daily_demand > 0 '
      '     THEN CAST(i.stock AS REAL) / prm.avg_daily_demand '
      '     WHEN prm.demand IS NOT NULL AND prm.demand > 0 '
      '     THEN CAST(i.stock AS REAL) / (prm.demand / 365.0) '
      '     ELSE NULL END AS coverage_days '
      'FROM ${Tables.items} i '
      'LEFT JOIN ${Tables.eoqResults} r ON r.item_id = i.id AND r.is_active = 1 '
      'LEFT JOIN ${Tables.eoqParameters} prm ON prm.id = r.parameter_id '
      'WHERE i.is_active = 1 '
      'ORDER BY coverage_days IS NULL, coverage_days ASC',
    );

    return DashboardSummary(
      totalStock: totalStock,
      itemCount: itemCount,
      lowStockCount: lowStockCount,
      lowStockItems: lowStockItems,
      purchasePerNote: perNote,
      recentPurchases: recent,
      totalPurchaseValue: totalValue,
      supplierCount: supplierCount,
      purchaseCount: purchaseCount,
      saleCount: saleCount,
      reorderAlerts: reorderAlerts,
      stockCoverage: coverage,
      lastStockAddedAt: lastStockAddedAt,
    );
  }

  /// Laporan persediaan barang.
  ///
  /// Menampilkan saldo stok, nilai persediaan, dan status stok.
  Future<List<Map<String, Object?>>> inventory() async {
    final db = await _db;

    return db.rawQuery('''
      SELECT
        code,
        name,
        unit,
        stock,
        min_stock,
        purchase_price,
        (stock * purchase_price) AS stock_value,
        CASE
          WHEN stock = 0 THEN 'HABIS'
          WHEN stock <= min_stock THEN 'MENIPIS'
          ELSE 'AMAN'
        END AS status
      FROM ${Tables.items}
      WHERE is_active = 1
      ORDER BY code
      ''');
  }

  /// Laporan pembelian berdasarkan rentang tanggal.
  ///
  /// Format tanggal mengikuti format yang disimpan di database,
  /// misalnya YYYY-MM-DD.
  Future<List<Map<String, Object?>>> purchases(
    String fromIso,
    String toIso,
  ) async {
    final db = await _db;

    return db.rawQuery(
      '''
      SELECT
        p.invoice_no,
        p.purchase_date,
        s.name AS supplier,
        p.payment_method,
        p.subtotal,
        p.shipping_cost,
        p.total
      FROM ${Tables.purchases} p
      JOIN ${Tables.suppliers} s
        ON s.id = p.supplier_id
      WHERE p.purchase_date >= ?
        AND p.purchase_date <= ?
      ORDER BY p.purchase_date
      ''',
      [fromIso, toIso],
    );
  }

  /// Laporan penjualan per baris barang (hanya yang berstatus selesai).
  /// Laba per baris = qty × (harga jual − harga pokok saat transaksi);
  /// belum dikurangi diskon tingkat nota.
  Future<List<Map<String, Object?>>> sales(
    String fromIso,
    String toIso,
  ) async {
    final db = await _db;

    return db.rawQuery(
      '''
      SELECT
        s.invoice_no,
        s.sale_date,
        COALESCE(s.customer_name, 'Umum') AS customer,
        s.payment_method,
        d.item_name AS item,
        d.qty,
        d.unit_price,
        d.line_total AS line_total,
        (d.qty * (d.unit_price - d.cost_price)) AS profit
      FROM ${Tables.sales} s
      JOIN ${Tables.saleDetails} d
        ON d.sale_id = s.id
      WHERE s.status = 'selesai'
        AND s.sale_date >= ?
        AND s.sale_date <= ?
      ORDER BY s.sale_date, s.id, d.id
      ''',
      [fromIso, toIso],
    );
  }

  /// Laporan mutasi stok berdasarkan rentang tanggal.
  Future<List<Map<String, Object?>>> movements(
    String fromIso,
    String toIso,
  ) async {
    final db = await _db;

    return db.rawQuery(
      '''
      SELECT
        m.occurred_at,
        i.code,
        i.name AS item,
        m.type,
        m.qty,
        m.balance_after,
        m.note
      FROM ${Tables.stockMovements} m
      JOIN ${Tables.items} i
        ON i.id = m.item_id
      WHERE m.occurred_at >= ?
        AND m.occurred_at <= ?
      ORDER BY m.occurred_at
      ''',
      [fromIso, toIso],
    );
  }

  /// Laporan hasil perhitungan EOQ.
  ///
  /// Jika itemId diberikan, laporan hanya menampilkan barang tersebut.
  /// Data penghematan belum dihitung karena jumlah pemesanan aktual
  /// perlu ditentukan berdasarkan data transaksi dan periode yang valid.
  Future<List<Map<String, Object?>>> eoq({int? itemId}) async {
    final db = await _db;

    final rows = await db.rawQuery('''
      SELECT
        i.code,
        i.name AS item,
        i.unit,
        i.stock,
        r.q_star,
        r.q_final,
        r.order_frequency,
        r.tic,
        p.demand,
        p.order_cost,
        p.item_cost,
        p.holding_cost,
        p.demand_status,
        p.order_cost_status,
        p.item_cost_status,
        p.holding_rate_status
      FROM ${Tables.eoqResults} r
      JOIN ${Tables.eoqParameters} p
        ON p.id = r.parameter_id
      JOIN ${Tables.items} i
        ON i.id = r.item_id
      WHERE r.is_active = 1
        ${itemId != null ? 'AND r.item_id = ?' : ''}
      ORDER BY i.code
      ''', itemId != null ? [itemId] : null);

    return rows;
  }
}
