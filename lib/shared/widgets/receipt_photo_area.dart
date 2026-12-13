import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';

/// Membuka pilihan sumber foto (Kamera / Galeri).
/// Mengembalikan null jika pengguna membatalkan.
Future<ImageSource?> showPhotoSourceSheet(BuildContext context) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              'Ambil gambar nota',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.mint,
              child: Icon(
                Icons.photo_camera_outlined,
                color: AppColors.emerald,
              ),
            ),
            title: const Text('Ambil Foto', style: TextStyle(fontSize: 13.5)),
            subtitle: const Text(
              'Kamera belakang',
              style: TextStyle(fontSize: 11),
            ),
            onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppColors.mint,
              child: Icon(
                Icons.photo_library_outlined,
                color: AppColors.emerald,
              ),
            ),
            title: const Text(
              'Unggah dari Galeri',
              style: TextStyle(fontSize: 13.5),
            ),
            subtitle: const Text(
              'Pilih foto nota yang sudah ada',
              style: TextStyle(fontSize: 11),
            ),
            onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Area foto nota: tombol "+" besar (garis putus-putus) untuk ambil foto /
/// unggah gambar, dan pratinjau thumbnail setelah foto terpilih.
class ReceiptPhotoArea extends StatelessWidget {
  const ReceiptPhotoArea({
    super.key,
    required this.bytes,
    required this.busy,
    required this.onPick,
    this.onClear,
    this.onRescan,
    this.hint = 'Tekan + untuk ambil foto atau unggah gambar nota',
    this.compact = false,
  });

  final Uint8List? bytes;
  final bool busy;
  final ValueChanged<ImageSource> onPick;
  final VoidCallback? onClear;

  /// Tombol "Scan ulang" saat foto sudah ada namun teks belum terbaca.
  final VoidCallback? onRescan;
  final String hint;
  final bool compact;

  Future<void> _openPicker(BuildContext context) async {
    final source = await showPhotoSourceSheet(context);
    if (source != null) onPick(source);
  }

  /// Foto nota dibuka layar penuh dengan zoom (pinch) dan geser.
  void _openFullScreen(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (_, animation, _) => FadeTransition(
          opacity: animation,
          child: _ReceiptPhotoViewer(bytes: bytes!),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = compact ? 92.0 : 120.0;

    if (bytes == null) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: busy ? null : () => _openPicker(context),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: busy
                ? AppColors.tinta.withValues(alpha: .25)
                : AppColors.emerald.withValues(alpha: .55),
          ),
          child: SizedBox(
            width: double.infinity,
            height: height,
            child: busy
                ? const Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.emerald.withValues(alpha: .10),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add_a_photo_outlined,
                          color: AppColors.emerald,
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hint,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.tinta,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          SizedBox(
            width: double.infinity,
            height: height,
            // Ketuk thumbnail untuk membuka tampilan layar penuh + zoom —
            // berguna memeriksa foto kecil/panjang sebelum OCR diterapkan.
            child: GestureDetector(
              onTap: () => _openFullScreen(context),
              child: Image.memory(bytes!, fit: BoxFit.cover),
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: Row(
              children: [
                if (onRescan != null)
                  Material(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: busy ? null : onRescan,
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          Icons.refresh,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Material(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: busy ? null : onClear,
                    child: const Padding(
                      padding: EdgeInsets.all(7),
                      child: Icon(Icons.close, size: 16, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (busy)
            Container(
              height: height,
              color: Colors.black26,
              child: const Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tampilan layar penuh foto nota: zoom dengan pinch, geser dengan drag.
class _ReceiptPhotoViewer extends StatelessWidget {
  const _ReceiptPhotoViewer({required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Foto Nota', style: TextStyle(fontSize: 15)),
      ),
      body: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          maxScale: 6,
          child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    const dash = 7.0;
    const gap = 5.0;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      );
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final end = dist + dash < metric.length ? dist + dash : metric.length;
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
