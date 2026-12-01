import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../delivery/presentation/controllers/location_route_controller.dart';
import '../../domain/entities/order_entity.dart';
import '../controllers/orders_controller.dart';
import '../widgets/delivery_confirm_dialog.dart';
import '../widgets/payment_dialog.dart';

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.docId});

  final String docId;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Order Details')),
      body: Obx(() {
        final order = controller.findByDocId(docId);
        if (order == null) {
          return const StateMessageView(
            icon: Icons.receipt_long_outlined,
            title: 'Order not found',
            subtitle: 'This order may have been removed or is still loading.',
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: ResponsivePageContainer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 840;
                final leftColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CustomerCard(order: order),
                    const SizedBox(height: 12),
                    _ProductsCard(order: order),
                  ],
                );
                final rightColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DeliveryWorkflowCard(
                      order: order,
                      controller: controller,
                    ),
                    const SizedBox(height: 12),
                    _PaymentDetailsCard(
                      order: order,
                      controller: controller,
                    ),
                  ],
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: leftColumn),
                      const SizedBox(width: 16),
                      Expanded(flex: 5, child: rightColumn),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    leftColumn,
                    const SizedBox(height: 12),
                    rightColumn,
                  ],
                );
              },
            ),
          ),
        );
      }),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.order});

  final OrderEntity order;

  @override
  Widget build(BuildContext context) {
    final mapsUri = AppFormatters.buildMapsUri(
      mapUrl: order.mapUrl,
      latitude: order.latitude,
      longitude: order.longitude,
      address: order.deliveryAddress,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Order #${order.orderId}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                StatusBadge(status: order.effectiveStatus),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Placed: ${AppFormatters.dateTime(order.createdAt)}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const Divider(height: 22),
            const Text(
              'Customer Details',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 6),
            Text(
              order.customerName,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              order.phoneNumber,
              style: const TextStyle(
                color: AppTheme.darkGreen,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Delivery Address',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Text(order.deliveryAddress, style: const TextStyle(fontSize: 14)),
            if (order.latitude != null && order.longitude != null) ...[
              const SizedBox(height: 6),
              Builder(
                builder: (_) {
                  final routeCtrl = Get.isRegistered<LocationRouteController>()
                      ? Get.find<LocationRouteController>()
                      : null;
                  final km = routeCtrl?.distanceFromOriginKm(order);
                  return Text(
                    'GPS: ${order.latitude!.toStringAsFixed(5)}, ${order.longitude!.toStringAsFixed(5)}'
                    '${km != null ? '  •  ${km.toStringAsFixed(1)} km from start' : ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  );
                },
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: order.phoneNumber.isEmpty
                      ? null
                      : () => _openUri(
                            Uri.parse(
                              'tel:${AppFormatters.sanitizePhoneForDial(order.phoneNumber)}',
                            ),
                          ),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Call customer'),
                ),
                FilledButton.tonalIcon(
                  onPressed: order.phoneNumber.isEmpty
                      ? null
                      : () => _openUri(
                            Uri.parse(
                              'https://wa.me/${AppFormatters.sanitizePhoneForWhatsApp(order.phoneNumber)}',
                            ),
                          ),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('WhatsApp'),
                ),
                if (mapsUri != null)
                  FilledButton.icon(
                    onPressed: () => _openUri(mapsUri),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Open in Google Maps'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openUri(Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        AppLogger.error('OrderDetail.launchUrl', 'Failed to launch $uri');
        Get.snackbar('Could not open link', uri.toString());
      }
    } catch (e, st) {
      AppLogger.error('OrderDetail.launchUrl', e, st);
      Get.snackbar('Could not open link', uri.toString());
    }
  }
}

class _ProductsCard extends StatelessWidget {
  const _ProductsCard({required this.order});

  final OrderEntity order;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ordered Products',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const Divider(height: 20),
            if (order.products.isEmpty)
              const Text(
                'No line items listed.',
                style: TextStyle(color: Colors.black54),
              )
            else
              for (final item in order.products)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            Text(
                              '${item.quantity} × ${AppFormatters.currency(item.price)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppFormatters.currency(item.lineTotal),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Order Amount',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                Text(
                  AppFormatters.currency(order.totalAmount),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.darkGreen,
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

class _DeliveryWorkflowCard extends StatelessWidget {
  const _DeliveryWorkflowCard({
    required this.order,
    required this.controller,
  });

  final OrderEntity order;
  final OrdersController controller;

  @override
  Widget build(BuildContext context) {
    const steps = [
      AppConstants.statusPending,
      AppConstants.statusDelivered,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Delivery Status',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final s in steps)
                  Builder(
                    builder: (_) {
                      final active = _matchesStep(order, s);
                      final effectiveStyle = active
                          ? StatusColors.forOrderStatus(order.effectiveStatus)
                          : StatusColors.forOrderStatus(s);
                      return Chip(
                        avatar: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? effectiveStyle.accent
                                : Colors.black26,
                            shape: BoxShape.circle,
                          ),
                        ),
                        label: Text(
                          s == AppConstants.statusPending ? 'New / Pending' : s,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? effectiveStyle.foreground : null,
                          ),
                        ),
                        backgroundColor: active
                            ? effectiveStyle.background
                            : const Color(0xFFF3F5F4),
                        side: active
                            ? BorderSide(color: effectiveStyle.border)
                            : BorderSide.none,
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                if (order.isCancelled)
                  Chip(
                    avatar: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFDC2626),
                        shape: BoxShape.circle,
                      ),
                    ),
                    label: Text(
                      'Cancelled',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StatusColors.orderCancelled.foreground,
                      ),
                    ),
                    backgroundColor: StatusColors.orderCancelled.background,
                    side: BorderSide(color: StatusColors.orderCancelled.border),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (order.deliveredAt != null) ...[
              const SizedBox(height: 10),
              Text(
                'Delivered at: ${AppFormatters.dateTime(order.deliveredAt)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.darkGreen,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            if (order.updatedAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Last updated: ${AppFormatters.dateTime(order.updatedAt)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (order.isActive)
                  FilledButton(
                    onPressed: () => confirmAndMarkDelivered(
                      context,
                      controller,
                      order,
                    ),
                    child: const Text('Mark Delivered'),
                  ),
                if (order.isActive)
                  OutlinedButton(
                    onPressed: _confirmCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB71C1C),
                    ),
                    child: const Text('Cancel Order'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool _matchesStep(OrderEntity order, String step) {
    if (step == AppConstants.statusPending && order.isActive) return true;
    return order.effectiveStatus.toLowerCase() == step.toLowerCase();
  }

  Future<void> _setStatus(String status) async {
    try {
      await controller.updateStatus(order, status);
      Get.snackbar('Status updated', 'Order #${order.orderId} is now $status.');
    } catch (e, st) {
      AppLogger.error('OrderDetail.setStatus', e, st);
      Get.snackbar(
        'Update failed',
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> _confirmCancel() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Cancel order'),
        content: Text(
          'Cancel order #${order.orderId} for ${order.customerName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB71C1C),
            ),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _setStatus(AppConstants.statusCancelled);
    }
  }
}

class _PaymentDetailsCard extends StatelessWidget {
  const _PaymentDetailsCard({
    required this.order,
    required this.controller,
  });

  final OrderEntity order;
  final OrdersController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Payment Summary',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                PaymentBadge(status: order.effectivePaymentStatus),
              ],
            ),
            const Divider(height: 20),
            _row('Order Total', AppFormatters.currency(order.totalAmount)),
            _row(
              'Amount Collected',
              AppFormatters.currency(order.collectedAmount),
            ),
            _row(
              'Outstanding Balance',
              AppFormatters.currency(order.outstandingAmount),
              bold: true,
            ),
            if (!order.isCancelled && order.outstandingAmount > 0) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () =>
                    showRecordPaymentDialog(context, controller, order),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Record Payment'),
              ),
            ],
            if (order.paymentHistory.isNotEmpty) ...[
              const Divider(height: 24),
              const Text(
                'Payment History',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final payment in order.paymentHistory.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${payment.method} • ${AppFormatters.dateTime(payment.paidAt)}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            if (payment.note.isNotEmpty)
                              Text(
                                payment.note,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        AppFormatters.currency(payment.amount),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      );
}
