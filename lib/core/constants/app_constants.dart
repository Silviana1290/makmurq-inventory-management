class AppConstants {
  AppConstants._();
  static const appName = 'Toko Makmur';
  static const appTagline = 'Sistem Persediaan • EOQ';
  static const pinLength = 6;
  static const maxLoginAttempts = 3;
  static const lockoutMinutes = 5;
  static const sessionLockOptions = [1, 3, 5, 10]; // menit
  static const defaultLockMinutes = 5;
  static const backupFolder = 'toko_makmur_backup';
  static const backupPrefix = 'backup';
  static const holdingRateDefault =
      0.20; // i = 20% (asumsi sementara, Subbab 4.4.5)
}
