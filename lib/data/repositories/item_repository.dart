import 'package:sqflite/sqflite.dart';

import '../models/item_model.dart';
import '../../core/constants/database_constants.dart';
import '../../core/errors/app_exception.dart';

class ItemRepository {
  ItemRepository(this._db);
  final Future<Database> _db;

  Future<List<ItemModel>> getAll({String query = '', String? category}) async {
    final db = await _db;
    final where = <String>[];
    final args = <Object?>[];
    if (category != null && category != 'semua') {
      where.add('category = ?');
      args.add(category);
    }
    if (query.trim().isNotEmpty) {
      where.add('(code LIKE ? OR name LIKE ?)');
      args
        ..add('%${query.trim()}%')
        ..add('%${query.trim()}%');
    }
    final rows = await db.query(
      Tables.items,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: where.isEmpty ? null : args,
      orderBy: 'code',
    );
    return rows.map(ItemModel.fromMap).toList();
  }

  Future<ItemModel?> getById(int id) async {
    final db = await _db;
    final rows = await db.query(
      Tables.items,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : ItemModel.fromMap(rows.first);
  }

  Future<bool> codeExists(String code, {int? exceptId}) async {
    final db = await _db;
    final rows = await db.query(
      Tables.items,
      where: exceptId == null ? 'code = ?' : 'code = ? AND id != ?',
      whereArgs: exceptId == null ? [code] : [code, exceptId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Membuat kode otomatis berdasarkan kategori dan nomor urut yang belum dipakai.
  /// Format mengikuti master yang sudah ada: K001, C001, A001 (3 digit).
  Future<String> generateNextCode(String category) async {
    final prefix = switch (category) {
      'coklat' => 'C',
      'air' => 'A',
      _ => 'K',
    };
    final db = await _db;
    final rows = await db.rawQuery(
      "SELECT code FROM ${Tables.items} WHERE code LIKE ? ORDER BY code DESC",
      ['$prefix%'],
    );
    var maxNumber = 0;
    var width = 3;
    for (final row in rows) {
      final code = (row['code'] as String?) ?? '';
      // Grup tangkap (\d+) WAJIB ada karena nomor dibaca lewat group(1).
      // Pola dibangun dari potongan string + raw string agar '$' di akhir
      // tidak dianggap interpolasi.
      final match = RegExp('^$prefix' r'(\d+)$').firstMatch(code);
      if (match == null) continue;
      final digits = match.group(1)!;
      width = digits.length > width ? digits.length : width;
      final number = int.tryParse(digits) ?? 0;
      if (number > maxNumber) maxNumber = number;
    }
    var candidate = maxNumber + 1;
    while (true) {
      final paddedNumber = candidate.toString().padLeft(width, '0');
      final code = prefix + paddedNumber;
      if (!await codeExists(code)) return code;
      candidate++;
    }
  }

  Future<int> insert(ItemModel item) async {
    if (await codeExists(item.code)) {
      throw DuplicateCodeException(
        'Kode "${item.code}" sudah dipakai barang lain.',
      );
    }
    final db = await _db;
    return db.insert(Tables.items, item.toMap());
  }

  Future<void> update(ItemModel item) async {
    if (await codeExists(item.code, exceptId: item.id)) {
      throw DuplicateCodeException(
        'Kode "${item.code}" sudah dipakai barang lain.',
      );
    }
    final db = await _db;
    await db.update(
      Tables.items,
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> setActive(int id, bool active) async {
    final db = await _db;
    await db.update(
      Tables.items,
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
