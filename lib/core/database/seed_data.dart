import 'package:sqflite/sqflite.dart';

import '../../features/eoq/services/eoq_calculator.dart';
import '../../features/eoq/services/replenishment_service.dart';
import '../constants/database_constants.dart';
import '../security/audit_service.dart';

class SeedData {
  SeedData._();

  /// Lima barang faktual Bab IV. Harga mengikuti dokumen desain —
  /// verifikasi ulang dengan Bab IV sebelum sidang.
  /// Stok master 0; stok contoh dibentuk oleh seedDemoTransactionsIfEmpty
  /// lewat nota pembelian & penjualan contoh (transaksi atomik + mutasi).
  ///
  /// DATA AWAL SUDAH TERISI saat aplikasi pertama dibuka (use case
  /// "data awal saat masuk sudah terisi, nanti bisa disesuaikan"):
  ///  - harga jual awal = harga beli + margin 15% dibulatkan ke Rp500,
  ///    bisa diubah kapan saja lewat Edit Barang;
  ///  - stok minimum 2 sesuai kebiasaan toko;
  ///  - tiga pemasok faktual Tabel 4.6 laporan sudah terdaftar sehingga
  ///    form pembelian/OCR tinggal memilih, dan tetap bisa disunting.
  static const List<Map<String, Object?>> _factualItems = [
    {
      'code': 'K001',
      'name': 'Kurma Libya Madu 5 kg',
      'category': 'kurma',
      'unit': 'dus',
      'purchase_price': 210000,
      'sale_price': 241500,
      'min_stock': 2,
    },
    {
      'code': 'K002',
      'name': 'Kurma Tunisia Premium 5 kg',
      'category': 'kurma',
      'unit': 'dus',
      'purchase_price': 335000,
      'sale_price': 385500,
      'min_stock': 2,
    },
    {
      'code': 'K003',
      'name': 'Kurma Mesir Rohab 10 kg',
      'category': 'kurma',
      'unit': 'dus',
      'purchase_price': 292000,
      'sale_price': 336000,
      'min_stock': 2,
    },
    {
      'code': 'C001',
      'name': 'Coklat Kit-Kat 5 kg',
      'category': 'coklat',
      'unit': 'dus',
      'purchase_price': 276000,
      'sale_price': 317500,
      'min_stock': 2,
    },
    {
      'code': 'A001',
      'name': 'Air Zam-Zam 5 Liter',
      'category': 'air',
      'unit': 'galon',
      'purchase_price': 30000,
      'sale_price': 34500,
      'min_stock': 2,
    },
  ];

  /// Tiga pemasok faktual (Tabel 4.6 laporan: SUP001–SUP003).
  static const List<Map<String, Object?>> _factualSuppliers = [
    {
      'name': 'PT Jazirah Jaya Abadi',
      'usual_item_codes': 'K001, K002, K003',
    },
    {
      'name': 'CV Barokah Abadi',
      'usual_item_codes': 'C001',
    },
    {
      'name': 'UD Sumber Rezeki',
      'usual_item_codes': 'K001, K002, K003, C001, A001',
    },
  ];

  /// Margin harga jual awal (bisa disesuaikan lewat Edit Barang).
  static int defaultSalePrice(int purchasePrice) =>
      ((purchasePrice * 1.15) / 500).round() * 500;

