import 'package:sqflite/sqflite.dart';

import '../../core/security/audit_service.dart';

import '../models/eoq_parameter_model.dart';
import '../models/eoq_result_model.dart';
import '../../core/constants/database_constants.dart';
import '../../features/eoq/services/replenishment_service.dart';

class EoqSuggestions {
  const EoqSuggestions({
    required this.demand,
    required this.orderCost,
    this.actualQtyPerOrder,
    this.demandStats,
  });

  /// D dikembalikan sebagai DESIMAL penuh (mis. dari arus stok), mengikuti
  /// penyimpanan REAL pada eoq_parameters; UI menampilkan/unit-only dibulatkan.
  final double demand;
  final int orderCost;
  final double? actualQtyPerOrder;

  /// Statistik fluktuasi permintaan (revisi penguji no. 2):
  /// rata-rata harian, simpangan baku, rata-rata bergerak 3 bulan,
  /// dan daftar periode yang menyimpang (kandidat periode ramai).
  final DemandStats? demandStats;

  double get stdDevDaily => demandStats?.stdDevDaily ?? 0;
  double get dailyMean => demandStats?.dailyMean ?? 0;
}

class EoqRepository {
  EoqRepository(this._db);

  final Future<Database> _db;

  /// Saran parameter dari data transaksi dalam periode tertentu.
  ///
  /// D = total permintaan (mutasi keluar) — revisi penguji: penjualan
  /// dipisahkan dari pembelian; bila belum ada mutasi keluar, fallback
  /// ke estimasi kebutuhan (stok awal + pembelian - stok akhir).
  /// S = rata-rata biaya pengiriman per nota pembelian.
  /// Q aktual = total barang masuk / jumlah nota pembelian.
  Future<EoqSuggestions> suggest(int itemId, {int days = 365}) async {
    final db = await _db;

    final since = DateTime.now()
        .subtract(Duration(days: days))
        .toIso8601String();

    Future<int> queryInt(String sql, List<Object?> args) async {
      return Sqflite.firstIntValue(await db.rawQuery(sql, args)) ?? 0;
    }

    // Revisi penguji no. 2: permintaan dari mutasi keluar (penjualan),
    // bukan pembelian. Jika belum ada penjualan tercatat, gunakan
    // estimasi kebutuhan = total masuk - kenaikan stok.
    final soldRows = await db.rawQuery(
      'SELECT occurred_at, qty '
          'FROM ${Tables.stockMovements} '
          'WHERE item_id = ? AND type = ? AND occurred_at >= ? '
      // Penjualan yang dibatalkan bukan permintaan nyata.
          "AND NOT (ref_type = 'penjualan' AND ref_id IN "
          "(SELECT id FROM ${Tables.sales} WHERE status = 'batal')) "
          'ORDER BY occurred_at',
      [itemId, 'keluar', since],
    );
    final sold = soldRows.fold<int>(0, (a, r) => a + (r['qty'] as int).abs());
    final double demand = sold > 0
        ? sold.toDouble()
        : (await queryInt(
      'SELECT COALESCE(SUM(qty), 0) '
          'FROM ${Tables.stockMovements} '
          'WHERE item_id = ? AND type = ? AND occurred_at >= ?',
      [itemId, 'masuk', since],
    )).toDouble();

    // Statistik fluktuasi penjualan harian (revisi penguji no. 2).
    DemandStats? stats;
    if (soldRows.isNotEmpty) {
      stats = DemandStats.fromDaily(
        soldRows.map(
              (r) => MapEntry(
            DateTime.tryParse(r['occurred_at'] as String) ?? DateTime.now(),
            (r['qty'] as int).abs(),
          ),
        ),
        // Hari tanpa penjualan dihitung 0 agar d̄ dan σ_d tidak bias.
        from: DateTime.tryParse(soldRows.first['occurred_at'] as String),
        to: DateTime.now(),
      );
    }

    final notaCount = await queryInt(
      'SELECT COUNT(*) '
          'FROM ${Tables.purchases} '
          'WHERE purchase_date >= ?',
      [since],
    );

    final shipTotal = await queryInt(
      'SELECT COALESCE(SUM(shipping_cost), 0) '
          'FROM ${Tables.purchases} '
          'WHERE purchase_date >= ?',
      [since],
    );

    // Q aktual = rata-rata jumlah BARANG INI per nota pembelian yang memuatnya
    // (bukan permintaan dibagi seluruh nota semua barang).
    final itemPurchase = await db.rawQuery(
      'SELECT COUNT(DISTINCT d.purchase_id) AS notas, '
          'COALESCE(SUM(d.qty), 0) AS qty '
          'FROM ${Tables.purchaseDetails} d '
          'JOIN ${Tables.purchases} p ON p.id = d.purchase_id '
          'WHERE d.item_id = ? AND p.purchase_date >= ?',
      [itemId, since],
    );
    final itemNotas = (itemPurchase.first['notas'] as int?) ?? 0;
    final itemQty = (itemPurchase.first['qty'] as num?)?.toDouble() ?? 0;

    return EoqSuggestions(
      demand: demand,
      orderCost: notaCount == 0 ? 0 : (shipTotal / notaCount).round(),
      actualQtyPerOrder: itemNotas == 0 ? null : itemQty / itemNotas,
      demandStats: stats,
    );
  }

