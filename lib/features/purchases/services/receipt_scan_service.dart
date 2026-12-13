import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../data/models/item_model.dart';
import '../../../data/models/supplier_model.dart';
import 'receipt_image_preprocessor.dart';
import 'receipt_ocr_stub.dart' if (dart.library.io) 'receipt_ocr_io.dart'
    as ocr_io;
import 'web_ocr_stub.dart' if (dart.library.js_interop) 'web_ocr_web.dart'
    as web_ocr;

/// Satu baris hasil baca nota (bisa barang lama maupun calon barang baru).
class ReceiptLineDraft {
  ReceiptLineDraft({
    this.existingItem,
    required this.name,
    required this.qty,
    required this.unit,
    required this.price,
    required this.category,
  });

  ItemModel? existingItem;
  String name;
  int qty;
  String unit;
  int price;
  String category;
}

/// Hasil parsing teks nota: pemasok terbaca, tanggal, dan rincian barang.
class ReceiptParseResult {
  ReceiptParseResult({
    required this.matchedSupplier,
    required this.suggestedSupplierName,
    required this.drafts,
    this.documentDate,
  });

  final SupplierModel? matchedSupplier;
  final String suggestedSupplierName;
  final List<ReceiptLineDraft> drafts;
  final DateTime? documentDate;
}

/// Hasil pengambilan foto + OCR.
class ReceiptCapture {
  ReceiptCapture({
    required this.bytes,
    required this.path,
    required this.text,
    this.error,
  });

  final Uint8List bytes;
  final String path;

  /// Teks hasil OCR (ML Kit di Android/iOS, Tesseract.js di Web).
  final String text;

  /// Alasan OCR tidak menghasilkan teks (mis. internet mati di Web).
  final String? error;

  bool get hasText => text.trim().isNotEmpty;
}

/// Potongan hasil membaca satu baris tabel nota.
class _RowParts {
  _RowParts({
    required this.qty,
    required this.unit,
    required this.price,
    required this.namePart,
  });

  final int qty;
  final String unit;
  final int price;
  final String namePart;
}

/// Layanan bersama untuk fitur "Scan Nota Otomatis" di form Pembelian,
/// Tambah Stok, dan Tambah Barang.
///
/// Alur: foto (kamera/galeri) -> OCR (Google ML Kit di Android/iOS,
/// Tesseract.js di Web) -> parser teks nota -> dialog pemeriksaan ->
/// diterapkan ke master data (barang & pemasok baru dibuat otomatis).
class ReceiptScanService {
  ReceiptScanService._();

  static final ImagePicker picker = ImagePicker();

