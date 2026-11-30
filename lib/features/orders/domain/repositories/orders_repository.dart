import '../entities/order_entity.dart';

abstract class OrdersRepository {
  Stream<List<OrderEntity>> watchOrders();

  Future<List<OrderEntity>> fetchOrders();

  Future<void> updateOrderStatus({
    required String docId,
    required String status,
    required String adminUid,
  });

  Future<void> recordPayment({
    required String docId,
    required double amount,
    required String method,
    required String note,
    required String adminUid,
  });
}
