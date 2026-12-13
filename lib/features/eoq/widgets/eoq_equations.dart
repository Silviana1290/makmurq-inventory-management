import 'package:flutter/material.dart';

import '../../../shared/widgets/math_equation.dart';

/// Kumpulan persamaan EOQ yang ditata rapi (pecahan, akar, subskrip).
/// Penomoran mengikuti laporan: (2.1) H, (2.2) Q*, (2.3) TIC, (2.4) N, T,
/// (2.5) SS, (2.6) ROP.
class EoqEquations {
  EoqEquations._();

  static Widget _row(
    List<Widget> items, {
    double size = 18,
    Color? color,
  }) => Eq(size: size, color: color, children: items);

  static Widget _num(double v, {int digits = 2}) =>
      Mn(v.toStringAsFixed(digits));

  /// Bilangan bulat tanpa desimal, selain itu 2 desimal.
  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// H = C × i
  static Widget holding({double size = 18, Color? color}) => _row(
    [const Mi('H'), const Mop('='), const Mi('C'), const Mop('×'), const Mi('i')],
    size: size,
    color: color,
  );

  /// Q* = √(2DS / H)
  static Widget qStar({double size = 20, Color? color}) => _row(
    [
      const Mi('Q', sup: '*'),
      const Mop('='),
      Sqrt(
        Frac(
          const Mr([Mn('2'), Mi('D'), Mi('S')]),
          const Mi('H'),
        ),
      ),
    ],
    size: size,
    color: color,
  );

  /// TIC = (D/Q)·S + (Q/2)·H + D·C
  static Widget tic({double size = 18, Color? color}) => _row(
    [
      const Mn('TIC'),
      const Mop('='),
      Frac(const Mi('D'), const Mi('Q')),
      const Mop('×'),
      const Mi('S'),
      const Mop('+'),
      Frac(const Mi('Q'), const Mn('2')),
      const Mop('×'),
      const Mi('H'),
      const Mop('+'),
      const Mi('D'),
      const Mop('×'),
      const Mi('C'),
    ],
    size: size,
    color: color,
  );

  /// N = D / Q
  static Widget frequency({double size = 18, Color? color}) => _row(
    [const Mi('N'), const Mop('='), Frac(const Mi('D'), const Mi('Q'))],
    size: size,
    color: color,
  );

  /// T = 365 / N
  static Widget interval({double size = 18, Color? color}) => _row(
    [const Mi('T'), const Mop('='), Frac(const Mn('365'), const Mi('N'))],
    size: size,
    color: color,
  );

  /// d̄ = Σd_t / n
  static Widget dailyMean({double size = 18, Color? color}) => _row(
    [
      const Bar(Mi('d')),
      const Mop('='),
      Frac(const Mr([Mn('Σ'), Mi('d', sub: 't')]), const Mi('n')),
    ],
    size: size,
    color: color,
  );

  /// σ_d = √( Σ(d_t − d̄)² / (n − 1) )
  static Widget stdDev({double size = 18, Color? color}) => _row(
    [
      const Mi('σ', sub: 'd'),
      const Mop('='),
      Sqrt(
        Frac(
          const Mr([
            Mn('Σ'),
            Mn('('),
            Mi('d', sub: 't'),
            Mop('−'),
            Bar(Mi('d')),
            Mn(')', sup: '2'),
          ]),
          const Mr([Mi('n'), Mop('−'), Mn('1')]),
        ),
      ),
    ],
    size: size,
    color: color,
  );

  /// SS = Z × σ_d × √LT
  static Widget safetyStock({double size = 18, Color? color}) => _row(
    [
      const Mn('SS'),
      const Mop('='),
      const Mi('Z'),
      const Mop('×'),
      const Mi('σ', sub: 'd'),
      const Mop('×'),
      const Sqrt(Mn('LT')),
    ],
    size: size,
    color: color,
  );

  /// ROP = d̄ × LT + SS
  static Widget reorderPoint({double size = 18, Color? color}) => _row(
    [
      const Mn('ROP'),
      const Mop('='),
      const Bar(Mi('d')),
      const Mop('×'),
      const Mn('LT'),
      const Mop('+'),
      const Mn('SS'),
    ],
    size: size,
    color: color,
  );

  /// Langkah Q*: rumus → angka disubstitusi → hasil.
  static Widget qStarSteps({
    required double demand,
    required double orderCost,
    required double holdingCost,
    required double qStarValue,
    Color? color,
    Color? resultColor,
  }) {
    final radicand = 2 * demand * orderCost / holdingCost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        qStar(size: 20, color: color),
        const SizedBox(height: 10),
        _row(
          [
            const Mi('Q', sup: '*'),
            const Mop('='),
            Sqrt(
              Frac(
                Mr([
                  const Mn('2'),
                  const Mop('×'),
                  Mn(_fmt(demand)),
                  const Mop('×'),
                  Mn(_fmt(orderCost)),
                ]),
                Mn(_fmt(holdingCost)),
              ),
            ),
          ],
          size: 16,
          color: color,
        ),
        const SizedBox(height: 10),
        _row(
          [
            const Mi('Q', sup: '*'),
            const Mop('='),
            Sqrt(Mn(radicand.toStringAsFixed(2))),
            const Mop('='),
            Mn(qStarValue.toStringAsFixed(2)),
          ],
          size: 16,
          color: resultColor ?? color,
        ),
      ],
    );
  }

  /// SS dan ROP dengan angka tersubstitusi.
  static Widget reorderSteps({
    required double z,
    required double sigma,
    required int leadTime,
    required int safetyStockValue,
    required double dailyMeanValue,
    required int reorderPointValue,
    Color? color,
    Color? resultColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        safetyStock(size: 16, color: color),
        const SizedBox(height: 6),
        _row(
          [
            const Mn('SS'),
            const Mop('='),
            Mn(z.toString()),
            const Mop('×'),
            _num(sigma),
            const Mop('×'),
            Sqrt(Mn('$leadTime')),
            const Mop('='),
            Mn('$safetyStockValue'),
          ],
          size: 15,
          color: resultColor ?? color,
        ),
        const SizedBox(height: 12),
        reorderPoint(size: 16, color: color),
        const SizedBox(height: 6),
        _row(
          [
            const Mn('ROP'),
            const Mop('='),
            _num(dailyMeanValue),
            const Mop('×'),
            Mn('$leadTime'),
            const Mop('+'),
            Mn('$safetyStockValue'),
            const Mop('='),
            Mn('$reorderPointValue'),
          ],
          size: 15,
          color: resultColor ?? color,
        ),
      ],
    );
  }
}

/// Persamaan untuk topik bantuan tertentu; null bila topik tidak punya
/// rumus tunggal (mis. 'alur' atau 'status').
Widget? eoqEquationFor(String topicId, {Color? color}) {
  switch (topicId) {
    case 'h':
      return EoqEquations.holding(color: color);
    case 'q':
      return EoqEquations.qStar(color: color);
    case 'tic':
      return EoqEquations.tic(color: color);
    case 'n':
      return EoqEquations.frequency(color: color);
    case 't':
      return EoqEquations.interval(color: color);
    case 'stat':
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EoqEquations.dailyMean(color: color),
          const SizedBox(height: 10),
          EoqEquations.stdDev(color: color),
        ],
      );
    case 'ss':
      return EoqEquations.safetyStock(color: color);
    case 'rop':
      return EoqEquations.reorderPoint(color: color);
  }
  return null;
}
