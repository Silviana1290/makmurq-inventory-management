import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../core/security/audit_service.dart';
import '../../core/security/auth_service.dart';
import '../../core/security/backup_service.dart';
import '../../core/security/encryption_service.dart';
import '../../core/security/session_manager.dart';
import 'auth_repository.dart';
import 'eoq_repository.dart';
import 'item_repository.dart';
import 'purchase_repository.dart';
import 'report_repository.dart';
import 'sale_repository.dart';
import 'stock_repository.dart';
import 'supplier_repository.dart';

final dbProvider = Provider<Future<Database>>(
  (ref) => AppDatabase.instance.database,
);

final sessionProvider = Provider<SessionManager>(
  (ref) => SessionManager(const FlutterSecureStorage()),
);

final auditServiceProvider = Provider<AuditService>(
  (ref) => AuditService(ref.watch(dbProvider)),
);

final authServiceApiProvider = Provider<AuthService>(
  (ref) => AuthService(
    AuthRepository(ref.watch(dbProvider)),
    ref.watch(sessionProvider),
    audit: ref.watch(auditServiceProvider),
  ),
);

final encryptionServiceProvider = Provider<EncryptionService>(
  (ref) => EncryptionService(const FlutterSecureStorage()),
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    ref.watch(dbProvider),
    ref.watch(encryptionServiceProvider),
  ),
);

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(ref.watch(dbProvider)),
);
final itemRepositoryProvider = Provider(
  (ref) => ItemRepository(ref.watch(dbProvider)),
);
final supplierRepositoryProvider = Provider(
  (ref) => SupplierRepository(ref.watch(dbProvider)),
);
final purchaseRepositoryProvider = Provider(
  (ref) => PurchaseRepository(ref.watch(dbProvider)),
);
final stockRepositoryProvider = Provider(
  (ref) => StockRepository(ref.watch(dbProvider)),
);
final saleRepositoryProvider = Provider(
  (ref) => SaleRepository(ref.watch(dbProvider)),
);
final eoqRepositoryProvider = Provider(
  (ref) => EoqRepository(ref.watch(dbProvider)),
);
final reportRepositoryProvider = Provider(
  (ref) => ReportRepository(ref.watch(dbProvider)),
);
