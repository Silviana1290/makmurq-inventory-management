import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Kumpulan motif geometris Islami sesuai dokumen Desain Antarmuka
/// Berwarna (gambar A.1 / tabel 2.2): bintang khatam, kisi berlian,
/// sisik lengkung, titik bintang, dan daun kurma.
class MotifKhatamPainter extends CustomPainter {
  const MotifKhatamPainter({this.color, this.step = 34.0, this.radius = 6.0});

  final Color? color;
  final double step;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color ?? AppColors.emas.withValues(alpha: .16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (double y = step / 2 + 4; y < size.height; y += step) {
      for (double x = step / 2 + 4; x < size.width; x += step) {
        final path = Path();
        for (int i = 0; i < 16; i++) {
          final angle = -math.pi / 2 + i * math.pi / 8;
          final r = i.isEven ? radius : radius / 2;
          final point = Offset(
            x + math.cos(angle) * r,
            y + math.sin(angle) * r,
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

class MotifKisiBerlianPainter extends CustomPainter {
  const MotifKisiBerlianPainter({this.color, this.step = 18.0});

  final Color? color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color ?? AppColors.emas.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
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
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sisik lengkung (lengkung mihrab) — pembatas lembut area hero ke konten.
class MotifSisikPainter extends CustomPainter {
  const MotifSisikPainter({this.color, this.width = 16.0, this.filled = true});

  final Color? color;
  final double width;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    if (filled) {
      final fill = Paint()..color = color ?? AppColors.emeraldTua;
      for (double x = -width; x < size.width + width; x += width) {
        final path = Path()
          ..moveTo(x, 0)
          ..quadraticBezierTo(x + width / 2, size.height * 1.9, x + width, 0)
          ..close();
        canvas.drawPath(path, fill);
      }
      return;
    }
    final paint = Paint()
      ..color = color ?? AppColors.hijauSegar.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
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

/// Titik bintang emas (penanda batang grafik / strip sekunder).
class MotifTitikBintangPainter extends CustomPainter {
  const MotifTitikBintangPainter({this.color, this.step = 9.0});

  final Color? color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final dots = Paint()
      ..color = color ?? AppColors.emas.withValues(alpha: .24);
    for (double y = step; y < size.height; y += step) {
      for (double x = step; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dots);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Daun kurma kecil — aksen judul section / pembatas tipis.
class MotifDaunKurmaPainter extends CustomPainter {
  const MotifDaunKurmaPainter();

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

/// Kartu berlatar gradasi emerald dengan tekstur bintang khatam —
// dipakai untuk hero Login, kartu kunci Dashboard, dan banner EOQ.
class MotifHeroEmerald extends StatelessWidget {
  const MotifHeroEmerald({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.all(16),
    this.gradient = const LinearGradient(
      colors: [AppColors.emeraldTua, AppColors.emerald, AppColors.hijauSegar],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: AppColors.emas.withValues(alpha: .55),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: .18),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: MotifKhatamPainter(
                color: AppColors.emas.withValues(alpha: .14),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Pita ornamen tipis (garis dengan bintang khatam di tengah) —
/// penutup/pembuka section seperti pita pada dokumen.
class OrnamentRibbon extends StatelessWidget {
  const OrnamentRibbon({
    super.key,
    this.height = 14,
    this.margin = EdgeInsets.zero,
  });

  final double height;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: SizedBox(
        height: height,
        child: CustomPaint(
          painter: _RibbonPainter(),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = AppColors.emas.withValues(alpha: .6)
      ..strokeWidth = 1.2;
    final cy = size.height / 2;
    final r = size.height * .38;
    final cx = size.width / 2;
    canvas.drawLine(Offset(0, cy), Offset(cx - r * 1.6, cy), line);
    canvas.drawLine(Offset(cx + r * 1.6, cy), Offset(size.width, cy), line);
    final path = Path();
    for (int i = 0; i < 16; i++) {
      final angle = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : r / 2;
      final point = Offset(
        cx + math.cos(angle) * rr,
        cy + math.sin(angle) * rr,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.emerald.withValues(alpha: .12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
