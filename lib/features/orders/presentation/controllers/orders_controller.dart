import 'dart:async';
import 'dart:convert';
import 'package:get/get.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../data/models/order_model.dart';
import '../../data/repositories/firestore_orders_repository.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/orders_repository.dart';

class OrdersController extends GetxController {
  OrdersController({
    OrdersRepository? repository,
    bool autoStart = true,
  })  : _repository = repository,
        _autoStart = autoStart;

  final OrdersRepository? _repository;
  final bool _autoStart;

  OrdersRepository get _repo => _repository ?? FirestoreOrdersRepository();

  final orders = <OrderEntity>[].obs;
  final isLoading = false.obs;
  final isMutating = false.obs;
  final errorMessage = RxnString();

  final searchQuery = ''.obs;
  final currentFilter = 'All'.obs;
  final completedPaymentFilter = 'All'.obs;

  StreamSubscription<List<OrderEntity>>? _ordersSub;
  Worker? _authWorker;

  @override
  void onInit() {
    super.onInit();
    if (!_autoStart) return;

    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      if (auth.isAuthenticated.value) {
        startListening();
      }
      _authWorker = ever<bool>(auth.isAuthenticated, (signedIn) {
        if (signedIn) {
          startListening();
        } else {
          stopListening();
        }
      });
    } else {
      startListening();
    }
  }

  void startListening() {
    _ordersSub?.cancel();
    isLoading.value = true;
    errorMessage.value = null;

    _ordersSub = _repo.watchOrders().listen(
      (data) {
        final sorted = [...data]
          ..sort((a, b) {
            final aNew = a.isNewOrPending ? 0 : 1;
            final bNew = b.isNewOrPending ? 0 : 1;
            if (aNew != bNew) return aNew.compareTo(bNew);
            return b.createdAt.compareTo(a.createdAt);
          });
        orders.assignAll(sorted);
        isLoading.value = false;
        errorMessage.value = null;
      },
      onError: (Object error, StackTrace st) {
        AppLogger.error('OrdersController.watchOrders', error, st);
        isLoading.value = false;
        errorMessage.value =
            FirestoreOrdersRepository.formatFirestoreError(error);
      },
    );
  }

  void stopListening() {
    _ordersSub?.cancel();
    _ordersSub = null;
    orders.clear();
    isLoading.value = false;
    errorMessage.value = null;
  }

  Future<void> refreshOrders() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final fetched = await _repo.fetchOrders();
      final sorted = [...fetched]
        ..sort((a, b) {
          final aNew = a.isNewOrPending ? 0 : 1;
          final bNew = b.isNewOrPending ? 0 : 1;
          if (aNew != bNew) return aNew.compareTo(bNew);
          return b.createdAt.compareTo(a.createdAt);
        });
      orders.assignAll(sorted);
    } catch (e, st) {
      AppLogger.error('OrdersController.refreshOrders', e, st);
      errorMessage.value = FirestoreOrdersRepository.formatFirestoreError(e);
    } finally {
      isLoading.value = false;
    }
  }

  List<OrderEntity> get currentOrders {
    final query = searchQuery.value.trim().toLowerCase();
    final filter = currentFilter.value;
    final list = orders.where((o) {
      if (filter == 'All') {
        if (!o.isActive) return false;
      } else if (filter == 'New') {
        if (!o.isNewOrPending) return false;
      } else if (filter == 'Accepted') {
        if (!o.isAccepted) return false;
      } else if (filter == 'Out for Delivery') {
        if (!o.isOutForDelivery) return false;
      } else if (filter == 'Cancelled') {
        if (!o.isCancelled) return false;
      }

      if (query.isEmpty) return true;
      return o.orderId.toLowerCase().contains(query) ||
          o.docId.toLowerCase().contains(query) ||
          o.customerName.toLowerCase().contains(query) ||
          o.phoneNumber.toLowerCase().contains(query) ||
          o.deliveryAddress.toLowerCase().contains(query) ||
          o.products.any((p) => p.name.toLowerCase().contains(query));
    }).toList();

    list.sort((a, b) {
      final aNew = a.isNewOrPending ? 0 : 1;
      final bNew = b.isNewOrPending ? 0 : 1;
      if (aNew != bNew) return aNew.compareTo(bNew);
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  List<OrderEntity> get deliveredOrders {
    final filter = completedPaymentFilter.value;
    final list = orders.where((o) {
      if (!o.isDelivered) return false;
      if (filter == AppConstants.paymentPaid) return o.isPaid;
      if (filter == AppConstants.paymentPartiallyPaid) return o.isPartiallyPaid;
      if (filter == AppConstants.paymentUnpaid) return o.isUnpaid;
      return true;
    }).toList();

    list.sort(
      (a, b) => (b.deliveredAt ?? b.createdAt)
          .compareTo(a.deliveredAt ?? a.createdAt),
    );
    return list;
  }

  OrderEntity? findByDocId(String docId) {
    for (final o in orders) {
      if (o.docId == docId) return o;
    }
    return null;
  }

  String _currentAdminUid() {
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>().adminUid.value;
    }
    return '';
  }

  Future<void> updateStatus(OrderEntity order, String newStatus) async {
    isMutating.value = true;
    try {
      await _repo.updateOrderStatus(
        docId: order.docId,
        status: newStatus,
        adminUid: _currentAdminUid(),
      );
      if (_ordersSub == null) {
        await refreshOrders();
      }
    } catch (e, st) {
      AppLogger.error('OrdersController.updateStatus', e, st);
      rethrow;
    } finally {
      isMutating.value = false;
    }
  }

  Future<void> recordPayment({
    required OrderEntity order,
    required double amount,
    required String method,
    required String note,
  }) async {
    isMutating.value = true;
    try {
      await _repo.recordPayment(
        docId: order.docId,
        amount: amount,
        method: method,
        note: note,
        adminUid: _currentAdminUid(),
      );
      if (_ordersSub == null) {
        await refreshOrders();
      }
    } catch (e, st) {
      AppLogger.error('OrdersController.recordPayment', e, st);
      rethrow;
    } finally {
      isMutating.value = false;
    }
  }

  String exportOrdersJson() {
    final payload = {
      'app': AppConstants.appName,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': orders.length,
      'orders': orders
          .map(
            (o) => OrderModel(
              docId: o.docId,
              orderId: o.orderId,
              customerName: o.customerName,
              phoneNumber: o.phoneNumber,
              deliveryAddress: o.deliveryAddress,
              products: o.products,
              totalAmount: o.totalAmount,
              orderStatus: o.orderStatus,
              deliveryStatus: o.deliveryStatus,
              paymentStatus: o.paymentStatus,
              createdAt: o.createdAt,
              latitude: o.latitude,
              longitude: o.longitude,
              mapUrl: o.mapUrl,
              amountPaid: o.amountPaid,
              paymentHistory: o.paymentHistory,
              updatedAt: o.updatedAt,
              deliveredAt: o.deliveredAt,
              updatedByUid: o.updatedByUid,
            ).toJson(),
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  @override
  void onClose() {
    _authWorker?.dispose();
    _ordersSub?.cancel();
    super.onClose();
  }
}
