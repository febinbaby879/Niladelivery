import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../domain/entities/order_entity.dart';
import '../controllers/orders_controller.dart';
import 'delivery_confirm_dialog.dart';
import 'payment_dialog.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    this.showDeliveryActions = true,
    this.distanceKm,
    this.stopNumber,
  });

  final OrderEntity order;
  final bool showDeliveryActions;
  final double? distanceKm;
  final int? stopNumber;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();
    final mapsUri = AppFormatters.buildMapsUri(
      mapUrl: order.mapUrl,
      latitude: order.latitude,
      longitude: order.longitude,
      address: order.deliveryAddress,
    );
    final statusStyle = StatusColors.forOrderStatus(order.effectiveStatus);

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusStyle.border.withOpacity(0.7)),
      ),
      child: InkWell(
        onTap: () => Get.toNamed(
          AppRoutes.orderDetail,
          arguments: order.docId,
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: statusStyle.accent, width: 4),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (stopNumber != null) ...[
                          CircleAvatar(
                            radius: 11,
                            backgroundColor: AppTheme.darkGreen,
                            child: Text(
                              '$stopNumber',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            '#${order.orderId}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(status: order.effectiveStatus),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    AppFormatters.dateTime(order.createdAt),
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  if (distanceKm != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.paleGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${distanceKm!.toStringAsFixed(1)} km away',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkGreen,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                order.customerName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                order.phoneNumber,
                style: const TextStyle(
                  color: AppTheme.darkGreen,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                order.deliveryAddress,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.black87, fontSize: 13),
              ),
              const Divider(height: 20),
              ...order.products.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${item.name} × ${item.quantity} (${AppFormatters.currency(item.price, compact: true)})',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        AppFormatters.currency(item.lineTotal),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 20),
              _amountRow('Total amount', order.totalAmount),
              _amountRow('Amount paid', order.collectedAmount),
              _amountRow('Outstanding', order.outstandingAmount, bold: true),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Payment status',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  PaymentBadge(status: order.effectivePaymentStatus),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (showDeliveryActions && order.isActive)
                    FilledButton(
                      onPressed: () => confirmAndMarkDelivered(
                        context,
                        controller,
                        order,
                      ),
                      child: const Text('Mark delivered'),
                    ),
                  if (!order.isCancelled && order.outstandingAmount > 0)
                    OutlinedButton(
                      onPressed: () =>
                          showRecordPaymentDialog(context, controller, order),
                      child: const Text('Collect / Record payment'),
                    ),
                  IconButton(
                    tooltip: 'Call customer',
                    onPressed: order.phoneNumber.isEmpty
                        ? null
                        : () => _launchExternal(
                              Uri.parse(
                                'tel:${AppFormatters.sanitizePhoneForDial(order.phoneNumber)}',
                              ),
                            ),
                    icon: const Icon(Icons.call_outlined, color: AppTheme.green),
                  ),
                  IconButton(
                    tooltip: 'WhatsApp customer',
                    onPressed: order.phoneNumber.isEmpty
                        ? null
                        : () => _launchExternal(
                              Uri.parse(
                                'https://wa.me/${AppFormatters.sanitizePhoneForWhatsApp(order.phoneNumber)}',
                              ),
                            ),
                    icon: const Icon(Icons.chat_outlined, color: AppTheme.green),
                  ),
                  if (mapsUri != null)
                    IconButton(
                      tooltip: 'Open in Google Maps',
                      onPressed: () => _launchExternal(mapsUri),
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
        ),
      ),
    );
  }

  Widget _amountRow(String label, double value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            Text(
              AppFormatters.currency(value),
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      );

  Future<void> _launchExternal(Uri uri) async {
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        AppLogger.error('LaunchUrl', 'Failed to launch $uri');
        Get.snackbar('Could not open link', uri.toString());
      }
    } catch (e, st) {
      AppLogger.error('LaunchUrl', e, st);
      Get.snackbar('Could not open link', uri.toString());
    }
  }
}
