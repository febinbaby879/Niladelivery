import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nila_delivery/app/routes/app_pages.dart';
import 'package:nila_delivery/app/theme/app_theme.dart';
import 'package:nila_delivery/core/constants/app_constants.dart';
import 'package:nila_delivery/features/authentication/presentation/controllers/auth_controller.dart';
import 'package:nila_delivery/features/authentication/presentation/screens/login_screen.dart';
import 'package:nila_delivery/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:nila_delivery/features/orders/data/models/order_model.dart';
import 'package:nila_delivery/features/orders/domain/entities/order_entity.dart';
import 'package:nila_delivery/features/orders/domain/repositories/orders_repository.dart';
import 'package:nila_delivery/features/orders/presentation/controllers/orders_controller.dart';

class _FakeOrdersRepository implements OrdersRepository {
  _FakeOrdersRepository(this._orders);

  final List<OrderEntity> _orders;
  final _controller = StreamController<List<OrderEntity>>.broadcast();

  void emit() => _controller.add(List<OrderEntity>.from(_orders));

  @override
  Stream<List<OrderEntity>> watchOrders() async* {
    yield List<OrderEntity>.from(_orders);
    yield* _controller.stream;
  }

  @override
  Future<List<OrderEntity>> fetchOrders() async =>
      List<OrderEntity>.from(_orders);

  @override
  Future<void> updateOrderStatus({
    required String docId,
    required String status,
    required String adminUid,
  }) async {
    final idx = _orders.indexWhere((o) => o.docId == docId);
    if (idx == -1) throw StateError('Order not found');
    final now = DateTime.now();
    _orders[idx] = _orders[idx].copyWith(
      orderStatus: status,
      deliveryStatus: status,
      updatedAt: now,
      deliveredAt:
          status == AppConstants.statusDelivered ? now : _orders[idx].deliveredAt,
      updatedByUid: adminUid,
    );
    emit();
  }

