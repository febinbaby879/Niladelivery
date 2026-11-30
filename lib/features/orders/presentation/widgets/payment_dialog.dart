import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/order_entity.dart';
import '../controllers/orders_controller.dart';

Future<void> showRecordPaymentDialog(
  BuildContext context,
  OrdersController controller,
  OrderEntity order,
) async {
  final amountController = TextEditingController(
    text: order.outstandingAmount.toStringAsFixed(2),
  );
  final noteController = TextEditingController();
  var selectedMethod = AppConstants.paymentMethods.first;
  var saving = false;

  await Get.dialog<void>(
    StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('Record payment (#${order.orderId})'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Total: ${AppFormatters.currency(order.totalAmount)}  •  Paid: ${AppFormatters.currency(order.collectedAmount)}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 4),
                Text(
                  'Outstanding: ${AppFormatters.currency(order.outstandingAmount)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount collected (₹)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedMethod,
                  items: AppConstants.paymentMethods
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => selectedMethod = v);
                  },
                  decoration:
                      const InputDecoration(labelText: 'Payment method'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    hintText: 'e.g. Partial cash at doorstep',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Get.back(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    final amount =
                        double.tryParse(amountController.text.trim());
                    if (amount == null || amount <= 0) {
                      Get.snackbar(
                        'Invalid amount',
                        'Enter a payment amount greater than zero.',
                      );
                      return;
                    }
                    if (amount > order.outstandingAmount + 0.001) {
                      Get.snackbar(
                        'Amount exceeds balance',
                        'Outstanding balance is ${AppFormatters.currency(order.outstandingAmount)}.',
                      );
                      return;
                    }
                    setState(() => saving = true);
                    try {
                      await controller.recordPayment(
                        order: order,
                        amount: amount,
                        method: selectedMethod,
                        note: noteController.text.trim(),
                      );
                      Get.back();
                      Get.snackbar(
                        'Payment recorded',
                        '${AppFormatters.currency(amount)} ($selectedMethod) saved.',
                      );
                    } catch (e, st) {
                      AppLogger.error('PaymentDialog.save', e, st);
                      setState(() => saving = false);
                      Get.snackbar(
                        'Payment failed',
                        e.toString().replaceFirst('Exception: ', ''),
                      );
                    }
                  },
            child: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save payment'),
          ),
        ],
      ),
    ),
  );

  amountController.dispose();
  noteController.dispose();
}
