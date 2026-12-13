import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

/// OCR untuk Flutter Web memakai Tesseract.js (jalan di browser, tanpa
/// server). Skrip dimuat otomatis dari CDN saat pertama kali dipakai,
/// jadi TIDAK perlu mengubah web/index.html. Butuh internet pada scan
/// pertama (skrip + data bahasa sekitar beberapa MB, lalu di-cache browser).
const _scriptUrl =
    'https://cdn.jsdelivr.net/npm/tesseract.js@5.1.1/dist/tesseract.min.js';

Future<void>? _loading;

Future<void> _ensureLoaded() {
  if (globalContext.has('Tesseract')) return Future<void>.value();
  return _loading ??= _inject();
}

Future<void> _inject() {
  final completer = Completer<void>();
  final document = globalContext.getProperty<JSObject>('document'.toJS);
  final script = document.callMethod<JSObject>(
    'createElement'.toJS,
    'script'.toJS,
  );
  script['src'] = _scriptUrl.toJS;
  script['async'] = true.toJS;
  script['onload'] = (() {
    if (!completer.isCompleted) completer.complete();
  }).toJS;
  script['onerror'] = (() {
    _loading = null;
    if (!completer.isCompleted) {
      completer.completeError(
        StateError('mesin OCR tidak dapat dimuat (periksa koneksi internet)'),
      );
    }
  }).toJS;
  final head = document.getProperty<JSObject>('head'.toJS);
  head.callMethod<JSAny?>('appendChild'.toJS, script);
  return completer.future;
}

String _mimeOf(Uint8List bytes) {
  if (bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50) {
    return 'image/png';
  }
  if (bytes.length > 4 && bytes[0] == 0x52 && bytes[1] == 0x49) {
    return 'image/webp';
  }
  return 'image/jpeg';
}

/// Membaca teks dari foto nota. Mengembalikan teks mentah per baris.
Future<String> recognizeOnWeb(Uint8List bytes) async {
  await _ensureLoaded().timeout(const Duration(seconds: 30));
  final tesseract = globalContext.getProperty<JSObject>('Tesseract'.toJS);

  final worker = await tesseract
      .callMethod<JSPromise<JSObject>>('createWorker'.toJS, 'eng'.toJS)
      .toDart;
  try {
    // PSM 6 = satu blok teks seragam: paling cocok untuk baris nota/tabel.
    final params = JSObject();
    params['tessedit_pageseg_mode'] = '6'.toJS;
    params['preserve_interword_spaces'] = '1'.toJS;
    await worker
        .callMethod<JSPromise<JSAny?>>('setParameters'.toJS, params)
        .toDart;

    final dataUrl = 'data:${_mimeOf(bytes)};base64,${base64Encode(bytes)}';
    final result = await worker
        .callMethod<JSPromise<JSObject>>('recognize'.toJS, dataUrl.toJS)
        .toDart;
    final data = result.getProperty<JSObject>('data'.toJS);
    return data.getProperty<JSString>('text'.toJS).toDart;
  } finally {
    try {
      await worker.callMethod<JSPromise<JSAny?>>('terminate'.toJS).toDart;
    } catch (_) {
      // Gagal menutup worker tidak boleh menggagalkan hasil baca.
    }
  }
}
