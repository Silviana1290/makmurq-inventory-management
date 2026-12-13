import 'package:sqflite/sqflite.dart';

import '../../core/security/audit_service.dart';

import '../models/stock_movement_model.dart';
import '../../core/constants/database_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../shared/enums/movement_type.dart';

class StockRepository {
  StockRepository(this._db);

  final Future<Database> _db;

  /// Mengambil riwayat mutasi stok dengan filter opsional.
  Future<List<StockMovementModel>> getMovements({
    int? itemId,
    String? type,
    String? refType,
    int? refId,
    int limit = 200,
  }) async {
    final db = await _db;

    final where = <String>[];
    final args = <Object?>[];

    if (itemId != null) {
      where.add('m.item_id = ?');
      args.add(itemId);
    }

    if (type != null && type != 'semua') {
      where.add('m.type = ?');
      args.add(type);
    }

    if (refType != null) {
      where.add('m.ref_type = ?');
      args.add(refType);
    }

    if (refId != null) {
      where.add('m.ref_id = ?');
      args.add(refId);
    }

    final rows = await db.rawQuery(
      '''
      SELECT m.*, i.name AS item_name
      FROM ${Tables.stockMovements} m
      JOIN ${Tables.items} i
        ON i.id = m.item_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY m.occurred_at DESC, m.id DESC
      LIMIT ?
      ''',
      [...args, limit.clamp(1, 1000)],
    );

    return rows.map(StockMovementModel.fromMap).toList();
  }

  /// Mencatat mutasi stok manual.
  ///
  /// Stok akhir tidak boleh negatif.
  Future<int> adjust({
    required int itemId,
    required MovementType type,
    required int qty,
    required String note,
    int? userId,
  }) async {
    if (qty == 0) {
      throw ArgumentError('Jumlah mutasi tidak boleh nol.');
    }

    final db = await _db;
    final audit = AuditService(_db);

    int? movementId;
    try {
      await db.transaction((txn) async {
        final rows = await txn.query(
          Tables.items,
          where: 'id = ?',
          whereArgs: [itemId],
          limit: 1,
        );

        if (rows.isEmpty) {
          throw const NotFoundException('Barang tidak ditemukan.');
        }

        final before = (rows.first['stock'] as num).toInt();
        final now = DateTime.now().toIso8601String();

        final signed = switch (type) {
          MovementType.masuk => qty.abs(),
          MovementType.keluar => -qty.abs(),
          MovementType.penyesuaian => qty,
        };

        final after = before + signed;

        if (after < 0) {
          // Revisi penguji: penolakan stok negatif DITOLAK dan DIJEGAL —
          // jejak kegagalan dicatat setelah rollback agar tetap terbaca.
          throw InsufficientStockException(before, -signed);
        }

        await txn.update(
          Tables.items,
          {'stock': after, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [itemId],
        );

        movementId = await txn.insert(Tables.stockMovements, {
          'item_id': itemId,
          'type': type.db,
          'qty': signed,
          'balance_before': before,
          'balance_after': after,
          'ref_type': type == MovementType.penyesuaian ? 'koreksi' : 'manual',
          'note': note,
          'occurred_at': now,
          'created_by': userId,
        });
        await txn.insert(
          Tables.auditLogs,
          AuditService.row(
            userId: userId,
            action: AuditService.catatMutasi,
            objectRef: 'item:$itemId mutasi:$movementId',
            ok: true,
            detail: '${type.db} $signed; saldo $before → $after',
          ),
        );
        return movementId;
      });
      return movementId ?? 0;
    } on InsufficientStockException {
      // Jejak kegagalan ditulis DI LUAR transaksi yang di-rollback,
      // agar percobaan stok negatif tetap terlacak (catatan: bukan nol).
      await audit.record(
        userId: userId,
        action: AuditService.tolakSaldoNegatif,
        objectRef: 'item:$itemId',
        ok: false,
        detail: 'Mutasi $type $qty ditolak: saldo tidak boleh negatif',
      );
      rethrow;
    }
  }
}
