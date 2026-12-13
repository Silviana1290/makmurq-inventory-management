import 'dart:typed_data';

/// Placeholder non-IO (Web): OCR memakai bytes langsung, tidak perlu file.
/// Lihat receipt_ocr_io.dart untuk implementasi Android/iOS/桌面.
Future<String?> writeOcrTempPng(Uint8List bytes) async => null;

/// Tidak ada file sementara di Web.
Future<void> deleteOcrTempFile(String? path) async {}
