import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Menyimpan PNG hasil pra-pemrosesan ke file sementara supaya bisa
/// dibaca Google ML Kit (InputImage.fromFilePath) di Android/iOS.
/// Mengembalikan path file, atau null bila gagal (OCR fallback ke foto asli).
Future<String?> writeOcrTempPng(Uint8List bytes) async {
  try {
    final dir = await getTemporaryDirectory();
    final file = File(
      p.join(dir.path, 'makmurq_ocr_${DateTime.now().millisecondsSinceEpoch}.png'),
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}

/// Menghapus file sementara setelah OCR selesai (best-effort).
Future<void> deleteOcrTempFile(String? path) async {
  if (path == null) return;
  try {
    await File(path).delete();
  } catch (_) {}
}
