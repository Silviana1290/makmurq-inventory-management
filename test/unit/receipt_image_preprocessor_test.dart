import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:makmurq/features/purchases/services/receipt_image_preprocessor.dart';

void main() {
  /// Nota uji sintetis: kertas putih dengan beberapa baris tinta hitam.
  /// Koordinat digambar secara proporsional agar aman untuk semua ukuran.
  img.Image fakeReceipt({
    int width = 420,
    int height = 240,
    bool scaleContent = true,
  }) {
    final image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(250, 248, 240));

    final scaleX = scaleContent ? width / 420 : 1.0;
    final scaleY = scaleContent ? height / 240 : 1.0;

    void setScaledPixel(int sourceX, int sourceY) {
      final x = (sourceX * scaleX).round();
      final y = (sourceY * scaleY).round();
      if (x >= 0 && x < width && y >= 0 && y < height) {
        image.setPixelRgb(x, y, 30, 30, 30);
      }
    }

    for (var row = 0; row < 5; row++) {
      for (var y = 20 + row * 40; y < 32 + row * 40; y++) {
        for (var x = 24; x < 180; x += 4) {
          setScaledPixel(x, y);
          setScaledPixel(x + 1, y + 4);
        }
      }
    }

    return image;
  }

  group('ReceiptImagePreprocessor.process', () {
    test('memperbesar foto pixel kekecilan hingga sisi panjang minimum', () {
      final small = img.encodePng(fakeReceipt(width: 320, height: 180));
      final out = ReceiptImagePreprocessor.process(small);

      expect(out, isNotNull);
      final decoded = img.decodeImage(out!);
      expect(decoded, isNotNull);
      final longEdge = decoded!.width > decoded.height
          ? decoded.width
          : decoded.height;
      expect(
        longEdge >= ReceiptImagePreprocessor.minLongEdge - 2,
        isTrue,
        reason: 'foto 320×180 harus dinaikskala ke ~1600px',
      );
    });

    test('mengecilkan foto raksasa agar OCR tetap ringan', () {
      // Teks tetap berukuran kecil pada kanvas besar. Ini menguji fallback
      // histogram ketika area tinta kurang dari persentil gelap 2%.
      final big = img.encodePng(
        fakeReceipt(width: 3200, height: 1800, scaleContent: false),
      );
      final out = ReceiptImagePreprocessor.process(big);

      expect(out, isNotNull);
      final decoded = img.decodeImage(out!);
      expect(decoded!.width <= ReceiptImagePreprocessor.maxLongEdge, isTrue);
    });

    test('hasil selalu biner hitam-putih (0 atau 255)', () {
      final bytes = img.encodePng(fakeReceipt());
      final out = ReceiptImagePreprocessor.process(bytes);
      expect(out, isNotNull);

      final decodedResult = img.decodeImage(out!);
      expect(decodedResult, isNotNull);
      final decoded = decodedResult!;
      final values = <int>{};
      for (final p in decoded) {
        values.add(p.r.toInt());
      }
      // Setelah ambang adaptif, hanya nilai biner yang boleh muncul
      // (toleransi kecil bila PNG menyimpan channel abu-abu).
      expect(
        values.every((v) => v == 0 || v == 255),
        isTrue,
        reason: 'piksel harus biner, ditemukan: $values',
      );

      // Latar kertas harus putih dan goresan teks harus hitam.
      final scale = decoded.width / 420;
      final paper = decoded.getPixel(
        (300 * scale).round(),
        (25 * scale).round(),
      );
      final ink = decoded.getPixel((48 * scale).round(), (25 * scale).round());
      expect(paper.r.toInt(), 255);
      expect(ink.r.toInt(), 0);
    });

    test('mengembalikan null untuk bytes bukan gambar', () {
      final out = ReceiptImagePreprocessor.process(
        Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
      );
      expect(out, isNull);
    });

    test('mengembalikan null untuk gambar dengan warna seragam', () {
      final uniform = img.Image(width: 120, height: 80);
      img.fill(uniform, color: img.ColorRgb8(250, 248, 240));

      final out = ReceiptImagePreprocessor.process(img.encodePng(uniform));
      expect(out, isNull);
    });
  });
}
