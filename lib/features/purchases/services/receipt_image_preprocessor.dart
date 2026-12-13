import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Pra-pemrosesan foto nota agar OCR lebih akurat.
///
/// Masalah umum pada versi sebelumnya:
///  1. foto beresolusi kecil ("pixel kekecilan") — huruf pecah dan
///     ML Kit/Tesseract gagal membaca;
///  2. pencahayaan tidak merata / kertas krem — kontras rendah;
///  3. bayangan melengkung — ambang (threshold) global salah.
///
/// Solusi (murni Dart, berjalan di semua platform tanpa native code):
///  1. PERBESAR sisi terpanjang ke [minLongEdge] (upscale bicubic-linear),
///     kecilkan bila melebihi [maxLongEdge] agar hemat memori;
///  2. ubah ke grayscale luminance;
///  3. regangkan kontras persentil 2–98 (foto gelap/terang seimbang);
///  4. ambang ADAPTIF lokal (rata-rata jendela via integral image) —
///     tahan bayangan: teks tetap hitam meski setengah nota lebih gelap.
///
/// Kelas ini murni fungsi statis agar mudah diuji (lihat
/// test/unit/receipt_image_preprocessor_test.dart).
class ReceiptImagePreprocessor {
  ReceiptImagePreprocessor._();

  /// Sisi terpanjang minimum (px) sebelum OCR — foto kecil diperbesar.
  static const int minLongEdge = 1600;

  /// Batas atas agar OCR tetap cepat dan hemat memori.
  static const int maxLongEdge = 2600;

  /// Setengah lebar jendela ambang adaptif (px), ~2× tinggi baris teks.
  static const int thresholdWindow = 16;

  /// Ambang putih = rata-rata lokal / [thresholdBias] (sedikit lebih rendah).
  static const double thresholdBias = 1.06;

  /// Persentil gelap/terang untuk peregangan kontras.
  static const double darkPercentile = 0.02;
  static const double brightPercentile = 0.98;

  /// Memproses foto nota. Mengembalikan PNG hitam-putih siap OCR;
  /// null bila gambar gagal didekode — pemanggil memakai bytes asli.
  static Uint8List? process(Uint8List bytes) {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      if (decoded.width < 16 || decoded.height < 16) return null;

      // 1. Penyesuaian ukuran: perbesar yang kekecilan, batasi yang raksasa.
      var work = decoded;
      final longEdge = math.max(decoded.width, decoded.height);
      if (longEdge < minLongEdge) {
        final scale = minLongEdge / longEdge;
        work = img.copyResize(
          decoded,
          width: (decoded.width * scale).round(),
          height: (decoded.height * scale).round(),
          interpolation: img.Interpolation.linear,
        );
      } else if (longEdge > maxLongEdge) {
        final scale = maxLongEdge / longEdge;
        work = img.copyResize(
          decoded,
          width: (decoded.width * scale).round(),
          height: (decoded.height * scale).round(),
          interpolation: img.Interpolation.linear,
        );
      }

      final w = work.width;
      final h = work.height;

      // 2. Grayscale luminance ke array int (cepat, satu kali baca).
      final lum = Uint8List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final p = work.getPixel(x, y);
          // Angka dibulatkan; getChannel aman untuk semua format piksel.
          final r = p.r.toInt();
          final g = p.g.toInt();
          final b = p.b.toInt();
          lum[y * w + x] = ((r * 299) + (g * 587) + (b * 114)) ~/ 1000;
        }
      }

      // 3. Peregangan kontras persentil 2–98.
      final histogram = List<int>.filled(256, 0);
      for (final v in lum) {
        histogram[v]++;
      }
      final total = w * h;
      final darkCut = (total * darkPercentile).floor();
      final brightCut = (total * brightPercentile).floor();
      var acc = 0;
      var lo = 0;
      var hi = 255;
      for (var v = 0; v < 256; v++) {
        acc += histogram[v];
        if (acc >= darkCut) {
          lo = v;
          break;
        }
      }
      acc = 0;
      for (var v = 0; v < 256; v++) {
        acc += histogram[v];
        if (acc >= brightCut) {
          hi = v;
          break;
        }
      }
      // Pada nota dengan teks yang menempati kurang dari 2% area gambar,
      // persentil gelap dan terang dapat jatuh pada warna kertas yang sama.
      // Jika itu terjadi, gunakan rentang intensitas yang benar-benar ada
      // agar teks yang jarang tetap dipertahankan. Gambar yang seragam tetap
      // dikembalikan null agar pemanggil dapat memakai bytes asli.
      if (hi <= lo) {
        var minPresent = 0;
        while (minPresent < 255 && histogram[minPresent] == 0) {
          minPresent++;
        }

        var maxPresent = 255;
        while (maxPresent > minPresent && histogram[maxPresent] == 0) {
          maxPresent--;
        }

        if (maxPresent <= minPresent) return null;
        lo = minPresent;
        hi = maxPresent;
      }
      final range = hi - lo;
      for (var i = 0; i < lum.length; i++) {
        final v =
            ((lum[i] - lo) * 255 / range).round().clamp(0, 255).toInt();
        lum[i] = v;
      }

      // 4. Ambang adaptif lokal dengan integral image.
      //    Nilai maksimum integral <= 2600*2600*255, masih muat Uint32.
      //    Rata-rata jendela dihitung O(1).
      final integral = Uint32List((w + 1) * (h + 1));
      for (var y = 0; y < h; y++) {
        var rowSum = 0;
        for (var x = 0; x < w; x++) {
          rowSum += lum[y * w + x];
          integral[(y + 1) * (w + 1) + (x + 1)] =
              integral[y * (w + 1) + (x + 1)] + rowSum;
        }
      }

      final out = img.Image(width: w, height: h, numChannels: 1);
      for (var y = 0; y < h; y++) {
        final y0 = math.max(0, y - thresholdWindow);
        final y1 = math.min(h - 1, y + thresholdWindow);
        for (var x = 0; x < w; x++) {
          final x0 = math.max(0, x - thresholdWindow);
          final x1 = math.min(w - 1, x + thresholdWindow);
          final area = (x1 - x0 + 1) * (y1 - y0 + 1);
          final sum = integral[(y1 + 1) * (w + 1) + (x1 + 1)] -
              integral[y0 * (w + 1) + (x1 + 1)] -
              integral[(y1 + 1) * (w + 1) + x0] +
              integral[y0 * (w + 1) + x0];
          final mean = sum / area;
          // Ambang = rata-rata lokal / bias. Dengan demikian, area
          // kertas yang terang tetap putih, termasuk pada area seragam.
          final v = lum[y * w + x] > mean / thresholdBias ? 255 : 0;
          out.setPixelR(x, y, v);
        }
      }

      return img.encodePng(out);
    } catch (_) {
      // Gambar korup / format tak didukung — pemanggil fallback ke asli.
      return null;
    }
  }
}
