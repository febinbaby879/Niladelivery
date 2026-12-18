import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nila_delivery/app/routes/app_pages.dart';
import 'package:nila_delivery/app/theme/app_theme.dart';
import 'package:nila_delivery/core/constants/app_constants.dart';
import 'package:nila_delivery/core/theme/status_colors.dart';
import 'package:nila_delivery/core/utils/product_image_helper.dart';
import 'package:nila_delivery/features/authentication/presentation/controllers/auth_controller.dart';
import 'package:nila_delivery/features/authentication/presentation/screens/login_screen.dart';
import 'package:nila_delivery/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:nila_delivery/features/delivery/presentation/controllers/location_route_controller.dart';
import 'package:nila_delivery/features/orders/data/models/order_model.dart';
import 'package:nila_delivery/features/orders/domain/entities/order_entity.dart';
import 'package:nila_delivery/features/orders/domain/repositories/orders_repository.dart';
import 'package:nila_delivery/features/orders/presentation/controllers/orders_controller.dart';
import 'package:nila_delivery/features/orders/presentation/widgets/order_items_list.dart';
import 'package:nila_delivery/features/products/data/models/catalog_product_model.dart';
import 'package:nila_delivery/features/products/domain/entities/catalog_product.dart';
import 'package:nila_delivery/features/products/domain/repositories/products_repository.dart';
import 'package:nila_delivery/features/products/presentation/controllers/products_controller.dart';
import 'package:nila_delivery/features/products/presentation/screens/products_screen.dart';
import 'package:nila_delivery/features/shell/presentation/controllers/navigation_controller.dart';
import 'package:qr_flutter/qr_flutter.dart';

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

class _FakeProductsRepository implements ProductsRepository {
  _FakeProductsRepository([List<CatalogProduct>? initial])
      : _products = List<CatalogProduct>.from(initial ?? const []);

  final List<CatalogProduct> _products;
  final _controller = StreamController<List<CatalogProduct>>.broadcast();

  void emit() => _controller.add(List<CatalogProduct>.from(_products));

  @override
  Stream<List<CatalogProduct>> watchProducts() async* {
    yield List<CatalogProduct>.from(_products);
    yield* _controller.stream;
  }

  @override
  Future<List<CatalogProduct>> fetchProducts() async =>
      List<CatalogProduct>.from(_products);

  @override
  Future<String> addProduct({
    required String id,
    required String name,
    required double price,
    required String category,
    required String description,
    required bool inStock,
    List<String> images = const [],
    bool isCombo = false,
    List<ComboProductItem> comboItems = const [],
  }) async {
    _products.add(
      CatalogProduct(
        docId: id,
        id: id,
        name: name,
        price: price,
        category: category,
        description: description,
        inStock: inStock,
        images: images,
        isCombo: isCombo,
        comboItems: comboItems,
        createdAt: DateTime.now(),
      ),
    );
    emit();
    return id;
  }

  @override
  Future<void> updateProduct(CatalogProduct product) async {
    final idx = _products.indexWhere((p) => p.docId == product.docId);
    if (idx != -1) {
      _products[idx] = product.copyWith(updatedAt: DateTime.now());
      emit();
    }
  }

