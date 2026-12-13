import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/user_model.dart';
import '../../data/repositories/providers.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_employee_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/register_success_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/eoq/controllers/eoq_controller.dart';
import '../../features/eoq/screens/eoq_calculation_screen.dart';
import '../../features/eoq/screens/eoq_history_screen.dart';
import '../../features/eoq/screens/eoq_parameter_screen.dart';
import '../../features/eoq/screens/eoq_result_screen.dart';
import '../../features/eoq/screens/eoq_saved_result_screen.dart';
import '../../features/eoq/screens/eoq_tab_screen.dart';
import '../../features/items/screens/item_detail_screen.dart';
import '../../features/items/screens/item_form_screen.dart';
import '../../features/items/screens/item_list_screen.dart';
import '../../features/purchases/screens/purchase_detail_screen.dart';
import '../../features/purchases/screens/purchase_form_screen.dart';
import '../../features/purchases/screens/purchase_list_screen.dart';
import '../../features/reports/controllers/report_controller.dart';
import '../../features/reports/screens/report_detail_screen.dart';
import '../../features/reports/screens/reports_screen.dart';
import '../../features/sales/screens/sale_detail_screen.dart';
import '../../features/sales/screens/sale_form_screen.dart';
import '../../features/sales/screens/sale_list_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/stock/screens/stock_screen.dart';
import '../../features/suppliers/screens/supplier_form_screen.dart';
import '../../features/suppliers/screens/supplier_list_screen.dart';
import '../../features/users/screens/user_form_screen.dart';
import '../../features/users/screens/user_list_screen.dart';
import '../navigation/main_navigation.dart';

/// Ditentukan di main(): /register | /login | /dashboard
final startLocationProvider = Provider<String>((ref) => '/login');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: ref.watch(startLocationProvider),
    // Penjaga alur akun (berlaku untuk semua jalur: start awal, alamat
    // browser pada Web, tombol keluar, dan setelah restore backup):
    //  - belum ada akun  -> selalu REGISTRASI dahulu
    //  - sudah ada akun  -> halaman registrasi ditutup, arahkan ke LOGIN
    redirect: (context, state) async {
      final path = state.uri.path;
      final hasAccount =
          await ref.read(authRepositoryProvider).countUsers() > 0;
      if (!hasAccount) {
        return path == '/register' ? null : '/register';
      }
      if (path == '/register') return '/login';

      // Halaman publik (tanpa sesi): login dan pendaftaran pegawai baru.
      // Pendaftaran pegawai tetap butuh otorisasi PIN pemilik di dalam form.
      const publicPaths = {'/login', '/register/success', '/register/pegawai'};
      final session = ref.read(sessionProvider);
      if (await session.userId == null) {
        return publicPaths.contains(path) ? null : '/login';
      }

      // Guard peran sesuai use case laporan Bab 3.9:
      //  - pegawai TIDAK boleh membuka kelola akun pegawai
      //    (kelola akun, parameter EOQ, kalender musim, log audit penuh
      //    adalah use case khusus pemilik; EOQ cukup lewat riwayat).
      if (!(await session.isOwner)) {
        if (path == '/users' || path.startsWith('/users/')) {
          return '/dashboard';
        }
        if (path == '/eoq/parameter') return '/eoq';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/register/pegawai',
        builder: (_, _) => const RegisterEmployeeScreen(),
      ),
      GoRoute(
        path: '/register/success',
        // Data akun dikirim lewat extra; bila halaman dimuat ulang (extra
        // hilang) cukup arahkan ke Login karena akun sudah tersimpan.
        redirect: (_, state) => state.extra is UserModel ? null : '/login',
        builder: (_, state) =>
            RegisterSuccessScreen(user: state.extra! as UserModel),
      ),

      // Shell 5 tab: Beranda, Barang, Beli, EOQ, Laporan
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainNavigation(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (_, _) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/items',
                builder: (_, _) => const ItemListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/purchases',
                builder: (_, _) => const PurchaseListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/eoq',
                builder: (_, _) => const EoqTabScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                builder: (_, _) => const ReportsScreen(),
              ),
            ],
          ),
        ],
      ),

      GoRoute(
        path: '/items/form',
        builder: (_, state) => ItemFormScreen(
          itemId: int.tryParse(state.uri.queryParameters['itemId'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/items/detail/:id',
        builder: (_, state) =>
            ItemDetailScreen(itemId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/suppliers',
        builder: (_, _) => const SupplierListScreen(),
      ),
      GoRoute(
        path: '/suppliers/form',
        builder: (_, state) => SupplierFormScreen(
          supplierId: int.tryParse(state.uri.queryParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/purchases/form',
        builder: (_, _) => const PurchaseFormScreen(),
      ),
      GoRoute(
        path: '/purchases/detail/:id',
        builder: (_, state) => PurchaseDetailScreen(
          purchaseId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(path: '/sales', builder: (_, _) => const SaleListScreen()),
      GoRoute(
        path: '/sales/form',
        builder: (_, state) => SaleFormScreen(
          initialItemId: int.tryParse(state.uri.queryParameters['itemId'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/sales/detail/:id',
        builder: (_, state) =>
            SaleDetailScreen(saleId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(path: '/stock', builder: (_, state) => StockScreen(
          initialItemId: int.tryParse(state.uri.queryParameters['itemId'] ?? ''),
          openAdjustment: state.uri.queryParameters['adjust'] == '1',
        )),
      GoRoute(
        path: '/eoq/parameter',
        builder: (_, state) => EoqParameterScreen(
          itemId: int.tryParse(state.uri.queryParameters['itemId'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/eoq/calculation',
        builder: (_, state) =>
            EoqCalculationScreen(payload: state.extra! as EoqPayload),
      ),
      GoRoute(
        path: '/eoq/result',
        builder: (_, state) =>
            EoqResultScreen(payload: state.extra! as EoqPayload),
      ),
      GoRoute(path: '/eoq/saved/:id', builder: (_, state) => EoqSavedResultScreen(resultId: int.parse(state.pathParameters['id']!))),
      GoRoute(
        path: '/eoq/history',
        builder: (_, state) => EoqHistoryScreen(
          itemId: int.tryParse(state.uri.queryParameters['itemId'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/reports/detail',
        builder: (_, state) =>
            ReportDetailScreen(request: state.extra! as ReportRequest),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),

      // Use case "kelola akun pegawai" — khusus pemilik (guard redirect).
      GoRoute(path: '/users', builder: (_, _) => const UserListScreen()),
      GoRoute(
        path: '/users/form',
        builder: (_, state) => UserFormScreen(
          userId: int.tryParse(state.uri.queryParameters['id'] ?? ''),
          focusResetPin:
              state.uri.queryParameters['resetPin'] == '1',
        ),
      ),
    ],
  );
});
