import 'package:flutter/material.dart';

/// Pustaka persamaan matematika murni Flutter (tanpa paket tambahan):
/// pecahan, akar, subskrip/superskrip, dan garis atas — agar rumus EOQ
/// tampil tersusun seperti di buku, bukan teks datar "√( 2DS / H )".
///
/// Contoh:
/// ```dart
/// Eq(children: [
///   Mi('Q', sup: '*'), Mop('='),
///   Sqrt(Frac(Mr([Mn('2'), Mi('D'), Mi('S')]), Mi('H'))),
/// ])
/// ```

/// Ukuran dan warna persamaan; diwariskan ke semua simbol di bawahnya.
class MathScope extends InheritedWidget {
  const MathScope({
    super.key,
    required this.size,
    required this.color,
    required super.child,
  });

  final double size;
  final Color color;

  static MathScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MathScope>() ??
      const MathScope(size: 16, color: Colors.black, child: SizedBox());

  TextStyle style({bool italic = false, double scale = 1}) => TextStyle(
    fontFamily: 'serif',
    fontFamilyFallback: const ['Times New Roman', 'Cambria Math', 'DejaVu Serif'],
    fontSize: size * scale,
    color: color,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    height: 1.15,
  );

  @override
  bool updateShouldNotify(MathScope old) =>
      old.size != size || old.color != color;
}

/// Pembungkus persamaan. Bila melebihi lebar layar, dapat digeser
/// ke samping (tidak overflow).
class Eq extends StatelessWidget {
  const Eq({
    super.key,
    required this.children,
    this.size = 16,
    this.color,
    this.alignment = Alignment.centerLeft,
  });

  final List<Widget> children;
  final double size;
  final Color? color;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? Colors.black;
    return MathScope(
      size: size,
      color: c,
      child: Align(
        alignment: alignment,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Barisan simbol (untuk pembilang, penyebut, atau isi akar).
class Mr extends StatelessWidget {
  const Mr(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: children,
  );
}

/// Simbol dengan subskrip/superskrip opsional.
class _Script extends StatelessWidget {
  const _Script({required this.base, this.sub, this.sup});
  final Widget base;
  final String? sub;
  final String? sup;

  @override
  Widget build(BuildContext context) {
    if (sub == null && sup == null) return base;
    final s = MathScope.of(context);
    Widget small(String t) => Text(t, style: s.style(scale: .68));
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        base,
        if (sup != null && sub != null)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [small(sup!), small(sub!)],
          )
        else if (sup != null)
          Transform.translate(
            offset: Offset(0, -s.size * .36),
            child: small(sup!),
          )
        else
          Transform.translate(
            offset: Offset(0, s.size * .26),
            child: small(sub!),
          ),
      ],
    );
  }
}

/// Variabel / identifier (miring), mis. `Mi('Q', sup: '*')`, `Mi('σ', sub: 'd')`.
class Mi extends StatelessWidget {
  const Mi(this.text, {super.key, this.sub, this.sup});
  final String text;
  final String? sub;
  final String? sup;

  @override
  Widget build(BuildContext context) {
    final s = MathScope.of(context);
    return _Script(
      base: Text(text, style: s.style(italic: true)),
      sub: sub,
      sup: sup,
    );
  }
}

/// Angka, satuan, atau teks tegak, mis. `Mn('365')`, `Mn('LT')`.
class Mn extends StatelessWidget {
  const Mn(this.text, {super.key, this.sub, this.sup});
  final String text;
  final String? sub;
  final String? sup;

  @override
  Widget build(BuildContext context) {
    final s = MathScope.of(context);
    return _Script(base: Text(text, style: s.style()), sub: sub, sup: sup);
  }
}

/// Operator dengan jarak kiri-kanan, mis. `Mop('=')`, `Mop('×')`, `Mop('+')`.
class Mop extends StatelessWidget {
  const Mop(this.op, {super.key});
  final String op;

  @override
  Widget build(BuildContext context) {
    final s = MathScope.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.size * .28),
      child: Text(op, style: s.style()),
    );
  }
}

/// Garis atas (overline), mis. rata-rata d̄ = `Bar(Mi('d'))`.
class Bar extends StatelessWidget {
  const Bar(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = MathScope.of(context);
    return Container(
      padding: const EdgeInsets.only(top: 1),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: s.color, width: 1.1)),
      ),
      child: child,
    );
  }
}

/// Pecahan: pembilang di atas garis, penyebut di bawah.
class Frac extends StatelessWidget {
  const Frac(this.numerator, this.denominator, {super.key});
  final Widget numerator;
  final Widget denominator;

  @override
  Widget build(BuildContext context) {
    final s = MathScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(3, 0, 3, 2),
              child: Center(child: numerator),
            ),
            Container(height: 1.2, color: s.color),
            Padding(
              padding: const EdgeInsets.fromLTRB(3, 2, 3, 0),
              child: Center(child: denominator),
            ),
          ],
        ),
      ),
    );
  }
}

/// Akar kuadrat dengan tanda akar yang menyesuaikan tinggi isinya.
class Sqrt extends StatelessWidget {
  const Sqrt(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = MathScope.of(context);
    return IntrinsicHeight(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: s.size * .75,
            child: CustomPaint(painter: _RadicalPainter(s.color)),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(2, 3, 3, 1),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: s.color, width: 1.2)),
            ),
            child: Center(child: child),
          ),
        ],
      ),
    );
  }
}

class _RadicalPainter extends CustomPainter {
  _RadicalPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.miter;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, h * .58)
      ..lineTo(w * .22, h * .50)
      ..lineTo(w * .52, h - 1)
      ..lineTo(w, .6);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RadicalPainter old) => old.color != color;
}
