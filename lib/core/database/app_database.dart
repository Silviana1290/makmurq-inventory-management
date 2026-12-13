import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../constants/database_constants.dart';
import 'database_migrations.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _init();
    return _db!;
  }

  Future<Database> _init() async {
    // On web, sqflite_common_ffi_web resolves this logical name into IndexedDB.
    final path = kIsWeb
        ? DatabaseConstants.dbName
        : p.join(await getDatabasesPath(), DatabaseConstants.dbName);
    return openDatabase(
      path,
      version: DatabaseConstants.dbVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    for (final ddl in DatabaseMigrations.v1) {
      await db.execute(ddl);
    }
    for (final ddl in DatabaseMigrations.v2) {
      await db.execute(ddl);
    }
    for (final ddl in DatabaseMigrations.v3) {
      await db.execute(ddl);
    }
    for (final ddl in DatabaseMigrations.v4) {
      await db.execute(ddl);
    }
    for (final ddl in DatabaseMigrations.v5) {
      await db.execute(ddl);
    }
    for (final ddl in DatabaseMigrations.v6) {
      await db.execute(ddl);
    }
    for (final ddl in DatabaseMigrations.v7) {
      await db.execute(ddl);
    }
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    // Migrasi inkremental — jangan pernah drop tabel berisi riwayat
    // pembelian/EOQ tanpa memindahkan datanya lebih dulu (lihat v3).
    if (oldV < 2) {
      for (final ddl in DatabaseMigrations.v2) {
        await db.execute(ddl);
      }
    }
    if (oldV < 3) {
      for (final ddl in DatabaseMigrations.v3) {
        await db.execute(ddl);
      }
    }
    if (oldV < 4) {
      for (final ddl in DatabaseMigrations.v4) {
        await db.execute(ddl);
      }
    }
    if (oldV < 5) {
      for (final ddl in DatabaseMigrations.v5) {
        await db.execute(ddl);
      }
    }
    if (oldV < 6) {
      for (final ddl in DatabaseMigrations.v6) {
        await db.execute(ddl);
      }
    }
    if (oldV < 7) {
      for (final ddl in DatabaseMigrations.v7) {
        await db.execute(ddl);
      }
    }
  }

  /// Pakai ini untuk simpan nota + detail + mutasi dalam SATU transaksi.
  Future<T> runInTransaction<T>(
    Future<T> Function(Transaction txn) action,
  ) async {
    final db = await database;
    return db.transaction(action);
  }
}
