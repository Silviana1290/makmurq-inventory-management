import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_button.dart';
import '../../../shared/enums/data_status.dart';
import '../controllers/eoq_controller.dart';
import '../services/eoq_calculator.dart';
import '../services/replenishment_service.dart';
import '../widgets/eoq_equations.dart';
import '../widgets/eoq_help.dart';

class EoqCalculationScreen extends StatefulWidget {
  const EoqCalculationScreen({super.key, required this.payload});
  final EoqPayload payload;

  @override
  State<EoqCalculationScreen> createState() => _EoqCalculationScreenState();
}

class _EoqCalculationScreenState extends State<EoqCalculationScreen> {
  int _selectedStep = 1;

  Widget _inputCard(String label, String value, {bool dark = false}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: dark ? AppColors.emeraldTua : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 9, color: dark ? Colors.white70 : AppColors.cokelatKurma, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: dark ? Colors.white : AppColors.emeraldTua, fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  Widget _flowNode(int number, String label, {bool selected = false, bool last = false}) {
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedStep = number),
        child: Column(children: [
          Row(children: [
            if (number != 1) Expanded(child: Container(height: 2, color: AppColors.emas)),
            Container(
              width: 29, height: 29,
              decoration: BoxDecoration(color: selected ? AppColors.emeraldTua : AppColors.mint, shape: BoxShape.circle, border: Border.all(color: AppColors.emerald, width: selected ? 2 : 1)),
              alignment: Alignment.center,
              child: Text(_nodeLabel(number), style: TextStyle(fontSize: number == 2 ? 8 : 10, fontWeight: FontWeight.w800, color: selected ? Colors.white : AppColors.emeraldTua)),
            ),
            if (!last) Expanded(child: Container(height: 2, color: AppColors.emas)),
          ]),
          const SizedBox(height: 5),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 9, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? AppColors.emeraldTua : AppColors.tinta)),
        ]),
      ),
    );
  }

  String _nodeLabel(int step) => switch (step) { 1 => 'H', 2 => 'Q*', 3 => 'TIC', 4 => 'N', 5 => 'T', _ => 'SS' };

  Widget _validationRow(String label, bool valid, {bool pending = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(pending ? Icons.info_outline : (valid ? Icons.check_circle : Icons.cancel), size: 15, color: pending ? AppColors.cokelatKurma : (valid ? AppColors.emerald : AppColors.terakota)),
          const SizedBox(width: 7),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 10.5))),
          Text(pending ? 'Konfirmasi' : (valid ? 'Valid' : 'Periksa'), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: pending ? AppColors.cokelatKurma : (valid ? AppColors.emerald : AppColors.terakota))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = widget.payload.draft;
    final input = d.toInput();
    final qStar = EoqCalculator.qStar(demand: input.demand, orderCost: input.orderCost, holdingCost: input.holdingCost);
    final h = d.holdingCost;
    final qFinal = EoqCalculator.roundQByRelevantCost(qStarValue: qStar, demand: input.demand, orderCost: input.orderCost, holdingCost: h);
    final orderingCost = (d.demand / qFinal) * d.orderCost;
    final holdingCost = (qFinal / 2) * h;
    final relevantCost = orderingCost + holdingCost;
    final purchaseCost = d.demand * d.itemCost;
    final totalCost = relevantCost + purchaseCost;
    final frequency = d.demand / qFinal;
    final interval = 365 / frequency;
    final reorder = ReplenishmentService.compute(
      dailyMean: d.demandStats?.dailyMean,
      demandStddev: d.demandStats?.stdDevDaily,
      leadTimeDays: (d.leadTimeDays != null && d.leadTimeDays! > 0) ? d.leadTimeDays : null,
      serviceLevel: d.serviceLevel,
    );

    final formulaTitle = switch (_selectedStep) {
      1 => 'H — Biaya simpan',
      2 => 'Q* — Kuantitas pesanan ekonomis',
      3 => 'TIC — Total biaya persediaan',
      4 => 'N — Frekuensi pemesanan',
      5 => 'T — Jarak antar pesanan',
      _ => 'SS & ROP — Stok pengaman dan pesan ulang',
    };
    final formulaText = switch (_selectedStep) {
      1 => 'H = C × i\nH = ${CurrencyFormatter.rp(d.itemCost.round())} × ${(d.holdingRate * 100).toStringAsFixed(1)}%\nH = ${CurrencyFormatter.rp(h.round())} per unit/tahun',
      2 => 'Q* = √(2 × D × S ÷ H)\nQ* = √(2 × ${d.demand.toStringAsFixed(2)} × ${d.orderCost.toStringAsFixed(0)} ÷ ${h.toStringAsFixed(0)})\nQ* = ${qStar.toStringAsFixed(2)} ${d.item.unit}\nQ final = $qFinal ${d.item.unit} (biaya relevan terendah)',
      3 => 'TIC = (D ÷ Q × S) + (Q ÷ 2 × H) + (D × C)\nBiaya pesan = ${CurrencyFormatter.rp(orderingCost.round())}\nBiaya simpan = ${CurrencyFormatter.rp(holdingCost.round())}\nBiaya beli = ${CurrencyFormatter.rp(purchaseCost.round())}\nTIC = ${CurrencyFormatter.rp(totalCost.round())}',
      4 => 'N = D ÷ Q\nN = ${d.demand.toStringAsFixed(2)} ÷ $qFinal\nN = ${frequency.toStringAsFixed(2)} kali/tahun',
      5 => 'T = 365 ÷ N\nT = 365 ÷ ${frequency.toStringAsFixed(2)}\nT = ${interval.toStringAsFixed(1)} hari antar pesanan',
      _ => reorder == null
          ? 'SS dan ROP belum dapat dihitung. Lengkapi data penjualan harian, lead time, dan tingkat layanan.'
          : 'SS = Z × σd × √LT\nSS = ${reorder.safetyStock} ${d.item.unit}\nROP = (d̄ × LT) + SS\nROP = (${reorder.dailyMean.toStringAsFixed(2)} × ${reorder.leadTimeDays}) + ${reorder.safetyStock}\nROP = ${reorder.reorderPoint} ${d.item.unit}',
    };

    return Scaffold(
      appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Perhitungan EOQ'), Text(d.item.name, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w400))]), actions: const [EoqHelpButton()]),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 16), children: [
        const Text('RINGKASAN INPUT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8, color: AppColors.cokelatKurma)),
        const SizedBox(height: 7),
        Row(children: [
          _inputCard('D', '${d.demand.toStringAsFixed(0)} ${d.item.unit}/thn'), const SizedBox(width: 6),
          _inputCard('S', CurrencyFormatter.rp(d.orderCost.round())), const SizedBox(width: 6),
          _inputCard('C', CurrencyFormatter.rp(d.itemCost.round())),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          _inputCard('i', '${(d.holdingRate * 100).toStringAsFixed(0)}% /tahun'), const SizedBox(width: 6),
          _inputCard('H', CurrencyFormatter.rp(h.round()), dark: true),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: AppColors.pasir, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.emas)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('RUMUS EOQ', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.cokelatKurma, letterSpacing: .8)),
            const SizedBox(height: 5),
            Center(child: EoqEquations.qStarSteps(demand: d.demand, orderCost: d.orderCost, holdingCost: h, qStarValue: qStar, color: AppColors.emeraldTua, resultColor: AppColors.emerald)),
            Center(child: Text('Q* = ${qStar.toStringAsFixed(2)} ${d.item.unit}  •  Rekomendasi $qFinal', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.emeraldTua))),
          ]),
        ),
        const SizedBox(height: 14),
        const Text('ALUR PERHITUNGAN', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8, color: AppColors.cokelatKurma)),
        const SizedBox(height: 9),
        Row(children: [
          _flowNode(1, 'Biaya simpan', selected: _selectedStep == 1),
          _flowNode(2, 'EOQ', selected: _selectedStep == 2),
          _flowNode(3, 'Total biaya', selected: _selectedStep == 3),
          _flowNode(4, 'Frekuensi', selected: _selectedStep == 4),
          _flowNode(5, 'Interval', selected: _selectedStep == 5, last: true),
        ]),
        const SizedBox(height: 9),
        if (reorder != null) Center(child: GestureDetector(onTap: () => setState(() => _selectedStep = 6), child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6), decoration: BoxDecoration(color: _selectedStep == 6 ? AppColors.emeraldTua : AppColors.mint, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.emerald)), child: Text('SS  →  ROP', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _selectedStep == 6 ? Colors.white : AppColors.emeraldTua))))),
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: AppColors.pasir)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(formulaTitle, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.emeraldTua))), const Icon(Icons.touch_app_outlined, size: 15, color: AppColors.cokelatKurma)]),
          const SizedBox(height: 8),
          SelectableText(formulaText, style: const TextStyle(fontSize: 11, height: 1.55, color: AppColors.tinta)),
          if (_selectedStep == 6 && reorder != null) ...[
            const Divider(height: 16),
            EoqEquations.reorderSteps(z: reorder.z, sigma: reorder.demandStddev, leadTime: reorder.leadTimeDays, safetyStockValue: reorder.safetyStock, dailyMeanValue: reorder.dailyMean, reorderPointValue: reorder.reorderPoint, color: AppColors.tinta, resultColor: AppColors.emerald),
          ],
        ])),
        const SizedBox(height: 13),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('VALIDASI', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .7)),
          const SizedBox(height: 5),
          _validationRow('D, S, C, i > 0', d.demand > 0 && d.orderCost >= 0 && d.itemCost > 0 && d.holdingRate > 0),
          _validationRow('Data satuan konsisten (${d.item.unit})', d.item.unit.isNotEmpty),
          _validationRow('Sumber parameter tersedia', true),
          _validationRow('Lead time, SS dan ROP', reorder != null, pending: reorder == null),
        ])),
        const SizedBox(height: 9),
        if (d.overallStatus != DataStatus.faktual)
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.pasir, borderRadius: BorderRadius.circular(10)), child: const Text('Beberapa parameter perlu dikonfirmasi. Hasil ditandai sebagai simulasi.', style: TextStyle(fontSize: 10, height: 1.35))),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: AppButton(label: 'KEMBALI', icon: Icons.arrow_back, type: AppButtonType.secondary, onPressed: () => context.pop())),
          const SizedBox(width: 9),
          Expanded(child: AppButton(label: 'HITUNG EOQ', icon: Icons.calculate, onPressed: () {
            final result = EoqCalculator.calculate(input, actualQty: d.actualQty);
            final finalReorder = ReplenishmentService.compute(dailyMean: d.demandStats?.dailyMean, demandStddev: d.demandStats?.stdDevDaily, leadTimeDays: (d.leadTimeDays != null && d.leadTimeDays! > 0) ? d.leadTimeDays : null, serviceLevel: d.serviceLevel);
            context.pushReplacement('/eoq/result', extra: EoqPayload(draft: d, result: result, reorder: finalReorder));
          })),
        ]),
      ]),
    );
  }
}
