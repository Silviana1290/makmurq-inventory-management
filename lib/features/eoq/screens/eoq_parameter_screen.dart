import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/item_model.dart';
import '../../../data/repositories/eoq_repository.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/enums/data_status.dart';
import '../../../shared/widgets/data_status_chip.dart';
import '../controllers/eoq_controller.dart';
import '../services/replenishment_service.dart';
import '../widgets/eoq_help.dart';

class EoqParameterScreen extends ConsumerStatefulWidget {
  const EoqParameterScreen({super.key, this.itemId});
  final int? itemId;

  @override
  ConsumerState<EoqParameterScreen> createState() => _EoqParameterScreenState();
}

class _EoqParameterScreenState extends ConsumerState<EoqParameterScreen> {
  List<ItemModel> _items = [];
  ItemModel? _item;
  EoqSuggestions? _sug;
  final _periodCtrl = TextEditingController(
    text: DateFormatter.monthYear(DateTime.now()),
  );
  final _dCtrl = TextEditingController();
  final _sCtrl = TextEditingController();
  final _iCtrl = TextEditingController(text: '20');
  // Revisi penguji no. 3: lead time & tingkat layanan (SS / ROP).
  // Dibiarkan KOSONG oleh desain — angka 3 hari / 95% adalah asumsi dan
  // tidak boleh menjadi nilai awal. Baru terisi setelah wawancara
  // pengelola & catatan pemasok (catatan 6 subbab 4.4.5).
  final _ltCtrl = TextEditingController();
  int? _serviceLevel;
  // Revisi penguji no. 1: rincian komponen biaya pemesanan.
  final _ongkirCtrl = TextEditingController();
  final _komunikasiCtrl = TextEditingController();
  final _pengelolaanCtrl = TextEditingController();
  final _adminCtrl = TextEditingController();
  final _lainCtrl = TextEditingController();
  // Revisi semhas no. 1: persentase tambahan pada biaya akhir.
  final _persenCtrl = TextEditingController(text: '0');
  final DataStatus _dStatus = DataStatus.faktual;
  final DataStatus _sStatus = DataStatus.faktual;
  final DataStatus _cStatus = DataStatus.faktual;
  DataStatus _iStatus = DataStatus.faktual;
  DataStatus _ltStatus = DataStatus.faktual;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final items = await ref.read(itemRepositoryProvider).getAll();
      if (!mounted) return;
      final item = items.isEmpty
          ? null
          : (widget.itemId == null
                ? items.first
                : items.firstWhere(
                    (e) => e.id == widget.itemId,
                    orElse: () => items.first,
                  ));
      EoqSuggestions? sug;
      if (item != null) {
        sug = await ref.read(eoqRepositoryProvider).suggest(item.id!);
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _item = item;
        _sug = sug;
        _dCtrl.text = '${sug?.demand ?? 0}';
        _sCtrl.text = '${sug?.orderCost ?? 0}';
        _loading = false;
      });
    });
  }

  double get _c => (_item?.purchasePrice ?? 0).toDouble();
  int _num(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;
  int get _sSubtotal =>
      _num(_ongkirCtrl) +
      _num(_komunikasiCtrl) +
      _num(_pengelolaanCtrl) +
      _num(_adminCtrl) +
      _num(_lainCtrl);
  double get _sPercent {
    final v = double.tryParse(_persenCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    return v < 0 ? 0 : v;
  }
  int get _sPercentValue => (_sSubtotal * _sPercent / 100).round();
  /// S akhir = subtotal komponen + persentase tambahan.
  int get _sTotal => _sSubtotal + _sPercentValue;
  ReorderModel? get _reorderPreview {
    final stats = _sug?.demandStats;
    if (_ltStatus != DataStatus.faktual || stats == null || stats.dailyMean <= 0) return null;
    final lt = int.tryParse(_ltCtrl.text.trim());
    return ReplenishmentService.compute(
      dailyMean: stats.dailyMean,
      demandStddev: stats.stdDevDaily,
      leadTimeDays: (lt != null && lt > 0) ? lt : null,
      serviceLevel: _serviceLevel,
    );
  }

  double get _i =>
      (double.tryParse(_iCtrl.text.replaceAll(',', '.')) ?? 0) / 100;
  double get _h => _c * _i;

  Widget _step({
    required int no,
    required String title,
    required Widget child,
    required DataStatus status,
    required ValueChanged<DataStatus> onStatus,
    String? hint,
    String? helpTopic,
    bool showStatusToggle = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: AppColors.emerald,
                child: Text(
                  '$no',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
              if (helpTopic != null) EoqHelpIcon(topicId: helpTopic),
              if (!showStatusToggle) ...[
                const SizedBox(width: 4),
                DataStatusChip(status: status, small: true),
              ],
            ],
          ),
          const SizedBox(height: 10),
          child,
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.tinta,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (showStatusToggle)
            Row(
              children: [
                Text(
                  'FAKTUAL',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: status == DataStatus.faktual
                        ? AppColors.emeraldTua
                        : AppColors.tinta.withValues(alpha: .5),
                  ),
                ),
                const Spacer(),
                Switch(
                  // Posisi kiri = Faktual, posisi kanan = Perlu Konfirmasi.
                  value: status == DataStatus.perluKonfirmasi,
                  activeThumbColor: AppColors.cokelatKurma,
                  activeTrackColor: AppColors.pasir,
                  inactiveThumbColor: AppColors.emerald,
                  inactiveTrackColor: AppColors.mint,
                  onChanged: (needsConfirmation) => onStatus(
                    needsConfirmation
                        ? DataStatus.perluKonfirmasi
                        : DataStatus.faktual,
                  ),
                ),
                const Spacer(),
                Text(
                  'PERLU KONFIRMASI',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: status == DataStatus.perluKonfirmasi
                        ? AppColors.cokelatKurma
                        : AppColors.tinta.withValues(alpha: .5),
                  ),
                ),
              ],
            ),

        ],
      ),
    );
  }

  Widget _costField(String label, TextEditingController c) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: c,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        prefixText: 'Rp ',
        isDense: true,
      ),
      onChanged: (_) => setState(() {}),
    ),
  );

  /// Revisi penguji no. 2: pratinjau fluktuasi penjualan & no. 3: SS/ROP.
  Widget _fluctuationPreview() {
    final stats = _sug?.demandStats;
    if (stats == null || stats.dailyMean <= 0) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.pasir,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          'Belum ada data penjualan harian. Catat penjualan agar d̄ dan σ_d dapat dihitung untuk SS dan ROP.',
          style: TextStyle(fontSize: 11),
        ),
      );
    }
    final r = _reorderPreview;
    final busy = stats.flaggedPeriods;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'd̄ = ${stats.dailyMean.toStringAsFixed(2)}/hari • σ_d = ${stats.stdDevDaily.toStringAsFixed(2)}'
            '${stats.movingAverage != null ? ' • MA-3 bulan = ${stats.movingAverage!.toStringAsFixed(1)}' : ''}',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
          if (stats.statsArePreliminary)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Data variasi sementara (${stats.months} bulan); 6 bulan atau lebih lebih stabil.',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.terakota,
                ),
              ),
            ),
          if (busy.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Periode dengan penjualan tidak biasa: ${busy.map((e) => e.label).join(', ')}',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.terakota,
                ),
              ),
            ),
          if (_serviceLevel == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Pilih tingkat layanan untuk menghitung SS dan ROP.',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.terakota,
                ),
              ),
            )
          else if (r == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Isi lead time untuk menghitung SS dan ROP.',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.terakota,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'PRATINJAU: SS = ${r.safetyStock} ${_item?.unit ?? ''} • ROP = ${r.reorderPoint} ${_item?.unit ?? ''} '
                '(Z = ${r.z} pada layanan ${r.serviceLevel}%, LT = ${r.leadTimeDays} hari)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.emerald,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _next() {
    final d = double.tryParse(_dCtrl.text) ?? 0;
    if (_item == null || d <= 0 || _c <= 0 || _i <= 0 || _sTotal < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lengkapi parameter: D > 0, C > 0, i > 0, S ≥ 0.'),
        ),
      );
      return;
    }
    final ltRaw = int.tryParse(_ltCtrl.text.trim());
    final lt = (ltRaw != null && ltRaw > 0) ? ltRaw : null;
    if (lt != null && (_sug?.demandStats?.dailyMean ?? 0) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada data penjualan harian untuk menghitung SS/ROP. '
            'Lead time diabaikan dulu; catat penjualan di Mutasi Stok.',
          ),
        ),
      );
    }
    context.push(
      '/eoq/calculation',
      extra: EoqPayload(
        draft: EoqDraft(
          item: _item!,
          period: _periodCtrl.text.trim(),
          demand: d,
          orderCost: _sTotal.toDouble(),
          itemCost: _c,
          holdingRate: _i,
          demandStatus: _dStatus,
          orderCostStatus: _sStatus,
          itemCostStatus: _cStatus,
          holdingRateStatus: _iStatus,
          actualQty: _sug?.actualQtyPerOrder,
          leadTimeDays: _ltStatus == DataStatus.faktual ? lt : null,
          serviceLevel: _serviceLevel,
          demandStats: _sug?.demandStats,
          costShipping: _num(_ongkirCtrl),
          costCommunication: _num(_komunikasiCtrl),
          costHandling: _num(_pengelolaanCtrl),
          costAdmin: _num(_adminCtrl),
          costOther: _num(_lainCtrl),
          costPercent: _sPercent,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: LoadingView());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parameter EOQ'),
        actions: const [EoqHelpButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            initialValue: _item?.id,
            decoration: const InputDecoration(labelText: 'Barang'),
            items: _items
                .map(
                  (e) => DropdownMenuItem(
                    value: e.id,
                    child: Text(
                      '${e.code} • ${e.name}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) async {
              final item = _items.firstWhere((e) => e.id == v);
              final sug = await ref
                  .read(eoqRepositoryProvider)
                  .suggest(item.id!);
              setState(() {
                _item = item;
                _sug = sug;
                _dCtrl.text = '${sug.demand}';
                _sCtrl.text = '${sug.orderCost}';
                _ongkirCtrl.text = '${sug.orderCost}';
              });
            },
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: AppColors.pasir, borderRadius: BorderRadius.circular(12)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('DASAR RUMUS EOQ', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.cokelatKurma, letterSpacing: .7)),
              SizedBox(height: 4),
              Text('Q* = √(2 × D × S ÷ H)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.emeraldTua)),
              Text('D = kebutuhan • S = biaya pesan • H = biaya simpan per unit/tahun', style: TextStyle(fontSize: 9.5, color: AppColors.tinta)),
            ]),
          ),
          const SizedBox(height: 12),
          _step(
            no: 1,
            title: 'Kebutuhan — D',
            status: DataStatus.faktual,
            onStatus: (_) {},
            helpTopic: 'd',
            hint:
                'D = jumlah barang yang laku dalam setahun. Saran dari data: penjualan '
                '12 bulan terakhir${_sug == null ? '' : ' = ${_sug!.demand.toStringAsFixed(2)} ${_item?.unit ?? ''}'}. '
                'Ubah bila tahun depan diperkirakan lebih ramai atau lebih sepi.',
            child: TextField(
              controller: _dCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                prefixText: 'D = ',
                suffixText: 'unit / tahun',
                isDense: true,
              ),
            ),
          ),
          _step(
            no: 2,
            title: 'Biaya pesan — S (rincian komponen)',
            status: DataStatus.faktual,
            onStatus: (_) {},
            helpTopic: 's',
            hint:
                'S = ongkos setiap kali membuat satu pesanan, berapa pun jumlah barangnya: '
                '(ongkir + komunikasi + pengelolaan + administrasi + lain-lain) + persentase tambahan. '
                'Ongkir terisi dari rata-rata nota; komponen lain isi dengan perkiraan Anda. '
                'Makin besar S, makin hemat memesan sekaligus banyak.',
            child: Column(
              children: [
                _costField('Ongkir (terverifikasi nota)', _ongkirCtrl),
                _costField(
                  'Komunikasi (pulsa/internet/panggilan)',
                  _komunikasiCtrl,
                ),
                _costField(
                  'Pengelolaan (waktu menyusun pesanan)',
                  _pengelolaanCtrl,
                ),
                _costField(
                  'Administrasi (cetak, pembayaran, catat)',
                  _adminCtrl,
                ),
                _costField('Lain-lain (bongkar muat, dll.)', _lainCtrl),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _persenCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Persentase tambahan biaya akhir',
                      helperText:
                          'Cadangan biaya tak terduga (kenaikan ongkir, dll.)',
                      suffixText: '%',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Subtotal ${CurrencyFormatter.rp(_sSubtotal)} + '
                    '${_sPercent.toStringAsFixed(_sPercent % 1 == 0 ? 0 : 1)}% '
                    '(${CurrencyFormatter.rp(_sPercentValue)})',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'S akhir = ${CurrencyFormatter.rp(_sTotal)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _step(
            no: 3,
            title: 'Simpan — C, i, H',
            status: _iStatus,
            onStatus: (v) => setState(() => _iStatus = v),
            showStatusToggle: true,
            helpTopic: 'h',
            hint:
                'C = harga beli per satuan (dari data barang). i = persen harga yang '
                '"habis" untuk menyimpan barang setahun (modal tertahan, tempat, tenaga, '
                'risiko rusak). H = C × i = biaya menyimpan satu satuan selama setahun. '
                'Nilai awal i = 20%; ubah sesuai kondisi toko.',
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'C (harga satuan)',
                          isDense: true,
                        ),
                        child: Text(
                          CurrencyFormatter.rp(_c.toInt()),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _iCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'i (%)',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'H = C × i = ${CurrencyFormatter.rp(_h.round())}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _step(
            no: 4,
            title: 'Lead time & tingkat layanan — SS, ROP',
            status: _ltStatus,
            onStatus: (v) => setState(() => _ltStatus = v),
            showStatusToggle: true,
            helpTopic: 'lt',
            hint:
                'Lead time = hari dari memesan sampai barang tiba. Tingkat layanan adalah target '
                'peluang stok tersedia. Keduanya dipakai untuk menghitung SS dan ROP.',
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.pasir, borderRadius: BorderRadius.circular(10)),
                  child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('SS = Z × σd × √LT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.emeraldTua)),
                    SizedBox(height: 3),
                    Text('ROP = d̄ × LT + SS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.emeraldTua)),
                  ]),
                ),
                const SizedBox(height: 9),
                TextField(
                  controller: _ltCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Lead time (hari)',
                    helperText: 'Lama waktu dari pemesanan sampai barang tiba',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  isExpanded: true,
                  menuMaxHeight: 280,
                  initialValue: _serviceLevel,
                  decoration: const InputDecoration(
                    labelText: 'Tingkat layanan',
                    helperText: 'Target ketersediaan stok untuk pelanggan',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Pilih tingkat layanan', style: TextStyle(fontSize: 12))),
                    ...[90, 95, 97, 98, 99].map((v) => DropdownMenuItem<int?>(
                      value: v,
                      child: Text('$v%  •  Z ${ReplenishmentService.serviceLevelZ[v]!.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11)),
                    )),
                  ],
                  onChanged: (v) => setState(() => _serviceLevel = v),
                ),
                const SizedBox(height: 10),
                _fluctuationPreview(),
              ],
            ),
          ),
          AppButton(
            label: 'VALIDASI & LANJUT',
            icon: Icons.check_circle,
            onPressed: _next,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