  static Future<void> seedItemsIfEmpty(Database db) async {
    final count =
        Sqflite.firstIntValue(
          await db.query(Tables.items, columns: ['COUNT(*)']),
        ) ??
        0;
    if (count > 0) return;

    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final item in _factualItems) {
      batch.insert(Tables.items, {
        ...item,
        'stock': 0,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<void> seedSuppliersIfEmpty(Database db) async {
    final count =
        Sqflite.firstIntValue(
          await db.query(Tables.suppliers, columns: ['COUNT(*)']),
        ) ??
        0;
    if (count > 0) return;

    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final supplier in _factualSuppliers) {
      batch.insert(Tables.suppliers, {
        ...supplier,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });
    }
    await batch.commit(noResult: true);
  }

  // ---------------------------------------------------------------------
  // DATA CONTOH TRANSAKSI (opsional, hanya terisi bila database masih kosong)
  // ---------------------------------------------------------------------
  // Semua nota, mutasi, dan hasil EOQ dibuat dalam SATU transaksi database
  // dengan alur yang sama seperti PurchaseRepository/SaleRepository:
  // saldo stok, mutasi masuk/keluar, dan audit log saling terhubung.
  // Seluruh parameter EOQ ditandai 'simulasi' agar tidak tercampur dengan
  // data faktual Bab IV. Aman dihapus: jalankan Reset data / hapus database.

  static const List<_DemoPurchase> _demoPurchases = [
    _DemoPurchase(120, 'Jazirah', {'K001': 12, 'K002': 10, 'K003': 8}, 150000),
    _DemoPurchase(110, 'Barokah', {'C001': 10}, 100000),
    _DemoPurchase(100, 'Sumber', {'A001': 40}, 80000),
    _DemoPurchase(45, 'Jazirah', {'K001': 14, 'K003': 6}, 120000, kredit: true),
    _DemoPurchase(30, 'Sumber', {'C001': 6, 'A001': 30}, 90000),
  ];

  static const List<_DemoSale> _demoSales = [
    _DemoSale(95, 'K001', 2),
    _DemoSale(88, 'K002', 1),
    _DemoSale(80, 'K001', 1),
    _DemoSale(74, 'C001', 2),
    _DemoSale(70, 'A001', 6),
    _DemoSale(66, 'K001', 3),
    _DemoSale(62, 'K003', 1),
    _DemoSale(58, 'A001', 5),
    _DemoSale(52, 'K001', 2),
    _DemoSale(50, 'K002', 2),
    _DemoSale(47, 'C001', 1),
    _DemoSale(40, 'K001', 2),
    _DemoSale(38, 'A001', 6),
    _DemoSale(35, 'K003', 2),
    _DemoSale(33, 'K001', 1),
    _DemoSale(28, 'C001', 2),
    _DemoSale(26, 'A001', 8),
    _DemoSale(24, 'K002', 1),
    _DemoSale(20, 'K001', 2),
    _DemoSale(18, 'K003', 1),
    _DemoSale(16, 'C001', 2),
    _DemoSale(14, 'A001', 7),
    _DemoSale(12, 'K001', 2),
    _DemoSale(9, 'K002', 1),
    _DemoSale(7, 'C001', 1),
    _DemoSale(6, 'K001', 2),
    _DemoSale(4, 'A001', 6),
    _DemoSale(3, 'K003', 1),
    _DemoSale(2, 'K001', 1),
  ];

  /// Rencana hasil EOQ: kode barang -> daftar versi (terlama lebih dulu,
  /// versi terakhir menjadi aktif). Versi lama memakai i berbeda sehingga
  /// riwayat perhitungan terlihat berubah antarversi.
  static const List<_DemoEoq> _demoEoq = [
    _DemoEoq('K001', [_DemoEoqVersion(60, 0.25), _DemoEoqVersion(5, 0.20)]),
    _DemoEoq('K003', [_DemoEoqVersion(5, 0.20)]),
    _DemoEoq('C001', [_DemoEoqVersion(5, 0.20)]),
    _DemoEoq('A001', [_DemoEoqVersion(60, 0.25), _DemoEoqVersion(5, 0.20)]),
  ];

  static const int _demoOrderShipping = 108000;
  static const int _demoOrderCommunication = 5000;
  static const int _demoOrderHandling = 15000;
  static const int _demoOrderAdmin = 7000;
  static const int _demoLeadTimeDays = 7;
  static const int _demoServiceLevel = 95;

  static DateTime _demoAt(int daysAgo, int hour) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - daysAgo, hour, 0);
  }

  static Future<int> _count(DatabaseExecutor db, String table) async =>
      Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;

  static Future<void> seedDemoTransactionsIfEmpty(Database db) async {
    // Hanya untuk database yang benar-benar masih bersih.
    final totalStock =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COALESCE(SUM(stock), 0) FROM ${Tables.items}'),
        ) ??
        0;
    if (await _count(db, Tables.items) == 0 ||
        totalStock != 0 ||
        await _count(db, Tables.purchases) > 0 ||
        await _count(db, Tables.sales) > 0 ||
        await _count(db, Tables.stockMovements) > 0 ||
        await _count(db, Tables.eoqResults) > 0) {
      return;
    }

