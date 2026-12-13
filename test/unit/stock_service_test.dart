import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makmurq/core/database/database_migrations.dart';
import 'package:makmurq/core/errors/app_exception.dart';
import 'package:makmurq/core/utils/date_formatter.dart';
import 'package:makmurq/data/models/item_model.dart';
import 'package:makmurq/data/repositories/item_repository.dart';
import 'package:makmurq/data/repositories/stock_repository.dart';
import 'package:makmurq/shared/enums/movement_type.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<Database> memDb() async {
    return databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 4,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          // Migrasi database versi 1
          for (final ddl in DatabaseMigrations.v1) {
            await db.execute(ddl);
          }

          // Migrasi database versi 2
          for (final ddl in DatabaseMigrations.v2) {
            await db.execute(ddl);
          }

          // Migrasi database versi 3
          for (final ddl in DatabaseMigrations.v3) {
            await db.execute(ddl);
          }

          // Migrasi database versi 4 (penjualan)
          for (final ddl in DatabaseMigrations.v4) {
            await db.execute(ddl);
          }
        },
      ),
    );
  }

  test('pembelian menambah stok; keluar melebihi saldo ditolak', () async {
    await DateFormatter.init();

    final db = await memDb();

    try {
      final items = ItemRepository(Future.value(db));
      final stock = StockRepository(Future.value(db));

      final now = DateFormatter.iso(DateTime(2026, 2, 1));

      final id = await items.insert(
        ItemModel(
          code: 'K001',
          name: 'Kurma Libya Madu 5 kg',
          category: 'kurma',
          unit: 'dus',
          purchasePrice: 210000,
          stock: 0,
          minStock: 2,
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Pembelian menambah stok dari 0 menjadi 5.
      await stock.adjust(
        itemId: id,
        type: MovementType.masuk,
        qty: 5,
        note: 'Nota NOTA-001',
      );

      expect((await items.getById(id))!.stock, 5);

      // Pengeluaran melebihi saldo harus ditolak.
      await expectLater(
        stock.adjust(
          itemId: id,
          type: MovementType.keluar,
          qty: 6,
          note: 'jual',
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Saldo tetap 5 setelah transaksi ditolak.
      expect((await items.getById(id))!.stock, 5);

      // Pengeluaran yang valid mengurangi stok menjadi 3.
      await stock.adjust(
        itemId: id,
        type: MovementType.keluar,
        qty: 2,
        note: 'jual',
      );

      expect((await items.getById(id))!.stock, 3);
      expect((await items.getById(id))!.isLowStock, isFalse);
    } finally {
      await db.close();
    }
  });
}