  /// Ambil foto dari [source] lalu jalankan OCR.
  ///
  /// Foto melewati [ReceiptImagePreprocessor] dulu: foto dengan pixel
  /// kekecilan diperbesar, kontras diregangkan, dan hasilnya menjadi
  /// hitam-putih dengan ambang adaptif — ML Kit/Tesseract jauh lebih
  /// akurat. Bila pra-pemrosesan gagal ATAU teks tetap tidak terbaca,
  /// OCR otomatis diulang memakai foto asli.
  ///
  /// Mengembalikan null jika pengguna membatalkan pemilihan foto.
  static Future<ReceiptCapture?> captureAndOcr(ImageSource source) async {
    final image = await picker.pickImage(
      source: source,
      imageQuality: 92,
      maxWidth: 2800,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (image == null) return null;

    final originalBytes = await image.readAsBytes();

    Uint8List? processed;
    try {
      processed = ReceiptImagePreprocessor.process(originalBytes);
    } catch (_) {
      processed = null;
    }

    if (kIsWeb) {
      try {
        var text = await web_ocr.recognizeOnWeb(processed ?? originalBytes);
        if (text.trim().isEmpty && processed != null) {
          // Hasil pra-pemrosesan tidak terbaca → coba foto asli.
          text = await web_ocr.recognizeOnWeb(originalBytes);
        }
        return ReceiptCapture(
          bytes: originalBytes,
          path: image.path,
          text: text,
          error: text.trim().isEmpty
              ? 'Teks pada foto tidak terbaca. Coba foto yang lebih terang '
                    'dan lurus, atau tambahkan baris secara manual.'
              : null,
        );
      } catch (e) {
        return ReceiptCapture(
          bytes: originalBytes,
          path: image.path,
          text: '',
          error:
              'OCR di Web gagal ($e). Mesin OCR dimuat dari internet saat '
              'scan pertama — pastikan online, lalu coba lagi.',
        );
      }
    }

    // Android/iOS: ML Kit membaca file — tulis PNG hasil pemrosesan
    // ke folder sementara; fallback ke path foto asli bila gagal.
    var ocrPath = image.path;
    String? tempPath;
    if (processed != null) {
      tempPath = await ocr_io.writeOcrTempPng(processed);
      if (tempPath != null) ocrPath = tempPath;
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      var recognized = await recognizer.processImage(
        InputImage.fromFilePath(ocrPath),
      );
      if (recognized.text.trim().isEmpty && ocrPath != image.path) {
        // Teks kosong dari hasil pra-pemrosesan → ulangi dengan foto asli.
        recognized = await recognizer.processImage(
          InputImage.fromFilePath(image.path),
        );
      }
      return ReceiptCapture(
        bytes: originalBytes,
        path: image.path,
        text: recognized.text,
        error: recognized.text.trim().isEmpty
            ? 'Teks pada foto tidak terbaca. Coba foto yang lebih terang.'
            : null,
      );
    } finally {
      await recognizer.close();
      await ocr_io.deleteOcrTempFile(tempPath);
    }
  }

  static String normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Memperbaiki kekeliruan huruf-angka khas OCR pada token numerik:
  /// "295.OOO" → "295.000", "3l" → "31", "1.5OO.OO" → "1.500.00".
  /// Hanya run yang sudah mengandung minimal satu angka yang dikoreksi,
  /// sehingga kata biasa ("Lombok", "Libya") tidak tersentuh.
  static String fixDigitLookalikes(String line) {
    return line.replaceAllMapped(
      RegExp(r'[0-9OoIl|][0-9OoIl|.,]*'),
      (m) {
        final run = m.group(0)!;
        if (run.length < 2 || !RegExp(r'\d').hasMatch(run)) return run;
        return run
            .replaceAll('O', '0')
            .replaceAll('o', '0')
            .replaceAll('l', '1')
            .replaceAll('I', '1')
            .replaceAll('i', '1')
            .replaceAll('|', '1');
      },
    );
  }

  /// Memilih harga satuan dari daftar kandidat angka (≥100) pada satu baris
  /// nota. Pola umum: [harga] [diskon] [jumlah] — jumlah (angka terakhir)
  /// dipakai sebagai pemvalidasi: bila harga × qty ≈ jumlah, harga benar.
  /// Satu angka saja umumnya merupakan jumlah baris; bila habis dibagi qty
  /// dan hasilnya wajar (≥100), dipakai sebagai harga satuan.
  static int pickUnitPrice(List<int> candidates, int qty) {
    if (candidates.isEmpty) return 0;
    if (candidates.length == 1) {
      final only = candidates.first;
      if (qty > 1 && only % qty == 0 && only ~/ qty >= 100) {
        return only ~/ qty;
      }
      return only;
    }
    final lineTotal = candidates.last;
    for (var i = candidates.length - 2; i >= 0; i--) {
      final candidate = candidates[i];
      final expected = candidate * qty;
      final tolerance = (lineTotal * 0.03).ceil() + 2;
      if ((expected - lineTotal).abs() <= tolerance) return candidate;
    }
    if (qty > 0 && lineTotal % qty == 0 && lineTotal ~/ qty >= 100) {
      return lineTotal ~/ qty;
    }
    return candidates.first;
  }

  // ── Baris yang bukan barang (ringkasan, tanda tangan, header tabel) ──
  static final RegExp _skipStart = RegExp(
    r'^(total|subtotal|sub total|grand total|ongkir|ongkos|tanggal|invoice|nota|faktur|diskon|pajak)\b',
    caseSensitive: false,
  );
  static const List<String> _skipStartNorm = [
    'tunai',
    'kredit',
    'debit',
    'kembali',
    'kasir',
    'telp',
    'npwp',
  ];
  static const List<String> _skipContainsNorm = [
    'subtotal',
    'totalakhir',
    'grandtotal',
    'jmlitem',
    'jumlahitem',
    'potongan',
    'biayalain',
    'dppo',
    'deposit',
    'terbilang',
    'hormatkami',
    'penerima',
    'tanggaljt',
    'kdebit',
    'kkredit',
    'keterangan',
    'terimakasih',
    'namabarang',
    'kodebarang',
    'hargasatuan',
    'banyaknya',
  ];

  static bool _isSkippedLine(String line) {
    if (_skipStart.hasMatch(line)) return true;
    final n = normalize(line);
    if (_skipStartNorm.any(n.startsWith)) return true;
    return _skipContainsNorm.any(n.contains);
  }

  static final RegExp _unitRe = RegExp(
    r'\b(d[u0][s5]|box|pcs|pc|kg|galon|pack|pak|unit|ctn|karton|btl|botol|bks|renteng|lusin)\b',
    caseSensitive: false,
  );

  /// Mengubah angka format Indonesia/Inggris menjadi bilangan bulat:
  /// "295.000,00" -> 295000, "3,00" -> 3, "285.000" -> 285000.
  static int parseAmount(String token) {
    var t = token.replaceAll(RegExp(r'[^0-9.,]'), '');
    t = t.replaceFirst(RegExp(r'[.,]\d{1,2}$'), '');
    return int.tryParse(t.replaceAll(RegExp(r'[.,]'), '')) ?? 0;
  }

  /// Menyeragamkan satuan hasil OCR (mis. "DU5" -> dus, "box" -> dus).
  static String canonicalUnit(String raw) {
    final v = raw.toLowerCase();
    if (RegExp(r'^d[u0][s5]$').hasMatch(v) || v == 'box' || v == 'ctn') {
      return 'dus';
    }
    if (v == 'pc') return 'pcs';
    if (v == 'pak') return 'pack';
    if (v == 'btl') return 'botol';
    return v;
  }

  /// Baris tabel nota berbentuk: [nama] [qty] [satuan] [harga] [diskon] [jumlah]
  /// contoh: "Kurma Libya Madu 5 kg  3,00 DUS  295.000,00  0,00  885.000,00".
  /// Satuan dicari dari belakang agar "5 kg" pada nama tidak tertukar dengan
  /// kolom satuan sebenarnya. Harga dipilih lewat validasi qty×harga≈jumlah.
  static _RowParts? _structuredRow(String line) {
    final units = _unitRe.allMatches(line).toList();
    for (var i = units.length - 1; i >= 0; i--) {
      final u = units[i];
      final before = line.substring(0, u.start);
      final qtyMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*$').firstMatch(before);
      if (qtyMatch == null) continue;
      final after = line.substring(u.end);
      final qty = parseAmount(qtyMatch.group(1)!);
      final prices = RegExp(r'\d[\d.,]*')
          .allMatches(after)
          .map((m) => parseAmount(m.group(0)!))
          .where((v) => v >= 100)
          .toList();
      if (prices.isEmpty) continue;
      final price = pickUnitPrice(prices, qty < 1 ? 1 : qty);
      return _RowParts(
        qty: (qty < 1 ? 1 : qty).clamp(1, 9999).toInt(),
        unit: canonicalUnit(u.group(0)!),
        price: price,
        namePart: before.substring(0, qtyMatch.start),
      );
    }
    return null;
  }

  /// Mencocokkan teks nota dengan master barang/pemasok dan menyusun draf.
  static ReceiptParseResult parse(
    String text, {
    required List<ItemModel> items,
    required List<SupplierModel> suppliers,
  }) {
    final normalizedDoc = normalize(text);

    SupplierModel? matchedSupplier;
    for (final supplier in suppliers) {
      if (normalizedDoc.contains(normalize(supplier.name))) {
        matchedSupplier = supplier;
        break;
      }
    }

    final drafts = <ReceiptLineDraft>[];
    final used = <int>{};
    // Nama barang yang terpotong ke baris sebelum angka-angkanya.
    String? carriedName;

    for (final rawLine in text.split(RegExp(r'[\r\n]+'))) {
      // Koreksi kekeliruan huruf-angka OCR sebelum segala parsing,
      // mis. "295.OOO,OO" → "295.000,00" atau "3l DUS" → "31 DUS".
      final line = fixDigitLookalikes(rawLine.trim());
      if (line.length < 4) continue;
      if (_isSkippedLine(line)) {
        carriedName = null;
        continue;
      }

      final normalizedLine = normalize(line);
      ItemModel? match;
      for (final item in items) {
        final name = normalize(item.name);
        final code = normalize(item.code);
        if ((name.length >= 4 && normalizedLine.contains(name)) ||
            (code.length >= 3 && normalizedLine.contains(code))) {
          match = item;
          break;
        }
      }

      final row = _structuredRow(line);
      final numericTokens = RegExp(r'\d[\d.,]*')
          .allMatches(line)
          .map((m) => m.group(0)!)
          .toList();
      if (match == null &&
          row == null &&
          (numericTokens.length < 2 ||
              !RegExp(r'[A-Za-zÀ-ÿ]{3,}').hasMatch(line))) {
        // Nama produk dapat memuat satu angka ukuran, misalnya "Kurma 5 kg".
        if (numericTokens.length <= 1 &&
            RegExp(r'[A-Za-zÀ-ÿ]{3,}').hasMatch(line)) {
          carriedName = line;
        }
        continue;
      }
      if (match != null && used.contains(match.id)) continue;

      final qty = row?.qty ?? guessQuantity(line, match);
      final price = row?.price ?? guessPrice(line);
      var guessedName =
          match?.name ??
          (row != null ? cleanRowName(row.namePart) : cleanItemName(line));
      if (match == null && carriedName != null) {
        // OCR kadang memisahkan nama barang dan ukuran/qty ke baris berbeda,
        // misalnya "Kurma Tunisia Premium" lalu "5 kg 2 DUS ...".
        // Ukuran pada baris lanjutan bukan nama barang baru.
        if (row != null && _isPackageSizeOnly(row.namePart)) {
          guessedName = cleanRowName(carriedName);
        } else if (guessedName.trim().length < 3) {
          guessedName = cleanRowName(carriedName);
        }
      }
      if (guessedName.trim().length < 3) continue;
      carriedName = null;

      drafts.add(
        ReceiptLineDraft(
          existingItem: match,
          name: guessedName,
          qty: qty,
          unit: match?.unit ?? row?.unit ?? guessUnit(line),
          price: price > 0 ? price : (match?.purchasePrice ?? 0),
          category: match?.category ?? guessCategory(guessedName),
        ),
      );
      if (match?.id != null) used.add(match!.id!);
    }

    return ReceiptParseResult(
      matchedSupplier: matchedSupplier,
      suggestedSupplierName: matchedSupplier?.name ?? guessSupplierName(text),
      drafts: drafts,
      documentDate: parseDate(text),
    );
  }

  static int guessQuantity(String line, ItemModel? match) {
    final cleaned = match == null
        ? line
        : line.replaceAll(RegExp.escape(match.code), ' ');
    final withoutPackageSize = cleaned.replaceAll(
      RegExp(
        r'\b\d+(?:[.,]\d+)?\s*(?:kg|g|gr|gram|ml|l|liter|ltr)\b',
        caseSensitive: false,
      ),
      ' ',
    );
    final matches =
        RegExp(r'\b\d{1,3}\b').allMatches(withoutPackageSize).toList();
    if (matches.isEmpty) return 1;
    final value = int.tryParse(matches.first.group(0) ?? '');
    return (value == null || value < 1) ? 1 : value.clamp(1, 9999).toInt();
  }

  static int guessPrice(String line) {
    final matches = RegExp(
      r'(?:rp\s*)?\d{1,3}(?:[.,]\d{3})+|\b\d{4,}\b',
      caseSensitive: false,
    ).allMatches(line).toList();
    if (matches.isEmpty) return 0;
    final qty = guessQuantity(line, null);
    final amounts = matches
        .map((m) => int.tryParse(m.group(0)!.replaceAll(RegExp(r'[^0-9]'), ''))
            ?? 0)
        .where((v) => v >= 100)
        .toList();
    if (amounts.isEmpty) return 0;
    // ≥2 angka besar: angka terakhir biasanya jumlah baris →
    // validasi dengan qty, atau pakai angka sebelumnya.
    if (amounts.length >= 2 && qty > 0) {
      final lineTotal = amounts.last;
      for (var i = amounts.length - 2; i >= 0; i--) {
        final candidate = amounts[i];
        if ((candidate * qty - lineTotal).abs() <=
            (lineTotal * 0.03).ceil() + 2) {
          return candidate;
        }
      }
      if (lineTotal % qty == 0 && lineTotal ~/ qty >= 100) {
        return lineTotal ~/ qty;
      }
      return amounts[amounts.length - 2];
    }
    return amounts.last;
  }

  static bool _isPackageSizeOnly(String value) => RegExp(
    r'^\s*\d+(?:[.,]\d+)?\s*(?:kg|g|gr|gram|ml|l|liter|ltr)\s*$',
    caseSensitive: false,
  ).hasMatch(value);

  /// Nama dari baris tabel: ukuran kemasan pada nama (mis. "5 kg") DIPERTAHANKAN
  /// agar varian barang tidak tertukar; hanya nomor urut/kode depan dibuang.
  static String cleanRowName(String part) {
    var v = part.replaceAll(RegExp(r'[|_]+'), ' ');
    v = v.replaceFirst(RegExp(r'^\s*\d{1,2}[.)]?\s+(?=[A-Za-z])'), '');
    v = v.replaceFirst(RegExp(r'^\s*[A-Za-z]{1,3}[- ]?\d{2,}\s+(?=[A-Za-z])'), '');
    v = v.replaceAll(RegExp(r'\s+'), ' ').trim();
    return v.replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9)]+$'), '');
  }

  static String cleanItemName(String line) {
    var value = line.replaceAll(RegExp(r'\b[A-Za-z]{1,3}[- ]?\d{2,}\b'), ' ');
    value = value.replaceAll(
      RegExp(r'(?:rp\s*)?\d[\d.,]*', caseSensitive: false),
      ' ',
    );
    value = value.replaceAll(
      RegExp(
        r'\b(qty|pcs|pc|dus|box|kg|pack|pak|unit|galon)\b',
        caseSensitive: false,
      ),
      ' ',
    );
    value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return value.replaceAll(RegExp(r'^[^A-Za-z]+|[^A-Za-z0-9)]+$'), '');
  }

  static String guessUnit(String line) {
    final lower = line.toLowerCase();
    if (lower.contains('galon')) return 'galon';
    if (lower.contains('dus') || lower.contains('box')) return 'dus';
    if (lower.contains('kg')) return 'kg';
    if (lower.contains('pack') || lower.contains('pak')) return 'pack';
    return 'pcs';
  }

  static String guessCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('coklat') ||
        lower.contains('chocolate') ||
        lower.contains('kit-kat') ||
        lower.contains('kitkat')) {
      return 'coklat';
    }
    if (RegExp(r'\bair\b').hasMatch(lower) || lower.contains('zam')) {
      return 'air';
    }
    return 'kurma';
  }

  static String guessSupplierName(String text) {
    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((e) => e.trim())
        .where((e) => e.length >= 4)
        .take(5);
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (RegExp(r'\d{5,}').hasMatch(line) ||
          lower.contains('nota') ||
          lower.contains('invoice') ||
          lower.contains('tanggal') ||
          lower.contains('toko makmur')) {
        continue;
      }
      if (RegExp(r'[A-Za-zÀ-ÿ]{3,}').hasMatch(line)) return line;
    }
    return '';
  }

  static DateTime? _buildDate(RegExpMatch m) {
    final day = int.tryParse(m.group(1)!);
    final month = int.tryParse(m.group(2)!);
    var year = int.tryParse(m.group(3)!);
    if (day == null || month == null || year == null) return null;
    if (year < 100) year += 2000;
    if (year < 2020 || year > DateTime.now().year) return null;
    final candidate = DateTime(year, month, day);
    if (candidate.day != day || candidate.month != month) return null;
    return candidate;
  }

  /// Tanggal nota. Tanggal jatuh tempo ("Tanggal Jt") diabaikan; baris
  /// berlabel "Tanggal" diutamakan, selain itu tanggal valid pertama.
  static DateTime? parseDate(String text) {
    final dateRe = RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})');
    final dueRe = RegExp(r'\b(jt|jth|jatuh|tempo)\b', caseSensitive: false);
    final labelRe = RegExp(r'tanggal|tgl|date', caseSensitive: false);
    DateTime? fallback;
    for (final raw in text.split(RegExp(r'[\r\n]+'))) {
      if (dueRe.hasMatch(raw)) continue;
      for (final m in dateRe.allMatches(raw)) {
        final d = _buildDate(m);
        if (d == null) continue;
        if (labelRe.hasMatch(raw)) return d;
        fallback ??= d;
      }
    }
    return fallback;
  }
}
