import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../../../orders/presentation/widgets/delivery_confirm_dialog.dart';
import '../../../orders/presentation/widgets/order_items_list.dart';
import '../../../orders/presentation/widgets/payment_dialog.dart';
import '../controllers/location_route_controller.dart';

Future<void> showEditStartLocationDialog(
  BuildContext context,
  LocationRouteController routeController,
) async {
  final labelCtrl = TextEditingController(
    text: routeController.useCustomStart.value
        ? routeController.customStartLabel.value
        : 'Nila Home Care Hub',
  );
  final latCtrl = TextEditingController(
    text: routeController.activeOriginLat?.toStringAsFixed(6) ?? '',
  );
  final lngCtrl = TextEditingController(
    text: routeController.activeOriginLng?.toStringAsFixed(6) ?? '',
  );

  await Get.dialog<void>(
    Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Starting Location',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Orders are sorted nearest-first and route distance is calculated from this point.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async {
                    await routeController.switchToCurrentGps();
                    Get.back<void>();
                  },
                  icon: const Icon(Icons.my_location),
                  label: const Text('Use Current GPS Location'),
                ),
                const Divider(height: 24),
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Starting location name',
                    hintText: 'e.g. Kalpetta Warehouse',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration:
                            const InputDecoration(labelText: 'Latitude'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration:
                            const InputDecoration(labelText: 'Longitude'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Get.back<void>(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        final lat = double.tryParse(latCtrl.text.trim());
                        final lng = double.tryParse(lngCtrl.text.trim());
                        if (lat == null ||
                            lng == null ||
                            lat < -90 ||
                            lat > 90 ||
                            lng < -180 ||
                            lng > 180) {
                          Get.snackbar(
                            'Invalid coordinates',
                            'Enter valid latitude (-90..90) and longitude (-180..180).',
                          );
                          return;
                        }
                        routeController.setCustomStartLocation(
                          lat: lat,
                          lng: lng,
                          label: labelCtrl.text,
                        );
                        Get.back<void>();
                        Get.snackbar(
                          'Start location updated',
                          'Deliveries reordered from ${routeController.activeOriginLabel}.',
                        );
                      },
                      child: const Text('Save Start Location'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  labelCtrl.dispose();
  latCtrl.dispose();
  lngCtrl.dispose();
}

class DeliveryMapScreen extends StatefulWidget {
  const DeliveryMapScreen({super.key});

  @override
  State<DeliveryMapScreen> createState() => _DeliveryMapScreenState();
}

class _DeliveryMapScreenState extends State<DeliveryMapScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  RouteStop? _selectedStop;
  bool _pickStartOnMap = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersController = Get.find<OrdersController>();
    final routeController = Get.find<LocationRouteController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Map & Route'),
        actions: [
          IconButton(
            tooltip: 'Use current GPS',
            onPressed: routeController.fetchCurrentLocation,
            icon: const Icon(Icons.my_location),
          ),
          IconButton(
            tooltip: 'Edit start location',
            onPressed: () =>
                showEditStartLocationDialog(context, routeController),
            icon: const Icon(Icons.edit_location_alt_outlined),
          ),
        ],
      ),
      body: Obx(() {
        final active = ordersController.activeOrders
            .where((o) => ordersController.matchesOrderQuery(o, _query))
            .toList();
        final plan = routeController.buildRoutePlan(active);
        final fullMapsUri = routeController.buildFullRouteMapsUri(plan);

        LatLng center = const LatLng(11.6103, 76.0828);
        if (plan.originLat != null && plan.originLng != null) {
          center = LatLng(plan.originLat!, plan.originLng!);
        } else if (plan.stops.isNotEmpty) {
          center = LatLng(
            plan.stops.first.order.latitude!,
            plan.stops.first.order.longitude!,
          );
        }

        final routePoints = <LatLng>[
          if (plan.originLat != null && plan.originLng != null)
            LatLng(plan.originLat!, plan.originLng!),
          for (final stop in plan.stops)
            LatLng(stop.order.latitude!, stop.order.longitude!),
        ];

        final markers = <Marker>[
          if (plan.originLat != null && plan.originLng != null)
            Marker(
              point: LatLng(plan.originLat!, plan.originLng!),
              width: 44,
              height: 44,
              child: Tooltip(
                message: 'Start: ${plan.originLabel}',
                child: const CircleAvatar(
                  backgroundColor: AppTheme.darkGreen,
                  child: Icon(Icons.home, color: Colors.white, size: 22),
                ),
              ),
            ),
          for (final stop in plan.stops)
            Marker(
              point: LatLng(stop.order.latitude!, stop.order.longitude!),
              width: 40,
              height: 40,
              child: GestureDetector(
                onTap: () => setState(() => _selectedStop = stop),
                child: CircleAvatar(
                  backgroundColor: _selectedStop?.order.docId ==
                          stop.order.docId
                      ? const Color(0xFF111827)
                      : StatusColors.forOrderStatus(stop.order.effectiveStatus)
                          .accent,
                  child: Text(
                    '${stop.stopNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
        ];

        return Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: ResponsivePageContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Start: ${plan.originLabel}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Estimated delivery route: ${plan.totalTravelKm.toStringAsFixed(1)} km across ${plan.stops.length} GPS stops'
                              '${plan.ordersWithoutGps.isNotEmpty ? ' (${plan.ordersWithoutGps.length} missing GPS)' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilterChip(
                              avatar: const Icon(
                                Icons.touch_app_outlined,
                                size: 16,
                              ),
                              label: const Text('Tap map to set start'),
                              selected: _pickStartOnMap,
                              onSelected: (v) =>
                                  setState(() => _pickStartOnMap = v),
                            ),
                            if (fullMapsUri != null)
                              FilledButton.tonalIcon(
                                onPressed: () => _openUri(fullMapsUri),
                                icon: const Icon(Icons.directions_outlined),
                                label: const Text('Open Full Route'),
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (routeController.locationError.value != null &&
                        !routeController.hasOrigin) ...[
                      const SizedBox(height: 8),
                      Text(
                        routeController.locationError.value!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    SearchInputField(
                      controller: _searchController,
                      hintText:
                          'Search map stops by order ID, customer, phone or address',
                      hasQuery: _query.isNotEmpty,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () => setState(() => _query = ''),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  final mapWidget = Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: center,
                          initialZoom: 12,
                          onTap: (_, latLng) {
                            if (!_pickStartOnMap) return;
                            routeController.setCustomStartLocation(
                              lat: latLng.latitude,
                              lng: latLng.longitude,
                              label:
                                  'Pinned (${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)})',
                            );
                            setState(() => _pickStartOnMap = false);
                            Get.snackbar(
                              'Start location pinned',
                              'Route & order sorting updated.',
                            );
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.nila_delivery',
                          ),
                          if (routePoints.length >= 2)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: routePoints,
                                  strokeWidth: 4,
                                  color: AppTheme.green,
                                ),
                              ],
                            ),
                          MarkerLayer(markers: markers),
                        ],
                      ),
                      if (_selectedStop != null)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 12,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: _SelectedStopCard(
                                stop: _selectedStop!,
                                ordersController: ordersController,
                                onClose: () =>
                                    setState(() => _selectedStop = null),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );

                  final stopList = Container(
                    color: const Color(0xFFF7FAF8),
                    child: plan.stops.isEmpty
                        ? const StateMessageView(
                            icon: Icons.location_off_outlined,
                            title: 'No GPS stops to map',
                            subtitle:
                                'Active orders need latitude and longitude coordinates to appear on the map.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: plan.stops.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final stop = plan.stops[i];
                              final selected = _selectedStop?.order.docId ==
                                  stop.order.docId;
                              return Card(
                                color: selected
                                    ? AppTheme.paleGreen
                                    : Colors.white,
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: AppTheme.darkGreen,
                                    child: Text(
                                      '${stop.stopNumber}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    '#${stop.order.orderId} · ${stop.order.customerName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${stop.order.deliveryAddress}\nLeg: ${stop.legDistanceKm.toStringAsFixed(1)} km  •  From start: ${stop.distanceFromOriginKm.toStringAsFixed(1)} km',
                                  ),
                                  isThreeLine: true,
                                  trailing: Text(
                                    AppFormatters.currency(
                                      stop.order.outstandingAmount,
                                      compact: true,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  onTap: () {
                                    setState(() => _selectedStop = stop);
                                    _mapController.move(
                                      LatLng(
                                        stop.order.latitude!,
                                        stop.order.longitude!,
                                      ),
                                      14,
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                  );

                  if (wide) {
                    return Row(
                      children: [
                        Expanded(flex: 3, child: mapWidget),
                        const VerticalDivider(width: 1),
                        SizedBox(width: 360, child: stopList),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Expanded(flex: 3, child: mapWidget),
                      const Divider(height: 1),
                      Expanded(flex: 2, child: stopList),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _openUri(Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        AppLogger.error('DeliveryMap.openUri', 'Failed to open $uri');
      }
    } catch (e, st) {
      AppLogger.error('DeliveryMap.openUri', e, st);
    }
  }
}

class _SelectedStopCard extends StatelessWidget {
  const _SelectedStopCard({
    required this.stop,
    required this.ordersController,
    required this.onClose,
  });

  final RouteStop stop;
  final OrdersController ordersController;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final order = stop.order;
    final mapsUri = AppFormatters.buildMapsUri(
      mapUrl: order.mapUrl,
      latitude: order.latitude,
      longitude: order.longitude,
      address: order.deliveryAddress,
    );

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: AppTheme.darkGreen,
                  child: Text(
                    '${stop.stopNumber}',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '#${order.orderId} · ${order.customerName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            Text(
              '${order.deliveryAddress}  •  ${stop.distanceFromOriginKm.toStringAsFixed(1)} km from start',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            if (order.products.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: SingleChildScrollView(
                  child: OrderItemsList(
                    items: order.products,
                    compact: true,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonal(
                  onPressed: () =>
                      Get.toNamed(AppRoutes.orderDetail, arguments: order.docId),
                  child: const Text('Order Details'),
                ),
                if (order.isActive)
                  FilledButton(
                    onPressed: () => confirmAndMarkDelivered(
                      context,
                      ordersController,
                      order,
                    ),
                    child: const Text('Mark Delivered'),
                  ),
                if (order.outstandingAmount > 0)
                  OutlinedButton(
                    onPressed: () => showRecordPaymentDialog(
                      context,
                      ordersController,
                      order,
                    ),
                    child: const Text('Collect Payment'),
                  ),
                if (mapsUri != null)
                  IconButton(
                    tooltip: 'Navigate in Google Maps',
                    onPressed: () =>
                        launchUrl(mapsUri, mode: LaunchMode.externalApplication),
                    icon: const Icon(
                      Icons.directions_outlined,
                      color: AppTheme.green,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