  /// Histori penjualan bulanan yang dipakai sebuah versi EOQ, direkonstruksi
  /// dari mutasi stok keluar pada jendela [days] hari sampai [until]
  /// (waktu versi disimpan). Dipakai agar versi lama bisa menampilkan
  /// Rencana Bulanan Musiman yang sama dengan versi baru.
  Future<List<DemandPeriod>> monthlyDemandAt(
      int itemId, {
        required String until,
        int days = 365,
      }) async {
    final db = await _db;
    final end = DateTime.tryParse(until) ?? DateTime.now();
    final since = end.subtract(Duration(days: days)).toIso8601String();

    final rows = await db.rawQuery(
      'SELECT occurred_at, qty '
          'FROM ${Tables.stockMovements} '
          'WHERE item_id = ? AND type = ? AND occurred_at >= ? AND occurred_at <= ? '
          "AND NOT (ref_type = 'penjualan' AND ref_id IN "
          "(SELECT id FROM ${Tables.sales} WHERE status = 'batal')) "
          'ORDER BY occurred_at',
      [itemId, 'keluar', since, end.toIso8601String()],
    );
    if (rows.isEmpty) return const [];

    return DemandStats.fromDaily(
      rows.map(
            (r) => MapEntry(
          DateTime.tryParse(r['occurred_at'] as String) ?? end,
          (r['qty'] as int).abs(),
        ),
      ),
      from: DateTime.tryParse(rows.first['occurred_at'] as String),
      to: end,
    ).periods;
  }

  /// Mengambil riwayat perhitungan EOQ untuk suatu barang.
  Future<List<EoqResultModel>> getHistory(int itemId) async {
    final db = await _db;

    final rows = await db.query(
      Tables.eoqResults,
      where: 'item_id = ?',
      whereArgs: [itemId],
      orderBy: 'version DESC',
    );

    return rows.map(EoqResultModel.fromMap).toList();
  }

  Future<EoqResultModel?> getResultById(int id) async {
    final db = await _db;
    final rows = await db.query(Tables.eoqResults, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : EoqResultModel.fromMap(rows.first);
  }

  Future<EoqParameterModel?> getParameterById(int id) async {
    final db = await _db;
    final rows = await db.query(Tables.eoqParameters, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : EoqParameterModel.fromMap(rows.first);
  }

  /// Mengambil hasil EOQ yang sedang aktif untuk suatu barang.
  Future<EoqResultModel?> getActiveResult(int itemId) async {
    final db = await _db;

    final rows = await db.query(
      Tables.eoqResults,
      where: 'item_id = ? AND is_active = 1',
      whereArgs: [itemId],
      limit: 1,
    );

    return rows.isEmpty ? null : EoqResultModel.fromMap(rows.first);
  }

  /// Menyimpan parameter dan hasil EOQ sebagai versi baru.
  ///
  /// Hasil sebelumnya dinonaktifkan, bukan dihapus,
  /// sehingga riwayat perhitungan tetap tersimpan.
  Future<int> saveVersion({
    required EoqParameterModel parameter,
    required EoqResultModel result,
  }) async {
    final db = await _db;

    return db.transaction((txn) async {
      final paramMap = parameter.toMap();
      // Audit dalam transaksi yang sama: perhitungan yang tersimpan
      // selalu punya jejak; yang gagal tidak meninggalkan jejak palsu.
      // Tidak ada PIN/kunci yang dicatat (subbab 3.10).
      final paramId = await txn.insert(Tables.eoqParameters, paramMap);

      final last = await txn.rawQuery(
        'SELECT MAX(version) AS v '
            'FROM ${Tables.eoqResults} '
            'WHERE item_id = ?',
        [parameter.itemId],
      );

      final version = ((last.first['v'] as int?) ?? 0) + 1;

      await txn.update(
        Tables.eoqResults,
        {'is_active': 0},
        where: 'item_id = ?',
        whereArgs: [parameter.itemId],
      );

      final finalResult = {
        ...result.toMap(),
        'parameter_id': paramId,
        'version': version,
        'is_active': 1,
        'saved_at': DateTime.now().toIso8601String(),
      };
      final resId = await txn.insert(Tables.eoqResults, finalResult);
      await txn.insert(
        Tables.auditLogs,
        AuditService.row(
          userId: parameter.createdBy,
          action: AuditService.hitungEoq,
          objectRef: 'item:${parameter.itemId} #v$version',
          ok: true,
          detail:
          'Q*=${result.qStar.toStringAsFixed(2)}; Q=${result.qFinal}; '
              'SS/ROP=${result.reorderPoint ?? "NULL (input belum dikonfirmasi)"}',
        ),
      );
      return resId;
    });
  }

  /// Daftar barang yang stoknya sudah mencapai / di bawah titik
  /// pemesanan ulang (ROP) dari hasil EOQ aktif — revisi penguji no. 3.
  /// reorder_point adalah kolom nullable: hasil lama (v1/v2 tanpa data
  /// lead time) tersimpan NULL dan TIDAK dianggap ROP = 0.
  /// Baris berisi: item_id, code, name, unit, stock, reorder_point,
  /// safety_stock, q_final, lead_time_days (dari parameter).
  Future<List<Map<String, Object?>>> getReorderAlerts() async {
    final db = await _db;
    return db.rawQuery(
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
  }
}
