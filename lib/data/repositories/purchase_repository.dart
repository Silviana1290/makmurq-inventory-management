import 'package:sqflite/sqflite.dart';

import '../../core/security/audit_service.dart';

import '../../shared/enums/payment_method.dart';
import '../models/purchase_detail_model.dart';
import '../models/purchase_model.dart';
import '../../core/constants/database_constants.dart';

class PurchaseRepository {
  PurchaseRepository(this._db);

  final Future<Database> _db;

  /// Mengambil seluruh data pembelian.
  Future<List<PurchaseModel>> getAll({String? fromIso, String? toIso}) async {
    final db = await _db;

    final conditions = <String>[];
    final args = <Object?>[];

    if (fromIso != null && fromIso.isNotEmpty) {
      conditions.add('p.purchase_date >= ?');
      args.add(fromIso);
    }

    if (toIso != null && toIso.isNotEmpty) {
      conditions.add('p.purchase_date <= ?');
      args.add(toIso);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        p.*,
        s.name AS supplier_name,
        (SELECT COUNT(*) FROM ${Tables.purchaseDetails} pd
          WHERE pd.purchase_id = p.id) AS line_count
      FROM ${Tables.purchases} p
      LEFT JOIN ${Tables.suppliers} s
        ON s.id = p.supplier_id
      $whereClause
      ORDER BY p.purchase_date DESC, p.id DESC
      ''', args);

    return rows.map((row) => PurchaseModel.fromMap(row)).toList();
  }

  /// Mengambil satu pembelian berdasarkan ID.
  Future<PurchaseModel?> getById(int id) async {
    final db = await _db;

    final rows = await db.rawQuery(
      '''
      SELECT
        p.*,
        s.name AS supplier_name,
        (SELECT COUNT(*) FROM ${Tables.purchaseDetails} pd
          WHERE pd.purchase_id = p.id) AS line_count
      FROM ${Tables.purchases} p
      LEFT JOIN ${Tables.suppliers} s
        ON s.id = p.supplier_id
      WHERE p.id = ?
      LIMIT 1
      ''',
      [id],
    );

    if (rows.isEmpty) {
      return null;
    }

    return PurchaseModel.fromMap(rows.first);
  }

  /// Mengambil detail barang dari suatu pembelian.
  Future<List<PurchaseDetailModel>> getDetails(int purchaseId) async {
    final db = await _db;

    final rows = await db.query(
      Tables.purchaseDetails,
      where: 'purchase_id = ?',
      whereArgs: [purchaseId],
      orderBy: 'id ASC',
    );

    return rows.map((row) => PurchaseDetailModel.fromMap(row)).toList();
  }

  /// Menyimpan transaksi pembelian beserta detail dan mutasi stok.
  ///
  /// Semua operasi dijalankan dalam satu transaksi database.
  /// Jika salah satu operasi gagal, perubahan dibatalkan.
  Future<int> saveAtomic({
    required PurchaseModel purchase,
    required List<PurchaseDetailModel> details,
    int? userId,
  }) async {
    if (details.isEmpty) {
      throw ArgumentError('Pembelian harus memiliki minimal satu barang.');
    }

    final db = await _db;

    return db.transaction<int>((txn) async {
      final subtotal = details.fold<int>(
        0,
        (sum, detail) => sum + detail.lineTotal,
      );

      final invoiceNo = await _nextInvoiceNo(txn);

      final purchaseId = await txn.insert(Tables.purchases, {
        'invoice_no': invoiceNo,
        'supplier_id': purchase.supplierId,
        'purchase_date': purchase.purchaseDate,
        'subtotal': subtotal,
        'shipping_cost': purchase.shippingCost,
        'total': subtotal + purchase.shippingCost,
        'payment_method': purchase.paymentMethod.db,
        'note': purchase.note,
        'created_at': purchase.createdAt,
      });

      for (final detail in details) {
        final itemRows = await txn.query(
          Tables.items,
          columns: ['id', 'stock', 'name', 'unit'],
          where: 'id = ?',
          whereArgs: [detail.itemId],
          limit: 1,
        );

        if (itemRows.isEmpty) {
          throw StateError(
            'Barang dengan ID ${detail.itemId} tidak ditemukan.',
          );
        }

        final item = itemRows.first;
        final before = (item['stock'] as num?)?.toInt() ?? 0;
        final after = before + detail.qty;
        final lineTotal = detail.qty * detail.unitPrice;

        await txn.insert(Tables.purchaseDetails, {
          'purchase_id': purchaseId,
          'item_id': detail.itemId,
          'item_name': detail.itemName,
          'unit': detail.unit,
          'qty': detail.qty,
          'unit_price': detail.unitPrice,
          'line_total': lineTotal,
        });

        await txn.update(
          Tables.items,
          {'stock': after, 'updated_at': purchase.createdAt},
          where: 'id = ?',
          whereArgs: [detail.itemId],
        );

        await txn.insert(Tables.stockMovements, {
          'item_id': detail.itemId,
          'type': 'masuk',
          'qty': detail.qty,
          'balance_before': before,
          'balance_after': after,
          'ref_type': 'pembelian',
          'ref_id': purchaseId,
          'note': 'Nota $invoiceNo',
          'occurred_at': purchase.createdAt,
          'created_by': userId,
        });
      }

      await txn.insert(
        Tables.auditLogs,
        AuditService.row(
          userId: userId,
          action: AuditService.simpanNota,
          objectRef: 'nota:$invoiceNo',
          ok: true,
          detail: '${details.length} baris', // total = kolom 'total' nota
        ),
      );
      return purchaseId;
    });
  }

  /// Membuat nomor nota berdasarkan jumlah transaksi.
  Future<String> _nextInvoiceNo(Transaction txn) async {
    final count =
        Sqflite.firstIntValue(
          await txn.rawQuery('SELECT COUNT(*) FROM ${Tables.purchases}'),
        ) ??
        0;

    return 'NOTA-${(count + 1).toString().padLeft(3, '0')}';
  }
}
