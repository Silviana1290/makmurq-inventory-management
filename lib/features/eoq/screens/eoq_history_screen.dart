import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/repositories/providers.dart';
import '../../../shared/widgets/data_status_chip.dart';
import '../controllers/eoq_controller.dart';
import '../../users/controllers/user_controller.dart';

class EoqHistoryScreen extends ConsumerStatefulWidget {
  const EoqHistoryScreen({super.key, this.itemId});
  final int? itemId;

  @override
  ConsumerState<EoqHistoryScreen> createState() => _EoqHistoryScreenState();
}

class _EoqHistoryScreenState extends ConsumerState<EoqHistoryScreen> {
  int? _itemId;
  List<_Option> _options = [];
  bool _loading = true;
  bool _showAllVersions = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final items = await ref.read(itemRepositoryProvider).getAll();
      if (!mounted) return;
      setState(() {
        _options = [for (final i in items) _Option(i.id!, '${i.code} • ${i.name}')];
        _itemId = widget.itemId ?? (items.isEmpty ? null : items.first.id);
        _loading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: LoadingView());
    final role = ref.watch(sessionRoleProvider);
    final isOwner = role.value == 'pemilik';

    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Riwayat EOQ'),
          Text('Versi hasil & parameter', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Filter versi',
            onPressed: () => setState(() => _showAllVersions = !_showAllVersions),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: DropdownButtonFormField<int>(
            initialValue: _itemId,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.inventory_2_outlined, size: 18),
              labelText: 'Barang',
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            items: _options.map((o) => DropdownMenuItem(value: o.id, child: Text(o.label, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (v) => setState(() => _itemId = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(children: [
            Expanded(child: _filterButton('Versi aktif', !_showAllVersions, () => setState(() => _showAllVersions = false))),
            const SizedBox(width: 8),
            Expanded(child: _filterButton('Semua versi', _showAllVersions, () => setState(() => _showAllVersions = true))),
          ]),
        ),
        Expanded(
          child: _itemId == null
              ? const EmptyState(icon: Icons.calculate, title: 'Belum ada barang')
              : ref.watch(eoqHistoryProvider(_itemId!)).when(
                  loading: () => const LoadingView(),
                  error: (e, _) => Center(child: Text('Gagal memuat riwayat: $e')),
                  data: (list) {
                    final visible = _showAllVersions ? list : list.where((r) => r.isActive).toList();
                    if (visible.isEmpty) {
                      return const EmptyState(icon: Icons.history, title: 'Belum ada hasil EOQ', subtitle: 'Tekan Hitung EOQ Baru untuk membuat perhitungan pertama.');
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      itemCount: visible.length + 1,
                      itemBuilder: (context, index) {
                        if (index == visible.length) {
                          return Container(
                            margin: const EdgeInsets.only(top: 2, bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: AppColors.pasir, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.emas)),
                            child: const Row(children: [Icon(Icons.lock_outline, size: 15, color: AppColors.cokelatKurma), SizedBox(width: 7), Expanded(child: Text('Versi lama tetap tersimpan dan dapat dibuka kembali.', style: TextStyle(fontSize: 10.5, color: AppColors.tinta)))]),
                          );
                        }
                        final r = visible[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => context.push('/eoq/saved/${r.id ?? 0}'),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: r.isActive ? AppColors.emas : AppColors.pasir, width: r.isActive ? 1.2 : 1)),
                                child: Row(children: [
                                  Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.emerald), alignment: Alignment.center, child: Text(r.version.toString().padLeft(2, '0'), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
                                  const SizedBox(width: 10),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [Text('Versi ${r.version.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), const SizedBox(width: 6), if (r.isActive) Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: AppColors.emerald, borderRadius: BorderRadius.circular(10)), child: const Text('AKTIF', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w800))), const Spacer(), DataStatusChip(status: r.status, small: true)]),
                                    const SizedBox(height: 4),
                                    Text(r.savedAt.length >= 16 ? r.savedAt.substring(0, 16).replaceAll('T', ' ') : r.savedAt, style: const TextStyle(fontSize: 9.5, color: AppColors.tinta)),
                                    const SizedBox(height: 7),
                                    Row(children: [
                                      Expanded(child: _valueTile('Q*', r.qStar.toStringAsFixed(2), false)),
                                      const SizedBox(width: 6),
                                      Expanded(child: _valueTile('Q BULAT', '${r.qFinal} unit', r.isActive)),
                                    ]),
                                  ])),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.chevron_right, color: AppColors.tinta, size: 18),
                                ]),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ]),
      bottomNavigationBar: isOwner ? SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: AppButton(label: 'HITUNG EOQ BARU', icon: Icons.calculate_outlined, onPressed: () => context.push('/eoq/parameter${_itemId == null ? '' : '?itemId=$_itemId'}')))) : null,
    );
  }

  Widget _filterButton(String label, bool selected, VoidCallback onTap) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      backgroundColor: selected ? AppColors.emerald : Colors.white,
      foregroundColor: selected ? Colors.white : AppColors.emeraldTua,
      side: BorderSide(color: selected ? AppColors.emerald : AppColors.pasir),
      padding: const EdgeInsets.symmetric(vertical: 9),
      visualDensity: VisualDensity.compact,
    ),
    child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
  );

  Widget _valueTile(String label, String value, bool filled) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(color: filled ? AppColors.emeraldTua : AppColors.pasir, borderRadius: BorderRadius.circular(9)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: TextStyle(fontSize: 8, color: filled ? Colors.white70 : AppColors.cokelatKurma, fontWeight: FontWeight.w700)), Text(value, style: TextStyle(fontSize: 12, color: filled ? Colors.white : AppColors.emeraldTua, fontWeight: FontWeight.w800))]),
  );
}

class _Option { const _Option(this.id, this.label); final int id; final String label; }
