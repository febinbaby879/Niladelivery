import 'package:get/get.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';

class NavigationController extends GetxController {
  final selectedIndex = 0.obs;

  void setTab(int index) {
    selectedIndex.value = index;
  }

  void goToDashboard() => selectedIndex.value = 0;

  void goToOrders({String filter = 'All'}) {
    if (Get.isRegistered<OrdersController>()) {
      Get.find<OrdersController>().currentFilter.value = filter;
    }
    selectedIndex.value = 1;
  }

  void goToDelivered({String paymentFilter = 'All'}) {
    if (Get.isRegistered<OrdersController>()) {
      Get.find<OrdersController>().completedPaymentFilter.value = paymentFilter;
    }
    selectedIndex.value = 2;
  }

  void goToPayments({String filter = 'Outstanding'}) {
    if (Get.isRegistered<OrdersController>()) {
      Get.find<OrdersController>().paymentTabFilter.value = filter;
    }
    selectedIndex.value = 3;
  }

  void goToProfile() => selectedIndex.value = 4;
}
