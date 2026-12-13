import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/data/models/item_model.dart';
import 'package:makmurq/data/models/supplier_model.dart';
import 'package:makmurq/features/purchases/services/receipt_scan_service.dart';

void main() {
  group('ReceiptScanService.parse', () {
    final now = DateTime.now().toIso8601String();

    final items = [
      ItemModel(
        id: 1,
        code: 'K001',
        name: 'Kurma Sukkari 1kg',
        category: 'kurma',
        unit: 'dus',
        purchasePrice: 95000,
        stock: 4,
        minStock: 2,
        createdAt: now,
        updatedAt: now,
      ),
      ItemModel(
        id: 2,
        code: 'A001',
        name: 'Air Zam-Zam 5 Liter',
        category: 'air',
        unit: 'galon',
        purchasePrice: 30000,
        stock: 0,
        minStock: 2,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final suppliers = [
      SupplierModel(
        id: 1,
        name: 'CV Nur Hidayah',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    test('mencocokkan pemasok dan baris nota existing vs baru', () {
      const nota = '''
TOKO CV NUR HIDAYAH
NOTA 12/05/2026
Kurma Sukkari 1kg 3 285.000
K001 2 190.000
Madzuina 5kg 4 320.000
TOTAL 795.000
''';

      final result = ReceiptScanService.parse(
        nota,
        items: items,
        suppliers: suppliers,
      );

      expect(result.matchedSupplier?.name, 'CV Nur Hidayah');
      expect(result.documentDate, DateTime(2026, 5, 12));
      expect(result.drafts.length, greaterThanOrEqualTo(2));

      final existing =
          result.drafts.where((d) => d.existingItem != null).toList();
      expect(existing, isNotEmpty);
      expect(existing.first.name, 'Kurma Sukkari 1kg');

      final fresh =
          result.drafts.where((d) => d.existingItem == null).toList();
      expect(fresh.any((d) => d.name.toLowerCase().contains('madzuina')),
          isTrue);
      // Tidak ada baris duplikat untuk barang existing yang sama.
      final existingIds =
          existing.map((d) => d.existingItem!.id).toSet();
      expect(existingIds.length, existing.length);
    });

    test('baris total/ongkir diabaikan', () {
      const nota = '''
CV MAKMUR SEJAHTERA
TOTAL 500.000
ONGKIR 25.000
Coklat SilverQueen 250gr x 5 120.000
''';
      final result = ReceiptScanService.parse(
        nota,
        items: items,
        suppliers: suppliers,
      );
      expect(
        result.drafts.any((d) =>
            d.name.toLowerCase().contains('total') ||
            d.name.toLowerCase().contains('ongkir')),
        isFalse,
      );
      expect(
        result.drafts.any((d) => d.name.toLowerCase().contains('silverqueen')),
        isTrue,
      );
      final draft = result.drafts
          .firstWhere((d) => d.name.toLowerCase().contains('silverqueen'));
      expect(draft.category, 'coklat');
    });

    test('tebakan unit, kategori, dan harga bekerja wajar', () {
      expect(ReceiptScanService.guessUnit('Kurma 2 dus 120.000'), 'dus');
      expect(
        ReceiptScanService.guessQuantity('Kurma Sukkari 1kg 3 285.000', null),
        3,
      );
      expect(ReceiptScanService.guessCategory('Coklat batang'), 'coklat');
      expect(ReceiptScanService.guessCategory('Air zam zam 5L'), 'air');
      expect(ReceiptScanService.guessCategory('Kurma Tunisia'), 'kurma');
      expect(
          ReceiptScanService.guessPrice('Kurma sukari 3 rp 95.000'), 95000);
    });
  });

  group('Nota tabel format Indonesia', () {
    test('parseAmount membaca angka 295.000,00 / 3,00 / 285.000', () {
      expect(ReceiptScanService.parseAmount('295.000,00'), 295000);
      expect(ReceiptScanService.parseAmount('3,00'), 3);
      expect(ReceiptScanService.parseAmount('285.000'), 285000);
      expect(ReceiptScanService.parseAmount('95000'), 95000);
      expect(ReceiptScanService.parseAmount('1.250.000'), 1250000);
      expect(ReceiptScanService.canonicalUnit('DU5'), 'dus');
    });

    test('baris tabel -> nama, qty, satuan, harga; ringkasan diabaikan', () {
      const nota = '''
CV NUR HIDAYAH
Kurma Libya Madu 5 kg  3,00 DUS  295.000,00  0,00  885.000,00
Keterangan :  Jml Item : 11,00  Sub Total : 2.950.000,00
Potongan : 0,00 %  Total Akhir : 2.950.000,00
Tanggal Jt : 28/09/2026
''';
      final result = ReceiptScanService.parse(
        nota,
        items: const [],
        suppliers: const [],
      );
      expect(result.drafts.length, 1);
      final d = result.drafts.first;
      expect(d.name, 'Kurma Libya Madu 5 kg');
      expect(d.qty, 3);
      expect(d.unit, 'dus');
      expect(d.price, 295000);
      expect(d.category, 'kurma');
      // Tanggal jatuh tempo tidak boleh dianggap tanggal nota.
      expect(result.documentDate, isNull);
    });

    test('nama barang yang terpotong ke baris sebelumnya tetap terbaca', () {
      const nota = '''
Kurma Tunisia Premium
5 kg  2,00 DUS  335.000,00  670.000,00
''';
      final result = ReceiptScanService.parse(
        nota,
        items: const [],
        suppliers: const [],
      );
      expect(result.drafts.length, 1);
      expect(result.drafts.first.name, 'Kurma Tunisia Premium');
      expect(result.drafts.first.qty, 2);
      expect(result.drafts.first.price, 335000);
    });
  });
}