  @override
  Future<void> deleteProduct(String docId) async {
    _products.removeWhere((p) => p.docId == docId);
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
    expect(order.products.first.id, 'dishwash');
    expect(order.collectedAmount, 0);
    expect(order.outstandingAmount, 149);
    expect(order.effectivePaymentStatus, AppConstants.paymentUnpaid);
  });

  test('Packing count, nearest distance sorting, editable start & route km',
      () async {
    final now = DateTime.now();
    final repo = _FakeOrdersRepository([
      OrderModel(
        docId: 'far',
        orderId: 'NHP-FAR',
        customerName: 'Bathery Customer',
        phoneNumber: '9876543210',
        deliveryAddress: 'Sulthan Bathery',
        latitude: 11.6625,
        longitude: 76.2634,
        products: const [
          ProductItem(
            id: 'dishwash',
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
        docId: 'near',
        orderId: 'NHP-NEAR',
        customerName: 'Kalpetta Customer',
        phoneNumber: '9876543211',
        deliveryAddress: 'Kalpetta',
        latitude: 11.6103,
        longitude: 76.0828,
        products: const [
          ProductItem(
            id: 'dishwash',
            name: 'Fresh Dish Wash',
            price: 150,
            quantity: 3,
            lineTotal: 450,
          ),
          ProductItem(
            id: 'floor',
            name: 'Floor Cleaner',
            price: 200,
            quantity: 1,
            lineTotal: 200,
          ),
        ],
        totalAmount: 650,
        orderStatus: 'Pending',
        deliveryStatus: 'Pending',
        paymentStatus: 'Pending',
        createdAt: now.subtract(const Duration(minutes: 10)),
      ),
    ]);
    addTearDown(repo.dispose);

    final routeCtrl = Get.put(LocationRouteController(autoFetchGps: false));
    // Set start near Kalpetta
    routeCtrl.setCustomStartLocation(
      lat: 11.6100,
      lng: 76.0820,
      label: 'Kalpetta Hub',
    );

    final ordersCtrl = Get.put(
      OrdersController(repository: repo, autoStart: false),
    );
    ordersCtrl.startListening();
    await Future<void>.delayed(Duration.zero);

    // Packing aggregation: Fresh Dish Wash = 2 + 3 = 5, Floor Cleaner = 1
    final packing = ordersCtrl.buildPackingList(activeOnly: true);
    expect(packing.length, 2);
    expect(packing.first.productName, 'Fresh Dish Wash');
    expect(packing.first.totalQuantity, 5);
    expect(packing.first.orderCount, 2);

    // Nearest order first from Kalpetta Hub
    expect(ordersCtrl.currentOrders.first.orderId, 'NHP-NEAR');
    final plan1 = routeCtrl.buildRoutePlan(ordersCtrl.activeOrders);
    expect(plan1.totalTravelKm, greaterThan(15));
    expect(plan1.stops.first.order.orderId, 'NHP-NEAR');

    // Edit starting location near Sulthan Bathery -> NHP-FAR moves to top!
    routeCtrl.setCustomStartLocation(
      lat: 11.6620,
      lng: 76.2630,
      label: 'Bathery Point',
    );
    expect(ordersCtrl.currentOrders.first.orderId, 'NHP-FAR');
  });

  test('ProductsController adds, updates, and deletes products', () async {
    final prodRepo = _FakeProductsRepository();
    addTearDown(prodRepo.dispose);

    final prodCtrl = Get.put(
      ProductsController(repository: prodRepo, autoStart: false),
    );
    prodCtrl.startListening();
    await Future<void>.delayed(Duration.zero);

    await prodCtrl.addProduct(
      id: 'dishwash',
      name: 'Fresh Dish Wash',
      price: 149,
      category: 'Kitchen',
      description: '500ml liquid',
      inStock: true,
    );
    await Future<void>.delayed(Duration.zero);
    expect(prodCtrl.products.length, 1);
    expect(prodCtrl.products.first.price, 149);

    await prodCtrl.updateProduct(
      prodCtrl.products.first.copyWith(price: 160, inStock: false),
    );
    await Future<void>.delayed(Duration.zero);
    expect(prodCtrl.products.first.price, 160);
    expect(prodCtrl.products.first.inStock, isFalse);

    await prodCtrl.deleteProduct('dishwash');
    await Future<void>.delayed(Duration.zero);
    expect(prodCtrl.products, isEmpty);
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

    await expectLater(
      ordersCtrl.recordPayment(
        order: ordersCtrl.orders.first,
        amount: 250,
        method: 'Online',
        note: 'Too much',
      ),
      throwsArgumentError,
    );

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
    Get.put(LocationRouteController(autoFetchGps: false), permanent: true);
    Get.put(
      OrdersController(
        repository: _FakeOrdersRepository(const []),
        autoStart: false,
      ),
      permanent: true,
    );
    Get.put(DashboardController(), permanent: true);
    Get.put(
      ProductsController(
        repository: _FakeProductsRepository(),
        autoStart: false,
      ),
      permanent: true,
    );
    Get.put(NavigationController(), permanent: true);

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

  testWidgets(
      'Responsive AppShell, clickable dashboard grids, UPI QR & Products page',
      (WidgetTester tester) async {
    final repo = _FakeOrdersRepository([
      OrderModel(
        docId: 'd1',
        orderId: 'NHP-101',
        customerName: 'febinbaby',
        phoneNumber: '9747505440',
        deliveryAddress: 'Kalpetta, Wayanad',
        latitude: 11.6103,
        longitude: 76.0828,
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
    final prodRepo = _FakeProductsRepository();
    addTearDown(repo.dispose);
    addTearDown(prodRepo.dispose);

    final auth = Get.put(AuthController(autoListen: false), permanent: true);
    auth.isAuthenticated.value = true;
    auth.adminEmail.value = 'admin@nilahomecare.com';

    final routeCtrl = Get.put(
      LocationRouteController(autoFetchGps: false),
      permanent: true,
    );
    routeCtrl.setCustomStartLocation(
      lat: 11.6100,
      lng: 76.0820,
      label: 'Kalpetta Hub',
    );

    final ordersCtrl = Get.put(
      OrdersController(repository: repo, autoStart: false),
      permanent: true,
    );
    Get.put(DashboardController(), permanent: true);
    final prodCtrl = Get.put(
      ProductsController(repository: prodRepo, autoStart: false),
      permanent: true,
    );
    final nav = Get.put(NavigationController(), permanent: true);
    ordersCtrl.startListening();
    prodCtrl.startListening();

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
    final mobileGrid = tester.widget<GridView>(find.byType(GridView).first);
    expect(
      (mobileGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      greaterThanOrEqualTo(3),
    );

    // Tablet width (>= 3 per row)
    await tester.binding.setSurfaceSize(const Size(768, 1024));
    await tester.pumpAndSettle();
    final tabletGrid = tester.widget<GridView>(find.byType(GridView).first);
    expect(
      (tabletGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      greaterThanOrEqualTo(3),
    );

    // Desktop width
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Accept order'), findsNothing);
    expect(find.text('Out for delivery'), findsNothing);
    expect(find.text('Mark delivered'), findsOneWidget);
    expect(find.text('Daily Item Load'), findsOneWidget);
    expect(find.text('Delivery Item Map'), findsOneWidget);
    expect(find.text('Product Catalog'), findsOneWidget);

    // Dashboard search bar filters orders immediately
    await tester.ensureVisible(
      find.widgetWithText(
        TextField,
        'Search orders by ID, customer, phone, address or product',
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Search orders by ID, customer, phone, address or product',
      ),
      'febinbaby',
    );
    await tester.pumpAndSettle();
    expect(find.text('Search Results (1)'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Search Results (1)'), findsNothing);

    // Clickable Dashboard grid -> Product Catalog
    await tester.ensureVisible(find.text('Product Catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Product Catalog'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductsScreen), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    // Clickable Dashboard grid -> New orders tab
    await tester.ensureVisible(find.text('New orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New orders'));
    await tester.pumpAndSettle();
    expect(nav.selectedIndex.value, 1);
    expect(ordersCtrl.currentFilter.value, 'New');

    // Open payment collection dialog and verify dynamic UPI QR + recording
    await tester.ensureVisible(find.text('Collect / Record payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collect / Record payment'));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('UPI ID: febindot879-1@okhdfcbank'), findsOneWidget);
    expect(find.text('Auto-filled amount: ₹149.00'), findsOneWidget);

    await tester.ensureVisible(find.text('Record paid amount'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record paid amount'));
    await tester.pumpAndSettle();

    expect(ordersCtrl.orders.first.isPaid, isTrue);
    expect(ordersCtrl.orders.first.collectedAmount, 149);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    // Export Spreadsheet (CSV) and JSON contain order data
    final csvOrders = ordersCtrl.exportOrdersCsv();
    expect(csvOrders, contains('"Order ID","Document ID"'));
    expect(csvOrders, contains('"NHP-101","d1"'));
    final csvProducts = prodCtrl.exportProductsCsv();
    expect(csvProducts, contains('"Product ID","Name"'));

    // Mark delivered requires confirmation dialog
    await tester.ensureVisible(find.text('Mark delivered'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark delivered'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Delivery'), findsOneWidget);
    expect(ordersCtrl.orders.first.isDelivered, isFalse);

    await tester.tap(find.text('Confirm Delivered'));
    await tester.pumpAndSettle();
    expect(ordersCtrl.orders.first.isDelivered, isTrue);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  test('ProductImageHelper accepts only PNG/WebP and rejects other formats',
      () {
    // 1x1 transparent PNG
    final validPng = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    );
    final pngResult = ProductImageHelper.buildValidatedDataUrl(
      bytes: validPng,
      fileName: 'dishwash.png',
    );
    expect(pngResult.mimeType, 'image/png');
    expect(pngResult.dataUrl, startsWith('data:image/png;base64,'));
    expect(ProductImageHelper.decodeDataUrl(pngResult.dataUrl), validPng);

    // Minimal RIFF...WEBP header
    final validWebp = Uint8List.fromList([
      0x52, 0x49, 0x46, 0x46, 0x1A, 0x00, 0x00, 0x00, // RIFF
      0x57, 0x45, 0x42, 0x50, 0x56, 0x50, 0x38, 0x20, // WEBP VP8
    ]);
    final webpResult = ProductImageHelper.buildValidatedDataUrl(
      bytes: validWebp,
      fileName: 'floor.webp',
    );
    expect(webpResult.mimeType, 'image/webp');
    expect(webpResult.dataUrl, startsWith('data:image/webp;base64,'));

    // Reject JPEG header even if renamed .png
    final jpegBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 16]);
    expect(
      () => ProductImageHelper.buildValidatedDataUrl(
        bytes: jpegBytes,
        fileName: 'fake.png',
      ),
      throwsFormatException,
    );
  });

  test('Every status has separate distinct identification colors', () {
    final orderAccents = [
      StatusColors.forOrderStatus('New').accent,
      StatusColors.forOrderStatus('Pending').accent,
      StatusColors.forOrderStatus('Accepted').accent,
      StatusColors.forOrderStatus('Out for Delivery').accent,
      StatusColors.forOrderStatus('Delivered').accent,
      StatusColors.forOrderStatus('Cancelled').accent,
    ];
    expect(orderAccents.toSet().length, orderAccents.length);

    final paymentAccents = [
      StatusColors.forPaymentStatus('Paid').accent,
      StatusColors.forPaymentStatus('Partially Paid').accent,
      StatusColors.forPaymentStatus('Pending').accent,
      StatusColors.forPaymentStatus('Unpaid').accent,
    ];
    expect(paymentAccents.toSet().length, paymentAccents.length);

    expect(
      StatusColors.forStock(inStock: true).accent,
      isNot(StatusColors.forStock(inStock: false).accent),
    );
  });

  testWidgets('ProductsScreen has no PopupMenuButton and shows PNG/WebP upload',
      (tester) async {
    const pngDataUrl =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

    // CatalogProductModel reads string arrays (`images`) cleanly
    final fromArray = CatalogProductModel.fromMap('dishwash', {
      'id': 'dishwash',
      'name': 'Fresh Dish Wash',
      'price': 149,
      'category': 'Kitchen',
      'description': 'Concentrated formula',
      'inStock': true,
      'images': [pngDataUrl, pngDataUrl],
    });
    expect(fromArray.images, hasLength(2));
    expect(fromArray.imageUrl, pngDataUrl);

    final prodRepo = _FakeProductsRepository([fromArray]);
    addTearDown(prodRepo.dispose);

    final prodCtrl = Get.put(
      ProductsController(repository: prodRepo, autoStart: false),
      permanent: true,
    );
    prodCtrl.startListening();

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const GetMaterialApp(home: ProductsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PopupMenuButton<String>), findsNothing);
    expect(find.text('Fresh Dish Wash'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    expect(find.text('Create Product'), findsNWidgets(2));
    expect(find.text('Upload PNG / WebP'), findsOneWidget);
    expect(find.text('Combo Product'), findsOneWidget);
  });

  testWidgets('Combo products expand ordered items in OrderItemsList & packing',
      (tester) async {
    final comboCatalog = CatalogProductModel.fromMap('monsoon_combo', {
      'id': 'monsoon_combo',
      'name': 'Monsoon Clean Combo',
      'price': 249,
      'category': 'Combos',
      'description': 'Value pack',
      'inStock': true,
      'isCombo': true,
      'comboItems': [
        {'productId': 'dishwash', 'name': 'Fresh Dish Wash', 'quantity': 2},
        {'productId': 'floor', 'name': 'Floor Cleaner', 'quantity': 1},
      ],
    });
    expect(comboCatalog.isCombo, isTrue);
    expect(comboCatalog.comboItems, hasLength(2));
    expect(comboCatalog.totalComboPieces, 3);

    final orderRepo = _FakeOrdersRepository([
      OrderModel(
        docId: 'ord_combo',
        orderId: 'NHP-202',
        customerName: 'Asha',
        phoneNumber: '9876543210',
        deliveryAddress: 'Kalpetta',
        products: const [
          ProductItem(
            id: 'monsoon_combo',
            name: 'Monsoon Clean Combo',
            price: 249,
            quantity: 2,
            lineTotal: 498,
          ),
          ProductItem(
            id: 'dishwash',
            name: 'Fresh Dish Wash',
            price: 149,
            quantity: 1,
            lineTotal: 149,
          ),
        ],
        totalAmount: 647,
        orderStatus: 'New',
        deliveryStatus: 'New',
        paymentStatus: 'Unpaid',
        createdAt: DateTime.now(),
      ),
    ]);
    final prodRepo = _FakeProductsRepository([comboCatalog]);
    addTearDown(orderRepo.dispose);
    addTearDown(prodRepo.dispose);

    final ordersCtrl = Get.put(
      OrdersController(repository: orderRepo, autoStart: false),
      permanent: true,
    );
    final prodCtrl = Get.put(
      ProductsController(repository: prodRepo, autoStart: false),
      permanent: true,
    );
    ordersCtrl.startListening();
    prodCtrl.startListening();
    await Future<void>.delayed(Duration.zero);

    // Daily packing expands 2x Monsoon Combo -> 4 Dish Wash + 2 Floor Cleaner,
    // plus 1 standalone Dish Wash = 5 Dish Wash & 2 Floor Cleaner.
    final packing = ordersCtrl.buildPackingList(activeOnly: true);
    final dishPack = packing.firstWhere((e) => e.productId == 'dishwash');
    final floorPack = packing.firstWhere((e) => e.productId == 'floor');
    expect(dishPack.totalQuantity, 5);
    expect(floorPack.totalQuantity, 2);
    expect(
      dishPack.orderBreakdowns.any((b) => b.viaCombo == 'Monsoon Clean Combo ×2'),
      isTrue,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderItemsList(
            items: ordersCtrl.orders.first.products,
            catalogProducts: prodCtrl.products,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('COMBO'), findsOneWidget);
    expect(find.text('Monsoon Clean Combo'), findsOneWidget);
    expect(find.text('Combo includes (for 2 combos):'), findsOneWidget);
    expect(find.text('×4 pcs (2×2)'), findsOneWidget);
    expect(find.text('×2 pcs (1×2)'), findsOneWidget);
    expect(find.text('3 ordered · 7 pcs pack'), findsOneWidget);
  });
}
