import 'package:sqflite/sqflite.dart';

import '../../core/constants/database_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/security/audit_service.dart';
import '../../shared/enums/payment_method.dart';
import '../models/sale_detail_model.dart';
import '../models/sale_model.dart';

/// Ringkasan penjualan (kartu Beranda / daftar).
class SalesSummary {
  const SalesSummary({
    required this.count,
    required this.revenue,
    required this.profit,
    required this.qty,
  });
  final int count, revenue, profit, qty;
}

/// Penjualan = sumber mutasi KELUAR (setara nota pembelian untuk MASUK).
/// Satu transaksi atomik: penjualan + rincian + saldo stok + mutasi + audit.
class SaleRepository {
  SaleRepository(this._db);

  final Future<Database> _db;

  static const _selectSale = '''
    SELECT
      s.*,
      (SELECT COUNT(*) FROM ${Tables.saleDetails} d
        WHERE d.sale_id = s.id) AS line_count,
      (SELECT COALESCE(SUM(d.qty * (d.unit_price - d.cost_price)), 0)
         FROM ${Tables.saleDetails} d WHERE d.sale_id = s.id)
        - s.discount AS profit
    FROM ${Tables.sales} s
  ''';

  Future<List<SaleModel>> getAll({String? fromIso, String? toIso}) async {
    final db = await _db;
    final where = <String>[];
    final args = <Object?>[];
    if (fromIso != null && fromIso.isNotEmpty) {
      where.add('s.sale_date >= ?');
      args.add(fromIso);
    }
    if (toIso != null && toIso.isNotEmpty) {
      where.add('s.sale_date <= ?');
      args.add(toIso);
    }
    final rows = await db.rawQuery(
      '$_selectSale ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} '
      'ORDER BY s.sale_date DESC, s.id DESC',
      args,
    );
    return rows.map(SaleModel.fromMap).toList();
  }

  Future<SaleModel?> getById(int id) async {
    final db = await _db;
    final rows = await db.rawQuery('$_selectSale WHERE s.id = ? LIMIT 1', [id]);
    return rows.isEmpty ? null : SaleModel.fromMap(rows.first);
  }

  Future<List<SaleDetailModel>> getDetails(int saleId) async {
    final db = await _db;
    final rows = await db.query(
      Tables.saleDetails,
      where: 'sale_id = ?',
      whereArgs: [saleId],
      orderBy: 'id ASC',
    );
    return rows.map(SaleDetailModel.fromMap).toList();
  }

  /// Ringkasan penjualan (tidak termasuk yang dibatalkan) pada rentang tanggal.
  Future<SalesSummary> summary({String? fromIso, String? toIso}) async {
    final db = await _db;
    final where = <String>["s.status = 'selesai'"];
    final args = <Object?>[];
    if (fromIso != null) {
      where.add('s.sale_date >= ?');
      args.add(fromIso);
    }
    if (toIso != null) {
      where.add('s.sale_date <= ?');
      args.add(toIso);
    }
    final rows = await db.rawQuery('''
      SELECT
        COUNT(DISTINCT s.id) AS cnt,
        COALESCE(SUM(d.qty * d.unit_price), 0) AS gross,
        COALESCE(SUM(d.qty * (d.unit_price - d.cost_price)), 0) AS gross_profit,
        COALESCE(SUM(d.qty), 0) AS qty
      FROM ${Tables.sales} s
      LEFT JOIN ${Tables.saleDetails} d ON d.sale_id = s.id
      WHERE ${where.join(' AND ')}
    ''', args);
    final discRows = await db.rawQuery(
      'SELECT COALESCE(SUM(s.discount), 0) AS disc FROM ${Tables.sales} s '
      'WHERE ${where.join(' AND ')}',
      args,
    );
    final r = rows.first;
    final disc = (discRows.first['disc'] as num).toInt();
    return SalesSummary(
      count: (r['cnt'] as num).toInt(),
      revenue: (r['gross'] as num).toInt() - disc,
      profit: (r['gross_profit'] as num).toInt() - disc,
      qty: (r['qty'] as num).toInt(),
    );
  }

