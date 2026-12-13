import 'dart:typed_data';

/// Platform non-Web: OCR ditangani ML Kit di receipt_scan_service.dart,
/// jadi fungsi ini tidak dipakai dan mengembalikan teks kosong.
Future<String> recognizeOnWeb(Uint8List bytes) async => '';
