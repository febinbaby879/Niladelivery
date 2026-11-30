import 'package:get/get.dart';
import '../../features/orders/presentation/screens/order_detail_screen.dart';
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
  ];
}