  @override
  Future<void> recordPayment({
    required String docId,
    required double amount,
    required String method,
    required String note,
    required String adminUid,
  }) async {
    final idx = _orders.indexWhere((o) => o.docId == docId);
    if (idx == -1) throw StateError('Order not found');
    final current = _orders[idx];
    if (amount <= 0) throw ArgumentError('Invalid payment amount');
    if (amount > current.outstandingAmount + 0.001) {
      throw ArgumentError('Payment exceeds outstanding balance');
    }
    final newPaid = current.collectedAmount + amount;
    final isPaid = newPaid >= current.totalAmount - 0.001;
    final nextRecord = PaymentRecord(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      amount: amount,
      method: method,
      note: note,
      paidAt: DateTime.now(),
      recordedByUid: adminUid,
    );
    _orders[idx] = current.copyWith(
      amountPaid: isPaid ? current.totalAmount : newPaid,
      paymentStatus:
          isPaid ? AppConstants.paymentPaid : AppConstants.paymentPartiallyPaid,
      paymentHistory: [...current.paymentHistory, nextRecord],
      updatedAt: DateTime.now(),
      updatedByUid: adminUid,
    );
    emit();
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  test('OrderModel maps exact website Firestore schema backward-compatibly', () {
    final createdAt = DateTime(2026, 11, 30, 12, 0);
    final order = OrderModel.fromMap('doc_123', {
      'createdAt': Timestamp.fromDate(createdAt),
      'customerName': 'febinbaby',
      'deliveryAddress': 'data saving',
      'deliveryStatus': 'Pending',
      'latitude': 11.6103,
      'longitude': 76.0828,
      'mapUrl': 'https://maps.google.com/?q=11.6103,76.0828',
      'orderId': 'ORD-1001',
      'orderStatus': 'Pending',
      'paymentStatus': 'Pending',
      'phoneNumber': '9747505440',
      'products': [
        {
          'id': 'dishwash',
          'name': 'Fresh Dish Wash',
          'price': 149,
          'quantity': 1,
          'lineTotal': 149,
        },
      ],
      'totalAmount': 149,
    });

    expect(order.docId, 'doc_123');
    expect(order.orderId, 'ORD-1001');
    expect(order.customerName, 'febinbaby');
    expect(order.phoneNumber, '9747505440');
    expect(order.deliveryAddress, 'data saving');
    expect(order.products.length, 1);
    expect(order.products.first.id, 'dishwash');
    expect(order.products.first.name, 'Fresh Dish Wash');
    expect(order.products.first.price, 149);
    expect(order.products.first.quantity, 1);
    expect(order.products.first.lineTotal, 149);
    expect(order.totalAmount, 149);
    // Backward compatibility: missing amountPaid must NOT assume any collected amount.
    expect(order.collectedAmount, 0);
    expect(order.outstandingAmount, 149);
    expect(order.effectivePaymentStatus, AppConstants.paymentUnpaid);
    expect(order.isNewOrPending, isTrue);
  });

  test('OrdersController & DashboardController workflow, payments, and exclusions',
      () async {
    final now = DateTime.now();
    final repo = _FakeOrdersRepository([
      OrderModel(
        docId: 'd1',
        orderId: 'NHP-1',
        customerName: 'Asha',
        phoneNumber: '9876543210',
        deliveryAddress: 'Kalpetta',
        products: const [
          ProductItem(
            id: 'p1',
            name: 'Fresh Dish Wash',
            price: 150,
            quantity: 2,
            lineTotal: 300,
          ),
        ],
        totalAmount: 300,
        orderStatus: 'Pending',
        deliveryStatus: 'Pending',
        paymentStatus: 'Pending',
        createdAt: now,
      ),
      OrderModel(
        docId: 'd2',
        orderId: 'NHP-2',
        customerName: 'Rahul',
        phoneNumber: '9876543211',
        deliveryAddress: 'Bathery',
        products: const [
          ProductItem(
            id: 'p2',
            name: 'Floor Cleaner',
            price: 200,
            quantity: 1,
            lineTotal: 200,
          ),
        ],
        totalAmount: 200,
        orderStatus: 'Cancelled',
        deliveryStatus: 'Cancelled',
        paymentStatus: 'Pending',
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ]);
    addTearDown(repo.dispose);

    final ordersCtrl = Get.put(
      OrdersController(repository: repo, autoStart: false),
    );
    final dashboardCtrl = Get.put(DashboardController());
    ordersCtrl.startListening();
    await Future<void>.delayed(Duration.zero);

    expect(dashboardCtrl.totalOrders, 2);
    expect(dashboardCtrl.newOrders, 1);
    expect(dashboardCtrl.cancelledOrders, 1);
    expect(dashboardCtrl.totalDeliveredSales, 0);
    expect(dashboardCtrl.totalCollected, 0);
    expect(dashboardCtrl.totalOutstanding, 300);

    // Partial payment
    await ordersCtrl.recordPayment(
      order: ordersCtrl.orders.first,
      amount: 100,
      method: 'Cash',
      note: 'Advance',
    );
    await Future<void>.delayed(Duration.zero);
    expect(ordersCtrl.orders.first.collectedAmount, 100);
    expect(ordersCtrl.orders.first.outstandingAmount, 200);
    expect(
      ordersCtrl.orders.first.effectivePaymentStatus,
      AppConstants.paymentPartiallyPaid,
    );

    // Overpayment rejected
    await expectLater(
      ordersCtrl.recordPayment(
        order: ordersCtrl.orders.first,
        amount: 250,
        method: 'Online',
        note: 'Too much',
      ),
      throwsArgumentError,
    );

    // Full remaining payment & delivery workflow
    await ordersCtrl.recordPayment(
      order: ordersCtrl.orders.first,
      amount: 200,
      method: 'Online',
      note: 'Final',
    );
    await ordersCtrl.updateStatus(
      ordersCtrl.orders.first,
      AppConstants.statusDelivered,
    );
    await Future<void>.delayed(Duration.zero);

    expect(ordersCtrl.orders.first.isDelivered, isTrue);
    expect(ordersCtrl.orders.first.isPaid, isTrue);
    expect(dashboardCtrl.deliveredOrders, 1);
    expect(dashboardCtrl.totalDeliveredSales, 300);
    expect(dashboardCtrl.totalCollected, 300);
    expect(dashboardCtrl.totalOutstanding, 0);
    expect(dashboardCtrl.dailyEarnings, 300);
  });

  testWidgets('Shows LoginScreen without signup when unauthenticated',
      (WidgetTester tester) async {
    final auth = Get.put(AuthController(autoListen: false), permanent: true);
    auth.isAuthenticated.value = false;
    Get.put(
      OrdersController(
        repository: _FakeOrdersRepository(const []),
        autoStart: false,
      ),
      permanent: true,
    );
    Get.put(DashboardController(), permanent: true);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        initialRoute: AppPages.initial,
        getPages: AppPages.pages,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('Register'), findsNothing);
    expect(find.textContaining('Sign up'), findsNothing);
  });

  testWidgets('Responsive AppShell adapts between mobile and tablet/desktop',
      (WidgetTester tester) async {
    final repo = _FakeOrdersRepository([
      OrderModel(
        docId: 'd1',
        orderId: 'NHP-101',
        customerName: 'febinbaby',
        phoneNumber: '9747505440',
        deliveryAddress: 'Kalpetta, Wayanad',
        products: const [
          ProductItem(
            id: 'dishwash',
            name: 'Fresh Dish Wash',
            price: 149,
            quantity: 1,
            lineTotal: 149,
          ),
        ],
        totalAmount: 149,
        orderStatus: 'Pending',
        deliveryStatus: 'Pending',
        paymentStatus: 'Pending',
        createdAt: DateTime.now(),
      ),
    ]);
    addTearDown(repo.dispose);

    final auth = Get.put(AuthController(autoListen: false), permanent: true);
    auth.isAuthenticated.value = true;
    auth.adminEmail.value = 'admin@nilahomecare.com';

    final ordersCtrl = Get.put(
      OrdersController(repository: repo, autoStart: false),
      permanent: true,
    );
    Get.put(DashboardController(), permanent: true);
    ordersCtrl.startListening();

    // Mobile width
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        initialRoute: AppPages.initial,
        getPages: AppPages.pages,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('febinbaby'), findsOneWidget);

    // Desktop/tablet width
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
