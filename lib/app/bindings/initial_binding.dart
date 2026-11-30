import 'package:get/get.dart';
import '../../features/authentication/presentation/controllers/auth_controller.dart';
import '../../features/dashboard/presentation/controllers/dashboard_controller.dart';
import '../../features/delivery/presentation/controllers/location_route_controller.dart';
import '../../features/orders/presentation/controllers/orders_controller.dart';
import '../../features/products/presentation/controllers/products_controller.dart';
import '../../features/shell/presentation/controllers/navigation_controller.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AuthController>()) {
      Get.put(AuthController(), permanent: true);
    }
    if (!Get.isRegistered<LocationRouteController>()) {
      Get.put(LocationRouteController(), permanent: true);
    }
    if (!Get.isRegistered<OrdersController>()) {
      Get.put(OrdersController(), permanent: true);
    }
    if (!Get.isRegistered<DashboardController>()) {
      Get.put(DashboardController(), permanent: true);
    }
    if (!Get.isRegistered<ProductsController>()) {
      Get.put(ProductsController(), permanent: true);
    }
    if (!Get.isRegistered<NavigationController>()) {
      Get.put(NavigationController(), permanent: true);
    }
  }
}
