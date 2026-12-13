import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makmurq/core/database/database_migrations.dart';
import 'package:makmurq/core/errors/app_exception.dart';
import 'package:makmurq/data/models/item_model.dart';
import 'package:makmurq/data/models/sale_detail_model.dart';
import 'package:makmurq/data/models/sale_model.dart';
import 'package:makmurq/data/repositories/eoq_repository.dart';
import 'package:makmurq/data/repositories/item_repository.dart';
import 'package:makmurq/data/repositories/sale_repository.dart';
import 'package:makmurq/data/repositories/stock_repository.dart';
import 'package:makmurq/shared/enums/movement_type.dart';
import 'package:makmurq/shared/enums/payment_method.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<Database> memDb() {
    return databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 4,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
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

  Future<int> addItem(
    ItemRepository items,
    StockRepository stock, {
    required String code,
    required int buy,
    required int sell,
    required int qty,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = await items.insert(
      ItemModel(
        code: code,
        name: 'Barang $code',
        category: 'kurma',
        unit: 'dus',
        purchasePrice: buy,
        salePrice: sell,
        stock: 0,
        minStock: 1,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await stock.adjust(itemId: id, type: MovementType.masuk, qty: qty, note: 'awal');
    return id;
  }

  SaleModel header({int discount = 0}) {
    final now = DateTime.now().toIso8601String();
    return SaleModel(
      saleDate: now,
      discount: discount,
      paymentMethod: PaymentMethod.tunai,
      createdAt: now,
    );
  }

  test('penjualan mengurangi stok, mencatat mutasi KELUAR & laba', () async {
    final db = await memDb();
    try {
      final items = ItemRepository(Future.value(db));
      final stock = StockRepository(Future.value(db));
      final sales = SaleRepository(Future.value(db));
      final id = await addItem(items, stock,
          code: 'K001', buy: 200000, sell: 250000, qty: 10);

      final saleId = await sales.saveAtomic(
        sale: header(discount: 10000),
        details: [
          SaleDetailModel(
            itemId: id,
            itemName: 'Barang K001',
            unit: 'dus',
            qty: 4,
            unitPrice: 250000,
          ),
        ],
      );

      expect((await items.getById(id))!.stock, 6);

      final sale = (await sales.getById(saleId))!;
      expect(sale.invoiceNo, 'JUAL-001');
      expect(sale.subtotal, 1000000);
      expect(sale.total, 990000);
      // laba = 4 × (250.000 − 200.000) − diskon 10.000
      expect(sale.profit, 190000);

      final moves = await stock.getMovements(
        itemId: id,
        type: 'keluar',
        refType: 'penjualan',
        refId: saleId,
      );
      expect(moves.length, 1);
      expect(moves.first.qty, -4);
      expect(moves.first.balanceAfter, 6);
    } finally {
      await db.close();
    }
  });

  test('stok kurang: seluruh penjualan dibatalkan (atomik)', () async {
    final db = await memDb();
    try {
      final items = ItemRepository(Future.value(db));
      final stock = StockRepository(Future.value(db));
      final sales = SaleRepository(Future.value(db));
      final a = await addItem(items, stock,
          code: 'K001', buy: 100, sell: 150, qty: 5);
      final b = await addItem(items, stock,
          code: 'K002', buy: 100, sell: 150, qty: 1);

      await expectLater(
        sales.saveAtomic(
          sale: header(),
          details: [
            SaleDetailModel(
                itemId: a, itemName: 'A', unit: 'dus', qty: 2, unitPrice: 150),
            SaleDetailModel(
                itemId: b, itemName: 'B', unit: 'dus', qty: 3, unitPrice: 150),
          ],
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Barang A tidak ikut berkurang dan tidak ada nota tersimpan.
      expect((await items.getById(a))!.stock, 5);
      expect((await items.getById(b))!.stock, 1);
      expect(await sales.getAll(), isEmpty);
    } finally {
      await db.close();
    }
  });

  test('baris ganda barang yang sama diperiksa terhadap total stok', () async {
    final db = await memDb();
    try {
      final items = ItemRepository(Future.value(db));
      final stock = StockRepository(Future.value(db));
      final sales = SaleRepository(Future.value(db));
      final a = await addItem(items, stock,
          code: 'K001', buy: 100, sell: 150, qty: 5);

      await expectLater(
        sales.saveAtomic(
          sale: header(),
          details: [
            SaleDetailModel(
                itemId: a, itemName: 'A', unit: 'dus', qty: 3, unitPrice: 150),
            SaleDetailModel(
                itemId: a, itemName: 'A', unit: 'dus', qty: 3, unitPrice: 150),
          ],
        ),
        throwsA(isA<InsufficientStockException>()),
      );
      expect((await items.getById(a))!.stock, 5);
    } finally {
      await db.close();
    }
  });

  test('pembatalan mengembalikan stok & dikeluarkan dari permintaan EOQ',
      () async {
    final db = await memDb();
    try {
      final items = ItemRepository(Future.value(db));
      final stock = StockRepository(Future.value(db));
      final sales = SaleRepository(Future.value(db));
      final eoq = EoqRepository(Future.value(db));
      final id = await addItem(items, stock,
          code: 'K001', buy: 100, sell: 150, qty: 10);

      final s1 = await sales.saveAtomic(
        sale: header(),
        details: [
          SaleDetailModel(
              itemId: id, itemName: 'A', unit: 'dus', qty: 2, unitPrice: 150),
        ],
      );
      await sales.saveAtomic(
        sale: header(),
        details: [
          SaleDetailModel(
              itemId: id, itemName: 'A', unit: 'dus', qty: 3, unitPrice: 150),
        ],
      );
      expect((await items.getById(id))!.stock, 5);
      expect((await eoq.suggest(id)).demand, 5.0);

      await sales.cancel(s1);
      expect((await items.getById(id))!.stock, 7);
      expect((await sales.getById(s1))!.isCancelled, isTrue);
      // Hanya penjualan kedua (3) yang dihitung sebagai permintaan.
      expect((await eoq.suggest(id)).demand, 3.0);

      // Pembatalan dua kali ditolak.
      await expectLater(
        sales.cancel(s1),
        throwsA(isA<ValidationException>()),
      );
    } finally {
      await db.close();
    }
  });

  test('migrasi v3→v4 mempertahankan mutasi lama', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) async {
          for (final ddl in [
            ...DatabaseMigrations.v1,
            ...DatabaseMigrations.v2,
            ...DatabaseMigrations.v3,
          ]) {
            await db.execute(ddl);
          }
          final now = DateTime.now().toIso8601String();
          await db.insert('items', {
            'code': 'K001',
            'name': 'Lama',
            'category': 'kurma',
            'unit': 'dus',
            'purchase_price': 100,
            'stock': 3,
            'min_stock': 1,
            'created_at': now,
            'updated_at': now,
          });
          await db.insert('stock_movements', {
            'item_id': 1,
            'type': 'masuk',
            'qty': 3,
            'balance_before': 0,
            'balance_after': 3,
            'ref_type': 'pembelian',
            'occurred_at': now,
          });
        },
      ),
    );
    try {
      for (final ddl in DatabaseMigrations.v4) {
        await db.execute(ddl);
      }
      expect((await db.query('stock_movements')).length, 1);
      expect((await db.query('items')).first['sale_price'], 0);
      // ref_type baru kini diperbolehkan.
      await db.insert('stock_movements', {
        'item_id': 1,
        'type': 'keluar',
        'qty': -1,
        'balance_before': 3,
        'balance_after': 2,
        'ref_type': 'penjualan',
        'occurred_at': DateTime.now().toIso8601String(),
      });
    } finally {
      await db.close();
    }
  });
}
