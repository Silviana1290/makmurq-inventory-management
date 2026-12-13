import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/purchases/services/receipt_scan_service.dart';

void main() {
  group('fixDigitLookalikes — kekeliruan huruf/angka khas OCR', () {
    test('O dibaca 0 pada angka ribuan', () {
      expect(
        ReceiptScanService.fixDigitLookalikes('295.OOO,OO'),
        '295.000,00',
      );
    });

    test('l/I dibaca 1 pada jumlah', () {
      expect(
        ReceiptScanService.fixDigitLookalikes('3l DUS'),
        '31 DUS',
      );
      expect(
        ReceiptScanService.fixDigitLookalikes('1.5I5.OOO'),
        '1.515.000',
      );
    });

    test('kata biasa tidak tersentuh', () {
      const names = 'Kurma Libya Madu Lombok Iran';
      expect(ReceiptScanService.fixDigitLookalikes(names), names);
    });

    test('angka normal tidak berubah', () {
      expect(
        ReceiptScanService.fixDigitLookalikes('3,00 DUS 295.000,00'),
        '3,00 DUS 295.000,00',
      );
    });
  });

  group('pickUnitPrice — validasi qty × harga ≈ jumlah baris', () {
    test('harga + jumlah: pilih harga yang dikalikan qty = jumlah', () {
      expect(ReceiptScanService.pickUnitPrice([295000, 885000], 3), 295000);
    });

    test('harga + diskon + jumlah', () {
      expect(
        ReceiptScanService.pickUnitPrice([295000, 1500, 885000], 3),
        295000,
      );
    });

    test('jumlah habis dibagi qty → harga = jumlah / qty', () {
      expect(ReceiptScanService.pickUnitPrice([885000], 3), 295000);
    });

    test('kandidat tunggal dikembalikan apa adanya', () {
      expect(ReceiptScanService.pickUnitPrice([900000], 1), 900000);
    });
  });

  group('parse — akurasi baris nota hasil OCR', () {
    test('baris dengan OCR O/l tetap terbaca benar', () {
      const nota = '''
CV BAROKAH ABADI
Tanggal 12/05/2026
Kurma Libya Madu 5 kg 3,00 DUS 295.OOO,OO O,OO 885.OOO,OO
TOTAL 885.000,00
''';
      final result = ReceiptScanService.parse(
        nota,
        items: const [],
        suppliers: const [],
      );

      expect(result.drafts, hasLength(1));
      final d = result.drafts.first;
      expect(d.qty, 3);
      expect(d.unit, 'dus');
      expect(d.price, 295000);
      expect(d.name, contains('Kurma Libya Madu'));
      expect(result.documentDate, DateTime(2026, 5, 12));
    });

    test('baris hanya harga dan jumlah (tanpa kolom diskon)', () {
      const nota = '''
UD SUMBER REZEKI
Kurma Mesir Rohab 10 kg 2 DUS 584.000,00 1.168.000,00
''';
      final result = ReceiptScanService.parse(
        nota,
        items: const [],
        suppliers: const [],
      );
      expect(result.drafts, hasLength(1));
      expect(result.drafts.first.qty, 2);
      expect(result.drafts.first.price, 584000);
    });
  });
}