  /// Menyimpan penjualan secara atomik. Stok kurang → seluruh transaksi
  /// dibatalkan (tidak ada penjualan parsial) dan galat dilempar.
  Future<int> saveAtomic({
    required SaleModel sale,
    required List<SaleDetailModel> details,
    int? userId,
  }) async {
    if (details.isEmpty) {
      throw const ValidationException(
        'Penjualan harus memiliki minimal satu barang.',
      );
    }
    for (final d in details) {
      if (d.qty <= 0) {
        throw const ValidationException('Jumlah harus lebih dari nol.');
      }
      if (d.unitPrice < 0) {
        throw const ValidationException('Harga jual tidak boleh negatif.');
      }
    }
    final subtotal = details.fold<int>(0, (s, d) => s + d.qty * d.unitPrice);
    if (sale.discount < 0 || sale.discount > subtotal) {
      throw const ValidationException(
        'Diskon tidak boleh negatif atau melebihi subtotal.',
      );
    }

    final db = await _db;
    final audit = AuditService(_db);
    final now = sale.createdAt;

    try {
      return await db.transaction<int>((txn) async {
        final invoiceNo = await _nextInvoiceNo(txn);

        final saleId = await txn.insert(Tables.sales, {
          'invoice_no': invoiceNo,
          'sale_date': sale.saleDate,
          'customer_name': (sale.customerName ?? '').trim().isEmpty
              ? null
              : sale.customerName!.trim(),
          'subtotal': subtotal,
          'discount': sale.discount,
          'total': subtotal - sale.discount,
          'payment_method': sale.paymentMethod.db,
          'status': 'selesai',
          'note': sale.note,
          'created_by': userId,
          'created_at': now,
        });

        for (final d in details) {
          final rows = await txn.query(
            Tables.items,
            columns: ['id', 'stock', 'name', 'unit', 'purchase_price'],
            where: 'id = ?',
            whereArgs: [d.itemId],
            limit: 1,
          );
          if (rows.isEmpty) {
            throw const NotFoundException('Barang tidak ditemukan.');
          }
          final item = rows.first;
          final before = (item['stock'] as num).toInt();
          // 'before' sudah memperhitungkan baris sebelumnya untuk barang
          // yang sama, sehingga baris ganda tetap diperiksa dengan benar.
          if (before < d.qty) {
            throw InsufficientStockException(before, d.qty);
          }
          final after = before - d.qty;
          final cost = (item['purchase_price'] as num).toInt();

          await txn.insert(Tables.saleDetails, {
            'sale_id': saleId,
            'item_id': d.itemId,
            'item_name': d.itemName,
            'unit': d.unit,
            'qty': d.qty,
            'unit_price': d.unitPrice,
            'cost_price': cost,
            'line_total': d.qty * d.unitPrice,
          });

          await txn.update(
            Tables.items,
            {'stock': after, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [d.itemId],
          );

          await txn.insert(Tables.stockMovements, {
            'item_id': d.itemId,
            'type': 'keluar',
            'qty': -d.qty,
            'balance_before': before,
            'balance_after': after,
            'ref_type': 'penjualan',
            'ref_id': saleId,
            'note': 'Penjualan $invoiceNo',
            'occurred_at': now,
            'created_by': userId,
          });
        }

        await txn.insert(
          Tables.auditLogs,
          AuditService.row(
            userId: userId,
            action: AuditService.simpanPenjualan,
            objectRef: 'penjualan:$invoiceNo',
            ok: true,
            detail: '${details.length} baris',
          ),
        );
        return saleId;
      });
    } on InsufficientStockException catch (e) {
      await audit.record(
        userId: userId,
        action: AuditService.tolakSaldoNegatif,
        objectRef: 'penjualan',
        ok: false,
        detail: 'Penjualan ditolak: saldo ${e.balance}, diminta ${e.requested}',
      );
      rethrow;
    }
  }

  /// Membatalkan penjualan: status → batal, stok dikembalikan lewat mutasi
  /// PENYESUAIAN (bukan MASUK, supaya tidak dihitung sebagai pembelian).
  /// Mutasi KELUAR aslinya tetap tersimpan sebagai jejak; perhitungan EOQ
  /// mengabaikan penjualan berstatus batal.
  Future<void> cancel(int saleId, {int? userId}) async {
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        Tables.sales,
        where: 'id = ?',
        whereArgs: [saleId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const NotFoundException('Penjualan tidak ditemukan.');
      }
      final sale = rows.first;
      if (sale['status'] == 'batal') {
        throw const ValidationException('Penjualan ini sudah dibatalkan.');
      }
      final invoiceNo = sale['invoice_no'] as String;
      final now = DateTime.now().toIso8601String();

      final details = await txn.query(
        Tables.saleDetails,
        where: 'sale_id = ?',
        whereArgs: [saleId],
      );
      for (final d in details) {
        final itemId = d['item_id'] as int;
        final qty = d['qty'] as int;
        final itemRows = await txn.query(
          Tables.items,
          columns: ['stock'],
          where: 'id = ?',
          whereArgs: [itemId],
          limit: 1,
        );
        if (itemRows.isEmpty) continue;
        final before = (itemRows.first['stock'] as num).toInt();
        final after = before + qty;
        await txn.update(
          Tables.items,
          {'stock': after, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [itemId],
        );
        await txn.insert(Tables.stockMovements, {
          'item_id': itemId,
          'type': 'penyesuaian',
          'qty': qty,
          'balance_before': before,
          'balance_after': after,
          'ref_type': 'penjualan',
          'ref_id': saleId,
          'note': 'Pembatalan $invoiceNo',
          'occurred_at': now,
          'created_by': userId,
        });
      }
      await txn.update(
        Tables.sales,
        {'status': 'batal', 'cancelled_at': now},
        where: 'id = ?',
        whereArgs: [saleId],
      );
      await txn.insert(
        Tables.auditLogs,
        AuditService.row(
          userId: userId,
          action: AuditService.batalPenjualan,
          objectRef: 'penjualan:$invoiceNo',
          ok: true,
          detail: '${details.length} baris dikembalikan ke stok',
        ),
      );
    });
  }

  Future<String> _nextInvoiceNo(Transaction txn) async {
    final count =
        Sqflite.firstIntValue(
          await txn.rawQuery('SELECT COUNT(*) FROM ${Tables.sales}'),
        ) ??
        0;
    return 'JUAL-${(count + 1).toString().padLeft(3, '0')}';
  }
}
