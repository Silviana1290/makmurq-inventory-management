import 'package:flutter_riverpod/legacy.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/security/auth_service.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/providers.dart';

class AuthState {
  const AuthState({this.busy = false, this.hasAccount = false, this.error});
  final bool busy;
  final bool hasAccount;
  final String? error;
  AuthState copyWith({bool? busy, bool? hasAccount, String? error}) =>
      AuthState(
        busy: busy ?? this.busy,
        hasAccount: hasAccount ?? this.hasAccount,
        error: error,
      );
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._auth) : super(const AuthState());
  final AuthService _auth;

  Future<void> checkAccount() async {
    final has = await _auth.hasAccount();
    state = state.copyWith(hasAccount: has);
  }

  Future<bool> login(String username, String pin) async {
    state = state.copyWith(busy: true, error: null);
    try {
      await _auth.login(username: username, pin: pin);
      state = state.copyWith(busy: false);
      return true;
    } on AppException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
      return false;
    }
  }

  Future<UserModel?> register({
    required String fullName,
    required String username,
    required String pin,
  }) async {
    state = state.copyWith(busy: true, error: null);
    try {
      final user = await _auth.registerFirstAccount(
        fullName: fullName,
        username: username,
        pin: pin,
      );
      state = state.copyWith(busy: false);
      return user;
    } on AppException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
      return null;
    }
  }

  /// Pendaftaran pegawai dari halaman Login; wajib otorisasi PIN pemilik.
  Future<UserModel?> registerEmployee({
    required String fullName,
    required String username,
    required String pin,
    required String ownerUsername,
    required String ownerPin,
  }) async {
    state = state.copyWith(busy: true, error: null);
    try {
      final user = await _auth.registerEmployeeWithOwnerApproval(
        fullName: fullName,
        username: username,
        pin: pin,
        ownerUsername: ownerUsername,
        ownerPin: ownerPin,
      );
      state = state.copyWith(busy: false);
      return user;
    } on AppException catch (e) {
      state = state.copyWith(busy: false, error: e.message);
      return null;
    }
  }

  Future<void> logout() => _auth.logout();
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    return AuthController(ref.watch(authServiceApiProvider));
  },
);
