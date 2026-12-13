import 'package:sqflite/sqflite.dart';

import '../models/supplier_model.dart';
import '../../core/constants/database_constants.dart';

class SupplierRepository {
  SupplierRepository(this._db);
  final Future<Database> _db;

  Future<List<SupplierModel>> getAll({String query = ''}) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT s.*, (SELECT COUNT(*) FROM ${Tables.purchases} p WHERE p.supplier_id = s.id) AS nota_count
      FROM ${Tables.suppliers} s
      WHERE s.name LIKE ?
      ORDER BY s.name
    ''',
      ['%${query.trim()}%'],
    );
    return rows.map(SupplierModel.fromMap).toList();
  }

  Future<List<SupplierModel>> getActive() async {
    final db = await _db;
    final rows = await db.query(
      Tables.suppliers,
      where: 'is_active = 1',
      orderBy: 'name',
    );
    return rows.map(SupplierModel.fromMap).toList();
  }

  Future<int> insert(SupplierModel s) async {
    final db = await _db;
    return db.insert(Tables.suppliers, s.toMap());
  }

  Future<void> update(SupplierModel s) async {
    final db = await _db;
    await db.update(
      Tables.suppliers,
      s.toMap(),
      where: 'id = ?',
      whereArgs: [s.id],
    );
  }
}