    await db.transaction((txn) async {
      // Peta kode -> barang dan nama pemasok -> id.
      final items = <String, Map<String, Object?>>{};
      for (final r in await txn.query(Tables.items)) {
        items[r['code'] as String] = r;
      }
      final suppliers = <String, int>{};
      for (final r in await txn.query(Tables.suppliers)) {
        suppliers[r['name'] as String] = (r['id'] as num).toInt();
      }
      int supplierId(String key) => suppliers.entries
          .firstWhere((e) => e.key.contains(key))
          .value;

      // Urutkan seluruh transaksi secara kronologis agar saldo stok
      // tidak pernah negatif dan mutasi berurutan.
      final events = <_DemoEvent>[
        for (final p in _demoPurchases)
          _DemoEvent(_demoAt(p.daysAgo, 10), purchase: p),
        for (final s in _demoSales) _DemoEvent(_demoAt(s.daysAgo, 14), sale: s),
      ]..sort((a, b) => a.at.compareTo(b.at));

      final soldByCode = <String, List<MapEntry<DateTime, int>>>{};
      var notaNo = 0;
      var jualNo = 0;

      for (final e in events) {
        final at = e.at;
        final iso = at.toIso8601String();
        final dateIso = DateTime(at.year, at.month, at.day).toIso8601String();

        final p = e.purchase;
        if (p != null) {
          notaNo++;
          final invoiceNo = 'NOTA-${notaNo.toString().padLeft(3, '0')}';
          var subtotal = 0;
          for (final entry in p.lines.entries) {
            subtotal += entry.value * (items[entry.key]!['purchase_price'] as num).toInt();
          }
          final purchaseId = await txn.insert(Tables.purchases, {
            'invoice_no': invoiceNo,
            'supplier_id': supplierId(p.supplierKey),
            'purchase_date': dateIso,
            'subtotal': subtotal,
            'shipping_cost': p.shipping,
            'total': subtotal + p.shipping,
            'payment_method': p.kredit ? 'kredit' : 'tunai',
            'note': 'Data contoh',
            'created_at': iso,
          });
          for (final entry in p.lines.entries) {
            final item = items[entry.key]!;
            final itemId = (item['id'] as num).toInt();
            final price = (item['purchase_price'] as num).toInt();
            final stockRow = await txn.query(
              Tables.items,
              columns: ['stock'],
              where: 'id = ?',
              whereArgs: [itemId],
            );
            final before = (stockRow.first['stock'] as num).toInt();
            final after = before + entry.value;
            await txn.insert(Tables.purchaseDetails, {
              'purchase_id': purchaseId,
              'item_id': itemId,
              'item_name': item['name'],
              'unit': item['unit'],
              'qty': entry.value,
              'unit_price': price,
              'line_total': entry.value * price,
            });
            await txn.update(
              Tables.items,
              {'stock': after, 'updated_at': iso},
              where: 'id = ?',
              whereArgs: [itemId],
            );
            await txn.insert(Tables.stockMovements, {
              'item_id': itemId,
              'type': 'masuk',
              'qty': entry.value,
              'balance_before': before,
              'balance_after': after,
              'ref_type': 'pembelian',
              'ref_id': purchaseId,
              'note': 'Nota $invoiceNo',
              'occurred_at': iso,
              'created_by': null,
            });
          }
          await txn.insert(
            Tables.auditLogs,
            AuditService.row(
              at: at,
              action: AuditService.simpanNota,
              objectRef: 'nota:$invoiceNo',
              detail: '${p.lines.length} baris (data contoh)',
            ),
          );
        }

        final s = e.sale;
        if (s != null) {
          final item = items[s.code]!;
          final itemId = (item['id'] as num).toInt();
          final stockRow = await txn.query(
            Tables.items,
            columns: ['stock'],
            where: 'id = ?',
            whereArgs: [itemId],
          );
          final before = (stockRow.first['stock'] as num).toInt();
          if (before < s.qty) continue; // pengaman: tidak pernah stok negatif
          final after = before - s.qty;
          final price = (item['sale_price'] as num).toInt();
          final cost = (item['purchase_price'] as num).toInt();
          jualNo++;
          final invoiceNo = 'JUAL-${jualNo.toString().padLeft(3, '0')}';
          final saleId = await txn.insert(Tables.sales, {
            'invoice_no': invoiceNo,
            'sale_date': dateIso,
            'customer_name': null,
            'subtotal': s.qty * price,
            'discount': 0,
            'total': s.qty * price,
            'payment_method': 'tunai',
            'status': 'selesai',
            'note': 'Data contoh',
            'created_by': null,
            'created_at': iso,
          });
          await txn.insert(Tables.saleDetails, {
            'sale_id': saleId,
            'item_id': itemId,
            'item_name': item['name'],
            'unit': item['unit'],
            'qty': s.qty,
            'unit_price': price,
            'cost_price': cost,
            'line_total': s.qty * price,
          });
          await txn.update(
            Tables.items,
            {'stock': after, 'updated_at': iso},
            where: 'id = ?',
            whereArgs: [itemId],
          );
          await txn.insert(Tables.stockMovements, {
            'item_id': itemId,
            'type': 'keluar',
            'qty': -s.qty,
            'balance_before': before,
            'balance_after': after,
            'ref_type': 'penjualan',
            'ref_id': saleId,
            'note': 'Penjualan $invoiceNo',
            'occurred_at': iso,
            'created_by': null,
          });
          await txn.insert(
            Tables.auditLogs,
            AuditService.row(
              at: at,
              action: AuditService.simpanPenjualan,
              objectRef: 'penjualan:$invoiceNo',
              detail: '1 baris (data contoh)',
            ),
          );
          soldByCode
              .putIfAbsent(s.code, () => [])
              .add(MapEntry(at, s.qty));
        }
      }

      // Hasil perhitungan EOQ (Persamaan 2.1-2.6) dari penjualan di atas.
      final orderCost = _demoOrderShipping +
          _demoOrderCommunication +
          _demoOrderHandling +
          _demoOrderAdmin;
      for (final plan in _demoEoq) {
        final sold = soldByCode[plan.code];
        final item = items[plan.code];
        if (sold == null || sold.isEmpty || item == null) continue;
        final itemId = (item['id'] as num).toInt();
        final cost = (item['purchase_price'] as num).toInt();
        final demand = sold.fold<int>(0, (a, m) => a + m.value).toDouble();
        final stats = DemandStats.fromDaily(
          sold,
          from: sold.first.key,
          to: DateTime.now(),
        );
        final reorder = ReplenishmentService.compute(
          dailyMean: stats.dailyMean,
          demandStddev: stats.demandStddev,
          leadTimeDays: _demoLeadTimeDays,
          serviceLevel: _demoServiceLevel,
        );

        for (var i = 0; i < plan.versions.length; i++) {
          final v = plan.versions[i];
          final isLast = i == plan.versions.length - 1;
          final savedAt = _demoAt(v.daysAgo, 16).toIso8601String();
          final result = EoqCalculator.calculate(
            EoqInput(
              demand: demand,
              orderCost: orderCost.toDouble(),
              itemCost: cost.toDouble(),
              holdingRate: v.holdingRate,
            ),
          );
          final paramId = await txn.insert(Tables.eoqParameters, {
            'item_id': itemId,
            'period': '${DateTime.now().year}',
            'demand': demand,
            'order_cost': orderCost,
            'item_cost': cost,
            'holding_rate': v.holdingRate,
            'holding_cost': (cost * v.holdingRate).round(),
            'demand_status': 'simulasi',
            'order_cost_status': 'simulasi',
            'item_cost_status': 'faktual',
            'holding_rate_status': 'simulasi',
            'lead_time_days': _demoLeadTimeDays,
            'avg_daily_demand': stats.dailyMean,
            'demand_stddev': stats.demandStddev,
            'service_level': _demoServiceLevel,
            'z_value': ReplenishmentService.zFor(_demoServiceLevel),
            'cost_shipping': _demoOrderShipping,
            'cost_communication': _demoOrderCommunication,
            'cost_handling': _demoOrderHandling,
            'cost_admin': _demoOrderAdmin,
            'cost_other': 0,
            'cost_note': 'Data contoh (simulasi)',
            'note': 'Data contoh; D dari penjualan contoh.',
            'created_by': null,
            'created_at': savedAt,
          });
          await txn.insert(Tables.eoqResults, {
            'parameter_id': paramId,
            'item_id': itemId,
            'version': i + 1,
            'q_star': result.qStar,
            'q_final': result.qFinal,
            'order_frequency': result.frequencyPerYear,
            'interval_days': result.intervalDays,
            'tic': result.totalCostWithPurchase.round(),
            'safety_stock': reorder?.safetyStock,
            'reorder_point': reorder?.reorderPoint,
            'status': 'simulasi',
            'is_active': isLast ? 1 : 0,
            'saved_at': savedAt,
          });
          await txn.insert(
            Tables.auditLogs,
            AuditService.row(
              at: _demoAt(v.daysAgo, 16),
              action: AuditService.hitungEoq,
              objectRef: 'item:$itemId #v${i + 1}',
              detail:
                  'Q*=${result.qStar.toStringAsFixed(2)}; Q=${result.qFinal}; '
                  'SS/ROP=${reorder?.reorderPoint ?? "NULL"} (data contoh)',
            ),
          );
        }
      }
    });
  }
}

class _DemoPurchase {
  const _DemoPurchase(
    this.daysAgo,
    this.supplierKey,
    this.lines,
    this.shipping, {
    this.kredit = false,
  });
  final int daysAgo;
  final String supplierKey;
  final Map<String, int> lines;
  final int shipping;
  final bool kredit;
}

class _DemoSale {
  const _DemoSale(this.daysAgo, this.code, this.qty);
  final int daysAgo;
  final String code;
  final int qty;
}

class _DemoEoqVersion {
  const _DemoEoqVersion(this.daysAgo, this.holdingRate);
  final int daysAgo;
  final double holdingRate;
}

class _DemoEoq {
  const _DemoEoq(this.code, this.versions);
  final String code;
  final List<_DemoEoqVersion> versions;
}

class _DemoEvent {
  _DemoEvent(this.at, {this.purchase, this.sale});
  final DateTime at;
  final _DemoPurchase? purchase;
  final _DemoSale? sale;
}
