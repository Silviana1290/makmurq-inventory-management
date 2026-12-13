import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/router/app_router.dart';
import 'core/database/app_database.dart';
import 'core/database/seed_data.dart';
import 'core/utils/date_formatter.dart';
import 'data/repositories/auth_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DateFormatter.init();

  // Browser uses SQLite WASM backed by IndexedDB; Android keeps native SQLite.
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  final db = await AppDatabase.instance.database;
  await SeedData.seedItemsIfEmpty(db);
  await SeedData.seedSuppliersIfEmpty(db);
  try {
    await SeedData.seedDemoTransactionsIfEmpty(db);
  } catch (e) {
    // Data contoh bersifat opsional; kegagalan tidak boleh menghentikan app.
    debugPrint('Data contoh dilewati: $e');
  }

  // Penggunaan pertama dimulai dari registrasi jika database belum
  // memiliki akun pengelola. Pembukaan berikutnya dimulai dari Login.
  final authRepository = AuthRepository(AppDatabase.instance.database);
  final totalUsers = await authRepository.countUsers();
  final start = totalUsers == 0 ? '/register' : '/login';

  runApp(
    ProviderScope(
      overrides: [startLocationProvider.overrideWithValue(start)],
      child: const TokoMakmurApp(),
    ),
  );
}
