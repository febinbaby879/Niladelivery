import 'package:get/get.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';

class DashboardController extends GetxController {
  OrdersController get _ordersController => Get.find<OrdersController>();

  List<OrderEntity> get _orders => _ordersController.orders;

  int get totalOrders => _orders.length;

  int get newOrders => _orders.where((o) => o.isNewOrPending).length;

  int get pendingOrders => _orders.where((o) => o.isActive).length;

  int get acceptedOrders => _orders.where((o) => o.isAccepted).length;

  int get outForDeliveryOrders =>
      _orders.where((o) => o.isOutForDelivery).length;

  int get deliveredOrders => _orders.where((o) => o.isDelivered).length;

  int get cancelledOrders => _orders.where((o) => o.isCancelled).length;

  /// Delivered order value strictly excluding cancelled orders.
  double get totalDeliveredSales => _orders
      .where((o) => o.isDelivered && !o.isCancelled)
      .fold<double>(0, (sum, o) => sum + o.totalAmount);

  /// Only actual collected payments (never treats unpaid order value as collected).
  double get totalCollected => _orders
      .where((o) => !o.isCancelled)
      .fold<double>(0, (sum, o) => sum + o.collectedAmount);

  double get totalOutstanding => _orders
      .where((o) => !o.isCancelled)
      .fold<double>(0, (sum, o) => sum + o.outstandingAmount);

  double get dailyEarnings {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return _earningsSince(startOfDay);
  }

  double get weeklyEarnings {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfWeek = startOfToday.subtract(const Duration(days: 6));
    return _earningsSince(startOfWeek);
  }

  double get monthlyEarnings {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    return _earningsSince(startOfMonth);
  }

  double _earningsSince(DateTime threshold) {
    var total = 0.0;
    for (final order in _orders) {
      if (order.isCancelled) continue;
      if (order.paymentHistory.isNotEmpty) {
        for (final payment in order.paymentHistory) {
          if (!payment.paidAt.toLocal().isBefore(threshold)) {
            total += payment.amount;
          }
        }
      } else if (order.collectedAmount > 0) {
        final referenceDate =
            (order.deliveredAt ?? order.updatedAt ?? order.createdAt).toLocal();
        if (!referenceDate.isBefore(threshold)) {
          total += order.collectedAmount;
        }
      }
    }
    return total;
  }
}
