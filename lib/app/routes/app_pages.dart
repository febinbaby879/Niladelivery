import 'package:get/get.dart';
import '../../features/delivery/presentation/screens/delivery_map_screen.dart';
import '../../features/orders/presentation/screens/daily_packing_screen.dart';
import '../../features/orders/presentation/screens/order_detail_screen.dart';
import '../../features/products/presentation/screens/products_screen.dart';
import '../../features/shell/presentation/screens/app_shell.dart';
import 'app_routes.dart';

class AppPages {
  static const initial = AppRoutes.home;

  static final pages = <GetPage<dynamic>>[
    GetPage(name: AppRoutes.home, page: () => const AppShell()),
    GetPage(
      name: AppRoutes.orderDetail,
      page: () => OrderDetailScreen(
        docId: Get.arguments is String ? Get.arguments as String : '',
      ),
    ),
    GetPage(
      name: AppRoutes.dailyPacking,
      page: () => const DailyPackingScreen(),
    ),
    GetPage(
      name: AppRoutes.deliveryMap,
      page: () => const DeliveryMapScreen(),
    ),
    GetPage(
      name: AppRoutes.products,
      page: () => const ProductsScreen(),
    ),
  ];
}
