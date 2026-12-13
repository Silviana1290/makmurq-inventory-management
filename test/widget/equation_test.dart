import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/eoq/widgets/eoq_equations.dart';
import 'package:makmurq/shared/widgets/math_equation.dart';

void main() {
  testWidgets('Persamaan Q* tampil tanpa overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              EoqEquations.qStar(),
              EoqEquations.tic(),
              EoqEquations.stdDev(),
              EoqEquations.qStarSteps(
                demand: 113,
                orderCost: 17582,
                holdingCost: 42000,
                qStarValue: 9.73,
              ),
              EoqEquations.reorderSteps(
                z: 1.65,
                sigma: 1.5,
                leadTime: 4,
                safetyStockValue: 5,
                dailyMeanValue: 3.3,
                reorderPointValue: 19,
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(Frac), findsWidgets);
    expect(find.byType(Sqrt), findsWidgets);
  });

  test('Setiap topik rumus punya persamaan', () {
    for (final id in ['h', 'q', 'tic', 'n', 't', 'stat', 'ss', 'rop']) {
      expect(eoqEquationFor(id), isNotNull, reason: id);
    }
    expect(eoqEquationFor('alur'), isNull);
  });
}
