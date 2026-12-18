import 'dart:async';
import 'dart:convert';
import 'package:get/get.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../../delivery/presentation/controllers/location_route_controller.dart';
import '../../../products/domain/entities/catalog_product.dart';
import '../../../products/presentation/controllers/products_controller.dart';
import '../../data/models/order_model.dart';
import '../../data/repositories/firestore_orders_repository.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/orders_repository.dart';

class PackingOrderBreakdown {
  const PackingOrderBreakdown({
    required this.orderId,
    required this.docId,
    required this.customerName,
    required this.quantity,
    this.viaCombo,
  });

  final String orderId;
  final String docId;
  final String customerName;
  final int quantity;
  final String? viaCombo;
}

class PackingItemSummary {
  const PackingItemSummary({
    required this.productKey,
    required this.productId,
    required this.productName,
    required this.totalQuantity,
    required this.totalValue,
    required this.orderBreakdowns,
  });

  final String productKey;
  final String productId;
  final String productName;
  final int totalQuantity;
  final double totalValue;
  final List<PackingOrderBreakdown> orderBreakdowns;

  int get orderCount => orderBreakdowns.length;
}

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
  final deliveredSearchQuery = ''.obs;
  final currentFilter = 'All'.obs;
  final completedPaymentFilter = 'All'.obs;
  final paymentTabFilter = 'Outstanding'.obs;
  final sortByNearest = true.obs;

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

  List<OrderEntity> get activeOrders =>
      orders.where((o) => o.isActive).toList();

  bool matchesOrderQuery(OrderEntity o, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    return o.orderId.toLowerCase().contains(query) ||
        o.docId.toLowerCase().contains(query) ||
        o.customerName.toLowerCase().contains(query) ||
        o.phoneNumber.toLowerCase().contains(query) ||
        o.deliveryAddress.toLowerCase().contains(query) ||
        o.effectiveStatus.toLowerCase().contains(query) ||
        o.products.any((p) => p.name.toLowerCase().contains(query));
  }

  List<OrderEntity> get currentOrders {
    final query = searchQuery.value;
    final filter = currentFilter.value;
    final list = orders.where((o) {
      if (filter == 'All') {
        if (!o.isActive) return false;
      } else if (filter == 'New') {
        if (!o.isNewOrPending) return false;
      } else if (filter == 'Cancelled') {
        if (!o.isCancelled) return false;
      }

      return matchesOrderQuery(o, query);
    }).toList();

    final routeCtrl = Get.isRegistered<LocationRouteController>()
        ? Get.find<LocationRouteController>()
        : null;

    if (sortByNearest.value && routeCtrl != null && routeCtrl.hasOrigin) {
      final plan = routeCtrl.buildRoutePlan(list);
      final rankByDocId = <String, int>{};
      for (final stop in plan.stops) {
        rankByDocId[stop.order.docId] = stop.stopNumber;
      }
      list.sort((a, b) {
        final rankA = rankByDocId[a.docId];
        final rankB = rankByDocId[b.docId];
        if (rankA != null && rankB != null) return rankA.compareTo(rankB);
        if (rankA != null) return -1;
        if (rankB != null) return 1;
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    }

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
    final query = deliveredSearchQuery.value;
    final list = orders.where((o) {
      if (!o.isDelivered) return false;
      if (filter == AppConstants.paymentPaid && !o.isPaid) return false;
      if (filter == AppConstants.paymentPartiallyPaid && !o.isPartiallyPaid) {
        return false;
      }
      if (filter == AppConstants.paymentUnpaid && !o.isUnpaid) return false;
      return matchesOrderQuery(o, query);
    }).toList();

    list.sort(
      (a, b) => (b.deliveredAt ?? b.createdAt)
          .compareTo(a.deliveredAt ?? a.createdAt),
    );
    return list;
  }

  List<PackingItemSummary> buildPackingList({
    DateTime? dateFilter,
    bool activeOnly = true,
    List<CatalogProduct>? catalogProducts,
  }) {
    final catalog = catalogProducts ??
        (Get.isRegistered<ProductsController>()
            ? Get.find<ProductsController>().products.toList(growable: false)
            : const <CatalogProduct>[]);

    final filtered = orders.where((o) {
      if (activeOnly && !o.isActive) return false;
      if (!activeOnly && o.isCancelled) return false;
      if (dateFilter != null) {
        final local = o.createdAt.toLocal();
        if (local.year != dateFilter.year ||
            local.month != dateFilter.month ||
            local.day != dateFilter.day) {
          return false;
        }
      }
      return true;
    });

    final grouped = <String, _PackingAccumulator>{};
    void addEntry({
      required String id,
      required String name,
      required int quantity,
      required double value,
      required OrderEntity order,
      String? viaCombo,
    }) {
      final key =
          id.trim().isNotEmpty ? id.trim().toLowerCase() : name.trim().toLowerCase();
      final acc = grouped.putIfAbsent(
        key,
        () => _PackingAccumulator(
          productKey: key,
          productId: id,
          productName: name,
        ),
      );
      acc.totalQuantity += quantity;
      acc.totalValue += value;
      acc.breakdowns.add(
        PackingOrderBreakdown(
          orderId: order.orderId,
          docId: order.docId,
          customerName: order.customerName,
          quantity: quantity,
          viaCombo: viaCombo,
        ),
      );
    }

    for (final order in filtered) {
      for (final item in order.products) {
        final subItems = _resolveComboItemsForPacking(item, catalog);
        if (subItems.isNotEmpty) {
          final totalComboSubQty =
              subItems.fold<int>(0, (sum, sub) => sum + sub.quantity);
          for (final sub in subItems) {
            final expandedQty = item.quantity * sub.quantity;
            final shareValue = totalComboSubQty > 0
                ? item.lineTotal * (sub.quantity / totalComboSubQty)
                : 0.0;
            addEntry(
              id: sub.productId,
              name: sub.name,
              quantity: expandedQty,
              value: shareValue,
              order: order,
              viaCombo: '${item.name} ×${item.quantity}',
            );
          }
        } else {
          addEntry(
            id: item.id,
            name: item.name,
            quantity: item.quantity,
            value: item.lineTotal,
            order: order,
          );
        }
      }
    }

    final result = grouped.values
        .map(
          (acc) => PackingItemSummary(
            productKey: acc.productKey,
            productId: acc.productId,
            productName: acc.productName,
            totalQuantity: acc.totalQuantity,
            totalValue: acc.totalValue,
            orderBreakdowns: acc.breakdowns,
          ),
        )
        .toList()
      ..sort((a, b) => b.totalQuantity.compareTo(a.totalQuantity));
    return result;
  }

  static List<ComboProductItem> _resolveComboItemsForPacking(
    ProductItem item,
    List<CatalogProduct> catalog,
  ) {
    if (item.comboItems.isNotEmpty) return item.comboItems;
    final itemId = item.id.trim().toLowerCase();
    final itemName = item.name.trim().toLowerCase();
    for (final p in catalog) {
      final matchesId = itemId.isNotEmpty &&
          (p.id.trim().toLowerCase() == itemId ||
              p.docId.trim().toLowerCase() == itemId);
      final matchesName =
          itemName.isNotEmpty && p.name.trim().toLowerCase() == itemName;
      if ((matchesId || matchesName) && (p.isCombo || p.comboItems.isNotEmpty)) {
        return p.comboItems;
      }
    }
    return const [];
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

  /// Generates an Excel/Google Sheets compatible UTF-8 BOM CSV spreadsheet.
  String exportOrdersCsv() {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(
      AppFormatters.buildCsvRow(const [
        'Order ID',
        'Document ID',
        'Created At',
        'Customer Name',
        'Phone',
        'Delivery Address',
        'Order Status',
        'Delivery Status',
        'Payment Status',
        'Total Amount',
        'Amount Paid',
        'Outstanding Amount',
        'Delivered At',
        'Products',
        'Payment History',
        'Latitude',
        'Longitude',
        'Map URL',
      ]),
    );

    for (final o in orders) {
      final productsSummary = o.products
          .map(
            (p) =>
                '${p.name} x${p.quantity} (${p.price.toStringAsFixed(2)})',
          )
          .join(' | ');
      final paymentSummary = o.paymentHistory
          .map(
            (p) =>
                '${p.method} ${p.amount.toStringAsFixed(2)} (${AppFormatters.dateTime(p.paidAt)})',
          )
          .join(' | ');

      buffer.writeln(
        AppFormatters.buildCsvRow([
          o.orderId,
          o.docId,
          o.createdAt.toIso8601String(),
          o.customerName,
          o.phoneNumber,
          o.deliveryAddress,
          o.orderStatus,
          o.deliveryStatus,
          o.effectivePaymentStatus,
          o.totalAmount.toStringAsFixed(2),
          o.collectedAmount.toStringAsFixed(2),
          o.outstandingAmount.toStringAsFixed(2),
          o.deliveredAt?.toIso8601String() ?? '',
          productsSummary,
          paymentSummary,
          o.latitude?.toString() ?? '',
          o.longitude?.toString() ?? '',
          o.mapUrl ?? '',
        ]),
      );
    }

    return buffer.toString();
  }

  @override
  void onClose() {
    _authWorker?.dispose();
    _ordersSub?.cancel();
    super.onClose();
  }
}

class _PackingAccumulator {
  _PackingAccumulator({
    required this.productKey,
    required this.productId,
    required this.productName,
  });

  final String productKey;
  final String productId;
  final String productName;
  int totalQuantity = 0;
  double totalValue = 0;
  final List<PackingOrderBreakdown> breakdowns = [];
}
