import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';

class MainNavigation extends StatelessWidget {
  const MainNavigation({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Beranda',
    ),
    NavigationDestination(
      icon: Icon(Icons.inventory_2_outlined),
      selectedIcon: Icon(Icons.inventory_2),
      label: 'Barang',
    ),
    NavigationDestination(
      icon: Icon(Icons.shopping_cart_outlined),
      selectedIcon: Icon(Icons.shopping_cart),
      label: 'Pembelian',
    ),
    NavigationDestination(
      icon: Icon(Icons.calculate_outlined),
      selectedIcon: Icon(Icons.calculate),
      label: 'EOQ',
    ),
    NavigationDestination(
      icon: Icon(Icons.bar_chart_outlined),
      selectedIcon: Icon(Icons.bar_chart),
      label: 'Laporan',
    ),
  ];

  void _goTo(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        if (!wide) {
          return Scaffold(
            body: shell,
            bottomNavigationBar: NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _goTo,
              destinations: _destinations,
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: [
              Container(
                width: 252,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    right: BorderSide(color: AppColors.pasir, width: 1),
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 18, 30),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppColors.emerald,
                                    AppColors.hijauSegar,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: AppColors.emas,
                                  width: 1.4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.emerald.withValues(
                                      alpha: .16,
                                    ),
                                    blurRadius: 12,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.storefront_rounded,
                                color: AppColors.emasMuda,
                                size: 23,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MakmurQ',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.4,
                                      color: AppColors.emeraldTua,
                                    ),
                                  ),
                                  Text(
                                    'SISTEM PERSEDIAAN TOKO',
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      letterSpacing: .8,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.tinta,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 0, 18, 12),
                        child: Text(
                          'MENU UTAMA',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            color: AppColors.emerald.withValues(alpha: .7),
                          ),
                        ),
                      ),
                      for (var i = 0; i < _destinations.length; i++)
                        _SideDestination(
                          destination: _destinations[i],
                          selected: shell.currentIndex == i,
                          onTap: () => _goTo(i),
                        ),
                      const Spacer(),
                      const Divider(height: 1, color: AppColors.pasir),
                      const SizedBox(height: 8),
                      _UtilityDestination(
                        icon: Icons.point_of_sale,
                        label: 'Penjualan',
                        onTap: () => context.push('/sales'),
                      ),
                      _UtilityDestination(
                        icon: Icons.local_shipping_outlined,
                        label: 'Pemasok',
                        onTap: () => context.push('/suppliers'),
                      ),
                      _UtilityDestination(
                        icon: Icons.settings_outlined,
                        label: 'Pengaturan',
                        onTap: () => context.push('/settings'),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(
                width: 1,
                thickness: 1,
                color: AppColors.pasir,
              ),
              Expanded(child: shell),
            ],
          ),
        );
      },
    );
  }
}

class _SideDestination extends StatelessWidget {
  const _SideDestination({
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Material(
        color: selected ? AppColors.mint : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                if (selected)
                  Container(
                    width: 3,
                    height: 24,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: AppColors.emas,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                Icon(
                  selected
                      ? (destination.selectedIcon as Icon).icon
                      : (destination.icon as Icon).icon,
                  color: selected
                      ? AppColors.emerald
                      : AppColors.tinta.withValues(alpha: .7),
                  size: 21,
                ),
                const SizedBox(width: 13),
                Text(
                  destination.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.emeraldTua : AppColors.tinta,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UtilityDestination extends StatelessWidget {
  const _UtilityDestination({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    child: ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      leading: Icon(icon, color: AppColors.emerald, size: 21),
      title: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.tinta,
        ),
      ),
      onTap: onTap,
    ),
  );
}
