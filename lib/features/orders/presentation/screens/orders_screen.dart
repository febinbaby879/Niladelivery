import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../delivery/presentation/controllers/location_route_controller.dart';
import '../../../delivery/presentation/screens/delivery_map_screen.dart';
import '../controllers/orders_controller.dart';
import '../widgets/order_card.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _searchController = TextEditingController();
  Worker? _querySyncWorker;

  @override
  void initState() {
    super.initState();
    final c = Get.find<OrdersController>();
    _searchController.text = c.searchQuery.value;
    _querySyncWorker = ever<String>(c.searchQuery, (val) {
      if (_searchController.text != val) {
        _searchController.text = val;
      }
    });
  }

  @override
  void dispose() {
    _querySyncWorker?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<OrdersController>();
    final routeCtrl = Get.find<LocationRouteController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Current Orders'),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: c.refreshOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Obx(() {
        if (c.isLoading.value && c.orders.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final error = c.errorMessage.value;
        if (error != null && c.orders.isEmpty) {
          return StateMessageView(
            icon: Icons.error_outline,
            title: 'Could not fetch orders',
            subtitle: error,
            actionLabel: 'Retry',
            onAction: c.startListening,
            isError: true,
          );
        }

        final list = c.currentOrders;
        final activeFilter = c.currentFilter.value;
        final query = c.searchQuery.value;
        final plan = routeCtrl.buildRoutePlan(list);
        final stopByDocId = {
          for (final stop in plan.stops) stop.order.docId: stop,
        };

        return ResponsivePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Card(
                color: AppTheme.paleGreen,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Start: ${routeCtrl.activeOriginLabel}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppTheme.darkGreen,
                            ),
                          ),
                          Text(
                            routeCtrl.hasOrigin
                                ? 'Route distance: ${plan.totalTravelKm.toStringAsFixed(1)} km (${plan.stops.length} GPS stops)'
                                : (routeCtrl.locationError.value ??
                                    'Enable GPS or set a starting location to sort nearest orders first.'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FilterChip(
                            label: const Text('Nearest first'),
                            selected: c.sortByNearest.value,
                            onSelected: (v) => c.sortByNearest.value = v,
                            visualDensity: VisualDensity.compact,
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.edit_location_alt_outlined,
                              size: 16,
                            ),
                            label: const Text('Edit start'),
                            onPressed: () => showEditStartLocationDialog(
                              context,
                              routeCtrl,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          ActionChip(
                            avatar: routeCtrl.isLocating.value
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location, size: 16),
                            label: const Text('GPS'),
                            onPressed: routeCtrl.isLocating.value
                                ? null
                                : routeCtrl.switchToCurrentGps,
                            visualDensity: VisualDensity.compact,
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.map_outlined, size: 16),
                            label: const Text('Map'),
                            onPressed: () => Get.toNamed(AppRoutes.deliveryMap),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: (v) => c.searchQuery.value = v,
                decoration: InputDecoration(
                  hintText:
                      'Search by order ID, customer, phone, address or product',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            c.searchQuery.value = '';
                          },
                          icon: const Icon(Icons.clear),
                        )
                      : null,
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in [
                    ('All', 'Active / Pending', StatusColors.orderPending),
                    ('New', 'New', StatusColors.orderNew),
                    ('Cancelled', 'Cancelled', StatusColors.orderCancelled),
                    ('Everything', 'All Orders', StatusColors.neutral),
                  ])
                    ChoiceChip(
                      avatar: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: option.$3.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      label: Text(
                        option.$2,
                        style: TextStyle(
                          color: activeFilter == option.$1
                              ? option.$3.foreground
                              : null,
                          fontWeight: activeFilter == option.$1
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: activeFilter == option.$1,
                      selectedColor: option.$3.background,
                      side: BorderSide(
                        color: activeFilter == option.$1
                            ? option.$3.border
                            : const Color(0xFFDCE5DF),
                      ),
                      onSelected: (_) => c.currentFilter.value = option.$1,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: list.isEmpty
                    ? StateMessageView(
                        icon: Icons.inbox_outlined,
                        title: 'No matching orders',
                        subtitle: query.isNotEmpty
                            ? 'Try clearing your search or switching filters.'
                            : 'New orders from the Nila Home Care website appear here automatically.',
                      )
                    : RefreshIndicator(
                        onRefresh: c.refreshOrders,
                        child: ResponsiveCardRows(
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final order = list[i];
                            final stop = stopByDocId[order.docId];
                            return OrderCard(
                              order: order,
                              distanceKm: stop?.distanceFromOriginKm ??
                                  routeCtrl.distanceFromOriginKm(order),
                              stopNumber:
                                  c.sortByNearest.value && routeCtrl.hasOrigin
                                      ? stop?.stopNumber
                                      : null,
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
