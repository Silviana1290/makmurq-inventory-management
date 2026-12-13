import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makmurq/features/eoq/services/replenishment_service.dart';
import 'package:makmurq/features/eoq/services/seasonal_excel_export.dart';
import 'package:makmurq/features/eoq/services/seasonal_plan_service.dart';

void main() {
  final hist = [8, 15, 24, 9, 11, 18, 16, 8, 7, 8, 9, 12];
  final plan = SeasonalPlanService.build(
    periods: [
      for (var i = 0; i < 12; i++)
        DemandPeriod(
          label: '2025-${(i + 1).toString().padLeft(2, '0')}',
          qty: hist[i],
        ),
    ],
    annualDemand: 145,
    q: 18,
  )!;
  final now = DateTime(2026, 12, 10);

  test('nilai di Excel sama dengan prediksi aplikasi', () {
    final xml = SeasonalExcelExport.sheetXml(
      plan: plan,
      itemCode: 'K001',
      itemName: 'Kurma Libya Madu 5 kg',
      unit: 'dus',
      period: '2026',
      now: now,
    );
    for (var i = 0; i < 12; i++) {
      final m = plan.months[i];
      final r = 11 + i;
      expect(xml, contains('<c r="F$r" s="${m.isPeak ? 8 : 4}"><f>E$r*C$r</f>'
          '<v>${m.forecast}</v></c>'));
      expect(xml, contains('<v>${m.orders}</v></c>'));
    }
    expect(plan.surplusBalanced, isTrue);
    expect(plan.totalOrders, 9);
  });

  test('berkas xlsx berisi bagian wajib', () {
    final bytes = SeasonalExcelExport.build(
      plan: plan,
      itemCode: 'K001',
      itemName: 'Kurma',
      unit: 'dus',
      period: '2026',
      now: now,
    );
    final names = ZipDecoder().decodeBytes(bytes).files.map((f) => f.name);
    expect(names, containsAll([
      '[Content_Types].xml',
      'xl/workbook.xml',
      'xl/styles.xml',
      'xl/worksheets/sheet1.xml',
    ]));
  });
}
