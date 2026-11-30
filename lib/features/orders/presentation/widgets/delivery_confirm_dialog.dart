import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/order_entity.dart';
import '../controllers/orders_controller.dart';

Future<bool> confirmAndMarkDelivered(
  BuildContext context,
  OrdersController controller,
  OrderEntity order,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Confirm Delivery'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mark order #${order.orderId} as Delivered?',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Text('Customer: ${order.customerName}'),
            if (order.deliveryAddress.isNotEmpty)
              Text(
                'Address: ${order.deliveryAddress}',
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: order.outstandingAmount > 0
                    ? const Color(0xFFFFF4E5)
                    : AppTheme.paleGreen,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                order.outstandingAmount > 0
                    ? 'Payment pending: ${AppFormatters.currency(order.outstandingAmount)} still outstanding.'
                    : 'Payment settled (${AppFormatters.currency(order.totalAmount)}).',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: order.outstandingAmount > 0
                      ? const Color(0xFF9A5B00)
                      : AppTheme.darkGreen,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Confirm Delivered'),
        ),
      ],
    ),
  );

  if (confirmed != true) return false;

  try {
    await controller.updateStatus(order, AppConstants.statusDelivered);
    Get.snackbar(
      'Order delivered',
      '#${order.orderId} marked as Delivered.',
    );
    return true;
  } catch (e, st) {
    AppLogger.error('ConfirmMarkDelivered', e, st);
    Get.snackbar(
      'Update failed',
      e.toString().replaceFirst('Exception: ', ''),
    );
    return false;
  }
}
