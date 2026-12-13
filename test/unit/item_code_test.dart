import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makmurq/core/database/database_migrations.dart';
import 'package:makmurq/data/models/item_model.dart';
import 'package:makmurq/data/repositories/item_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<Database> memDb() {
    return databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, version) async {
          for (final ddl in [
            ...DatabaseMigrations.v1,
            ...DatabaseMigrations.v2,
            ...DatabaseMigrations.v3,
            ...DatabaseMigrations.v4,
          ]) {
            await db.execute(ddl);
          }
        },
      ),
    );
  }

  ItemModel item(String code, String category) {
    final now = DateTime.now().toIso8601String();
    return ItemModel(
      code: code,
      name: 'Barang $code',
      category: category,
      unit: 'dus',
      purchasePrice: 1000,
      stock: 0,
      minStock: 0,
      createdAt: now,
      updatedAt: now,
    );
  }

  test('generateNextCode tidak error dan melanjutkan nomor per kategori',
      () async {
    final db = await memDb();
    final repo = ItemRepository(Future.value(db));

    // Tabel kosong -> nomor pertama (sebelumnya RangeError pada group(1)).
    expect(await repo.generateNextCode('kurma'), 'K001');
    expect(await repo.generateNextCode('coklat'), 'C001');
    expect(await repo.generateNextCode('air'), 'A001');

    await repo.insert(item('K001', 'kurma'));
    await repo.insert(item('K002', 'kurma'));
    await repo.insert(item('C001', 'coklat'));

    expect(await repo.generateNextCode('kurma'), 'K003');
    expect(await repo.generateNextCode('coklat'), 'C002');
    expect(await repo.generateNextCode('air'), 'A001');
    await db.close();
  });
}
