import 'package:flutter/material.dart';
import 'eoq_history_screen.dart';

/// Menu EOQ selalu dimulai dari riwayat. Parameter hanya dibuka melalui
/// tombol "Hitung EOQ Baru" pada halaman riwayat.
class EoqTabScreen extends StatelessWidget {
  const EoqTabScreen({super.key});

  @override
  Widget build(BuildContext context) => const EoqHistoryScreen();
}
