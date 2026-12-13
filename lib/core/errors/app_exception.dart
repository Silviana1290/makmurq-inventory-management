class AppException implements Exception {
  const AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class AuthException extends AppException {
  const AuthException(super.message);
}

class ValidationException extends AppException {
  const ValidationException(super.message);
}

class DuplicateCodeException extends AppException {
  const DuplicateCodeException(super.message);
}

class NotFoundException extends AppException {
  const NotFoundException(super.message);
}

/// Dilempar saat mutasi keluar atau penyesuaian
/// menyebabkan stok menjadi kurang dari nol.
class InsufficientStockException extends AppException {
  const InsufficientStockException(this.balance, this.requested)
    : super('Stok tidak cukup. Saldo $balance, diminta keluar $requested.');

  final int balance;
  final int requested;
}
