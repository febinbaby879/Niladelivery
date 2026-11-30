import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../../authentication/presentation/screens/login_screen.dart';
import '../../../authentication/presentation/screens/profile_screen.dart';
import '../../../completed_orders/presentation/screens/completed_orders_screen.dart';
import '../../../dashboard/presentation/screens/dashboard_screen.dart';
import '../../../orders/presentation/screens/orders_screen.dart';
import '../../../payments/presentation/screens/payments_screen.dart';
import '../controllers/navigation_controller.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const List<Widget> _pages = [
    DashboardScreen(),
    OrdersScreen(),
    CompletedOrdersScreen(),
    PaymentsScreen(),
    ProfileScreen(),
  ];

  static const _navItems = [
    (
      label: 'Dashboard',
      shortLabel: 'Home',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
    ),
    (
      label: 'Current Orders',
      shortLabel: 'Orders',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
    ),
    (
      label: 'Delivered Orders',
      shortLabel: 'Delivered',
      icon: Icons.check_circle_outline,
      selectedIcon: Icons.check_circle,
    ),
    (
      label: 'Payments',
      shortLabel: 'Payments',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments,
    ),
    (
      label: 'Profile',
      shortLabel: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final nav = Get.find<NavigationController>();

    return Obx(() {
      if (auth.isInitializing.value) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }

      if (!auth.isAuthenticated.value) {
        return const LoginScreen();
      }

      final currentIndex = nav.selectedIndex.value;

      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isCompact = width < ResponsiveBreakpoints.compactMax;
          final isExtended = width >= ResponsiveBreakpoints.mediumMax;

          if (isCompact) {
            return Scaffold(
              body: SafeArea(
                child: IndexedStack(index: currentIndex, children: _pages),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: currentIndex,
                onDestinationSelected: nav.setTab,
                destinations: _navItems
                    .map(
                      (item) => NavigationDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: item.shortLabel,
                      ),
                    )
                    .toList(),
              ),
            );
          }

          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: currentIndex,
                    extended: isExtended,
                    labelType: isExtended
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    onDestinationSelected: nav.setTab,
                    leading: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: isExtended ? 16 : 8,
                      ),
                      child: isExtended
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.paleGreen,
                                  child: Icon(
                                    Icons.local_shipping_outlined,
                                    color: AppTheme.darkGreen,
                                    size: 20,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Nila Home Care',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppTheme.darkGreen,
                                      ),
                                    ),
                                    Text(
                                      'Admin Delivery',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppTheme.paleGreen,
                              child: Icon(
                                Icons.local_shipping_outlined,
                                color: AppTheme.darkGreen,
                                size: 20,
                              ),
                            ),
                    ),
                    destinations: _navItems
                        .map(
                          (item) => NavigationRailDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: Text(item.label),
                          ),
                        )
                        .toList(),
                  ),
                  const VerticalDivider(width: 1, thickness: 1),
                  Expanded(
                    child: IndexedStack(index: currentIndex, children: _pages),
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }
}
