part of 'purchase_form_screen.dart';

/// Motif bintang khatam halus sesuai panduan desain Toko Makmur.
class _BintangKhatamPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.emas.withValues(alpha: .16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    const step = 34.0;
    for (double y = 12; y < size.height; y += step) {
      for (double x = 12; x < size.width; x += step) {
        final path = Path();
        for (int i = 0; i < 16; i++) {
          final angle = -math.pi / 2 + i * math.pi / 8;
          final radius = i.isEven ? 6.0 : 3.0;
          final point = Offset(
            x + math.cos(angle) * radius,
            y + math.sin(angle) * radius,
          );
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Kisi berlian emas untuk ringkasan nominal, mengikuti status Simulasi.
class _KisiBerlianPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.emas.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    const step = 18.0;
    for (double x = -size.height; x < size.width; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
    // Titik bintang emas di atas kisi sebagai tekstur informasi sekunder.
    final dots = Paint()..color = AppColors.emas.withValues(alpha: .24);
    for (double y = 9; y < size.height; y += 18) {
      for (double x = 9; x < size.width; x += 18) {
        canvas.drawCircle(Offset(x, y), 1.0, dots);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sisik lengkung sebagai pembatas lembut antarkelompok formulir.
class _SisikLengkungPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.hijauSegar.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    const width = 16.0;
    for (double x = 0; x < size.width + width; x += width) {
      final path = Path()
        ..moveTo(x, size.height)
        ..quadraticBezierTo(
          x + width / 2,
          -size.height * .6,
          x + width,
          size.height,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Daun kurma kecil sebagai aksen pada judul rincian barang.
class _DaunKurmaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stem = Paint()
      ..color = AppColors.cokelatKurma
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final leaf = Paint()
      ..color = AppColors.hijauSegar.withValues(alpha: .8)
      ..style = PaintingStyle.fill;
    final center = Offset(size.width / 2, size.height * .88);
    canvas.drawLine(center, Offset(size.width / 2, size.height * .12), stem);
    for (int i = 0; i < 4; i++) {
      final y = size.height * (.25 + i * .15);
      final side = i.isEven ? -1.0 : 1.0;
      final path = Path()
        ..moveTo(size.width / 2, y + 3)
        ..quadraticBezierTo(
          size.width / 2 + side * 13,
          y - 5,
          size.width / 2 + side * 10,
          y - 1,
        )
        ..quadraticBezierTo(
          size.width / 2 + side * 5,
          y + 5,
          size.width / 2,
          y + 3,
        )
        ..close();
      canvas.drawPath(path, leaf);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
