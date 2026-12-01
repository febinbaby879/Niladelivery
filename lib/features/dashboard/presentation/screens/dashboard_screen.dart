import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../delivery/presentation/controllers/location_route_controller.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../../../orders/presentation/widgets/order_card.dart';
import '../../../products/presentation/controllers/products_controller.dart';
import '../../../shell/presentation/controllers/navigation_controller.dart';
import '../controllers/dashboard_controller.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DashboardController>();
    final ordersController = Get.find<OrdersController>();
    final routeController = Get.find<LocationRouteController>();
    final productsController = Get.find<ProductsController>();
    final nav = Get.find<NavigationController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nila Home Care'),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: ordersController.refreshOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Obx(() {
        if (ordersController.isLoading.value &&
            ordersController.orders.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final error = ordersController.errorMessage.value;
        if (error != null && ordersController.orders.isEmpty) {
          return StateMessageView(
            icon: Icons.error_outline,
            title: 'Could not load Firestore orders',
            subtitle: error,
            actionLabel: 'Retry',
            onAction: ordersController.startListening,
            isError: true,
          );
        }

        final activeOrders = ordersController.activeOrders;
        final routePlan = routeController.buildRoutePlan(activeOrders);
        final todayPacking = ordersController.buildPackingList(
          dateFilter: DateTime.now(),
          activeOnly: true,
        );
        final allActivePacking =
            ordersController.buildPackingList(activeOnly: true);
        final todayPieces =
            todayPacking.fold<int>(0, (acc, p) => acc + p.totalQuantity);
        final allActivePieces =
            allActivePacking.fold<int>(0, (acc, p) => acc + p.totalQuantity);

        final recentNewOrders = ordersController.orders
            .where((o) => o.isNewOrPending)
            .take(4)
            .toList();

        return RefreshIndicator(
          onRefresh: ordersController.refreshOrders,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: ResponsivePageContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Delivery, Route & Payment Overview',
                        style: TextStyle(fontSize: 16, color: Colors.black54),
                      ),
                      Chip(
                        avatar: Icon(
                          Icons.cloud_done_outlined,
                          size: 16,
                          color: AppTheme.darkGreen,
                        ),
                        label: Text(
                          'Live Firestore',
                          style: TextStyle(fontSize: 12),
                        ),
                        backgroundColor: AppTheme.paleGreen,
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SearchInputField(
                    controller: _searchController,
                    hintText:
                        'Search orders by ID, customer, phone, address or product',
                    hasQuery: _query.isNotEmpty,
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () => setState(() => _query = ''),
                    onSubmitted: (v) {
                      ordersController.searchQuery.value = v;
                      nav.goToOrders(filter: 'Everything');
                    },
                  ),
                  if (_query.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Builder(
                      builder: (_) {
                        final matches = ordersController.orders
                            .where(
                              (o) => ordersController.matchesOrderQuery(
                                o,
                                _query,
                              ),
                            )
                            .toList();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Search Results (${matches.length})',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    ordersController.searchQuery.value = _query;
                                    nav.goToOrders(filter: 'Everything');
                                  },
                                  child: const Text('Open in Orders'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (matches.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  'No orders match your search.',
                                  style: TextStyle(color: Colors.black54),
                                ),
                              )
                            else
                              for (final order in matches.take(5)) ...[
                                OrderCard(
                                  order: order,
                                  showDeliveryActions: order.isActive,
                                  distanceKm:
                                      routeController.distanceFromOriginKm(order),
                                ),
                                const SizedBox(height: 10),
                              ],
                          ],
                        );
                      },
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: Color(0xFFB71C1C),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              error,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final crossAxisCount = width >= 1080 ? 4 : 3;
                      final spacing = width < 600 ? 8.0 : 12.0;
                      final aspectRatio = width < 520
                          ? 0.90
                          : width < 840
                              ? 1.25
                              : 1.75;

                      final metrics = [
                        _MetricData(
                          'Total orders',
                          '${c.totalOrders}',
                          Icons.inventory_2_outlined,
                          onTap: () => nav.goToOrders(filter: 'Everything'),
                        ),
                        _MetricData(
                          'New orders',
                          '${c.newOrders}',
                          Icons.fiber_new_outlined,
                          style: StatusColors.orderNew,
                          onTap: () => nav.goToOrders(filter: 'New'),
                        ),
                        _MetricData(
                          'Pending orders',
                          '${c.pendingOrders}',
                          Icons.pending_actions_outlined,
                          style: StatusColors.orderPending,
                          onTap: () => nav.goToOrders(filter: 'All'),
                        ),
                        _MetricData(
                          'Delivered orders',
                          '${c.deliveredOrders}',
                          Icons.task_alt,
                          style: StatusColors.orderDelivered,
                          onTap: () => nav.goToDelivered(paymentFilter: 'All'),
                        ),
                        _MetricData(
                          'Cancelled orders',
                          '${c.cancelledOrders}',
                          Icons.cancel_outlined,
                          style: StatusColors.orderCancelled,
                          onTap: () => nav.goToOrders(filter: 'Cancelled'),
                        ),
                        _MetricData(
                          'Total delivered sales',
                          AppFormatters.currency(
                            c.totalDeliveredSales,
                            compact: true,
                          ),
                          Icons.storefront_outlined,
                          style: StatusColors.orderOutForDelivery,
                          onTap: () => nav.goToPayments(filter: 'Paid'),
                        ),
                        _MetricData(
                          'Total collected',
                          AppFormatters.currency(
                            c.totalCollected,
                            compact: true,
                          ),
                          Icons.payments_outlined,
                          style: StatusColors.paymentPaid,
                          onTap: () => nav.goToPayments(filter: 'All'),
                        ),
                        _MetricData(
                          'Outstanding',
                          AppFormatters.currency(
                            c.totalOutstanding,
                            compact: true,
                          ),
                          Icons.account_balance_wallet_outlined,
                          style: StatusColors.paymentUnpaid,
                          onTap: () => nav.goToPayments(filter: 'Outstanding'),
                        ),
                        _MetricData(
                          'Daily Item Load',
                          '$todayPieces / $allActivePieces pcs',
                          Icons.checklist_rtl_outlined,
                          style: StatusColors.orderAccepted,
                          onTap: () => Get.toNamed(AppRoutes.dailyPacking),
                        ),
                        _MetricData(
                          'Delivery Item Map',
                          routeController.hasOrigin
                              ? '${routePlan.totalTravelKm.toStringAsFixed(1)} km'
                              : '${routePlan.stops.length} stops',
                          Icons.map_outlined,
                          style: StatusColors.orderOutForDelivery,
                          onTap: () => Get.toNamed(AppRoutes.deliveryMap),
                        ),
                        _MetricData(
                          'Product Catalog',
                          '${productsController.products.length} items',
                          Icons.cleaning_services_outlined,
                          style: StatusColors.stockIn,
                          onTap: () => Get.toNamed(AppRoutes.products),
                        ),
                      ];

                      return GridView.builder(
                        itemCount: metrics.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          childAspectRatio: aspectRatio,
                        ),
                        itemBuilder: (_, i) => _MetricCard(
                          data: metrics[i],
                          compact: width < 600,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Collected Earnings Summary',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final spacing = width < 600 ? 8.0 : 12.0;
                      final aspectRatio = width < 520
                          ? 0.95
                          : width < 840
                              ? 1.35
                              : 1.95;
                      final cards = [
                        _MetricData(
                          'Daily earnings',
                          AppFormatters.currency(
                            c.dailyEarnings,
                            compact: true,
                          ),
                          Icons.today_outlined,
                          onTap: () => nav.goToPayments(filter: 'All'),
                        ),
                        _MetricData(
                          'Weekly (7d)',
                          AppFormatters.currency(
                            c.weeklyEarnings,
                            compact: true,
                          ),
                          Icons.date_range_outlined,
                          onTap: () => nav.goToPayments(filter: 'All'),
                        ),
                        _MetricData(
                          'Monthly earnings',
                          AppFormatters.currency(
                            c.monthlyEarnings,
                            compact: true,
                          ),
                          Icons.calendar_month_outlined,
                          onTap: () => nav.goToPayments(filter: 'All'),
                        ),
                      ];
                      return GridView.builder(
                        itemCount: cards.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          childAspectRatio: aspectRatio,
                        ),
                        itemBuilder: (_, i) => _MetricCard(
                          data: cards[i],
                          compact: width < 600,
                        ),
                      );
                    },
                  ),
                  if (recentNewOrders.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Newly Placed Orders',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          onPressed: () => nav.goToOrders(filter: 'New'),
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final order in recentNewOrders) ...[
                      OrderCard(
                        order: order,
                        distanceKm: routeController.distanceFromOriginKm(order),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _MetricData {
  const _MetricData(
    this.title,
    this.value,
    this.icon, {
    this.style,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final StatusStyle? style;
  final VoidCallback? onTap;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.data, this.compact = false});

  final _MetricData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = data.style;
    final accentColor = s?.accent ?? AppTheme.green;
    final badgeBg = s?.background ?? AppTheme.paleGreen;
    final borderColor =
        s != null ? s.border.withOpacity(0.75) : const Color(0xFFE4ECE7);

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        onTap: data.onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 10 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: EdgeInsets.all(compact ? 5 : 7),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      data.icon,
                      color: s?.foreground ?? accentColor,
                      size: compact ? 16 : 19,
                    ),
                  ),
                  if (data.onTap != null)
                    Icon(
                      Icons.arrow_forward_ios,
                      size: compact ? 10 : 13,
                      color: Colors.black38,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  data.value,
                  style: TextStyle(
                    fontSize: compact ? 16 : 20,
                    fontWeight: FontWeight.bold,
                    color: s?.foreground ?? const Color(0xFF111827),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                data.title,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: compact ? 11 : 12,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
