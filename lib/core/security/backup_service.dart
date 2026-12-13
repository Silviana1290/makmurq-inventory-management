import 'dart:io' if (dart.library.js_interop) 'backup_io_stub.dart' as io;

import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import '../constants/database_constants.dart';
import 'encryption_service.dart';

/// Ekspor seluruh isi database menjadi satu file terenkripsi AES-GCM,
/// dan pemulihan dari file tersebut (transaksional — gagal = tidak berubah).
class BackupService {
  BackupService(this._db, this._crypto);

  final Future<Database> _db;
  final EncryptionService _crypto;

  static const _tables = [
    Tables.users,
    Tables.items,
    Tables.suppliers,
    Tables.purchases,
    Tables.purchaseDetails,
    Tables.stockMovements,
    Tables.eoqParameters,
    Tables.eoqResults,
  ];

  Future<String> exportEncrypted() async {
    final db = await _db;
    final data = <String, Object?>{
      'app': 'toko_makmur_eoq',
      'version': 1,
      'created_at': DateTime.now().toIso8601String(),
      for (final t in _tables) t: await db.query(t),
    };
    return _crypto.encryptJson(data);
  }

  Future<io.File> exportTo(String directoryPath) async {
    final dir = io.Directory(directoryPath);
    if (!await dir.exists()) await dir.create(recursive: true);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = io.File('${dir.path}/${AppConstants.backupPrefix}_$ts.bak');
    await file.writeAsString(await exportEncrypted());
    return file;
  }

  Future<io.File?> latestBackup(String directoryPath) async {
    final dir = io.Directory(directoryPath);
    if (!await dir.exists()) return null;
    final files =
        dir
            .listSync()
            .whereType<io.File>()
            .where((f) => f.path.endsWith('.bak'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    return files.isEmpty ? null : files.first;
  }

  Future<void> restoreFrom(String filePath) async {
    await restoreFromText(await io.File(filePath).readAsString());
  }

  Future<void> restoreFromText(String content) async {
    final data = await _crypto.decryptJson(content);
    if (data['app'] != 'toko_makmur_eoq') {
      throw const FormatException('Berkas bukan backup Toko Makmur.');
    }
    final db = await _db;
    await db.transaction((txn) async {
      for (final t in _tables.reversed) {
        await txn.delete(t);
      }
      for (final t in _tables) {
        final rows =
            (data[t] as List?)?.cast<Map<String, Object?>>() ?? const [];
        for (final row in rows) {
          await txn.insert(t, row);
        }
      }
    });
  }
}
