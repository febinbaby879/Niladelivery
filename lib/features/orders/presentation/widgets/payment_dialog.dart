import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/order_entity.dart';
import '../controllers/orders_controller.dart';

Future<void> showRecordPaymentDialog(
  BuildContext context,
  OrdersController controller,
  OrderEntity order,
) {
  return Get.dialog<void>(
    _RecordPaymentDialog(controller: controller, order: order),
  );
}

class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({
    required this.controller,
    required this.order,
  });

  final OrdersController controller;
  final OrderEntity order;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  late final TextEditingController _amountController;
  final _noteController = TextEditingController();
  late String _selectedMethod;
  bool _isFullPayment = true;
  bool _saving = false;

  double get _fullOutstanding => widget.order.outstandingAmount;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: _fullOutstanding.toStringAsFixed(2),
    );
    _selectedMethod = AppConstants.paymentMethods.first;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _savePayment() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      Get.snackbar(
        'Invalid amount',
        'Enter a payment amount greater than zero.',
      );
      return;
    }
    if (amount > _fullOutstanding + 0.001) {
      Get.snackbar(
        'Amount exceeds balance',
        'Outstanding balance is ${AppFormatters.currency(_fullOutstanding)}.',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.controller.recordPayment(
        order: widget.order,
        amount: amount,
        method: _selectedMethod,
        note: _noteController.text.trim(),
      );
      Get.back<void>();
      Get.snackbar(
        'Payment recorded',
        '${AppFormatters.currency(amount)} ($_selectedMethod) saved.',
      );
    } catch (e, st) {
      AppLogger.error('PaymentDialog.save', e, st);
      if (mounted) setState(() => _saving = false);
      Get.snackbar(
        'Payment failed',
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final enteredAmount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final validQrAmount =
        enteredAmount > 0 ? enteredAmount : _fullOutstanding;
    final upiPayload = AppFormatters.buildUpiPaymentLink(
      amount: validQrAmount,
      orderId: widget.order.orderId,
    );
    final showQr = _selectedMethod == 'UPI' || _selectedMethod == 'Online';

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Collect & Record Payment (#${widget.order.orderId})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Total: ${AppFormatters.currency(widget.order.totalAmount)}  •  Paid: ${AppFormatters.currency(widget.order.collectedAmount)}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 4),
                Text(
                  'Outstanding: ${AppFormatters.currency(_fullOutstanding)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.darkGreen,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(
                        'Full (${AppFormatters.currency(_fullOutstanding, compact: true)})',
                      ),
                      selected: _isFullPayment,
                      onSelected: (_) {
                        setState(() {
                          _isFullPayment = true;
                          _amountController.text =
                              _fullOutstanding.toStringAsFixed(2);
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Custom / Partial'),
                      selected: !_isFullPayment,
                      onSelected: (_) {
                        setState(() => _isFullPayment = false);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (value) {
                    final parsed = double.tryParse(value.trim());
                    setState(() {
                      _isFullPayment = parsed != null &&
                          (parsed - _fullOutstanding).abs() < 0.01;
                    });
                  },
                  decoration: const InputDecoration(
                    labelText: 'Paid amount (₹)',
                    helperText:
                        'Auto-fills full balance; edit for partial payment.',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Payment method',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final method in AppConstants.paymentMethods)
                      ChoiceChip(
                        label: Text(method),
                        selected: _selectedMethod == method,
                        onSelected: (_) =>
                            setState(() => _selectedMethod = method),
                      ),
                  ],
                ),
                if (showQr && validQrAmount > 0) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F9F7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFDCE7E0)),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: Color(0xFF0E5A3E),
                              child: Text(
                                'f',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              AppConstants.upiPayeeName,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: SizedBox(
                            width: 185,
                            height: 185,
                            child: QrImageView(
                              data: upiPayload,
                              version: QrVersions.auto,
                              size: 185,
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.paleGreen,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Auto-filled amount: ${AppFormatters.currency(validQrAmount)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.darkGreen,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Flexible(
                              child: Text(
                                'UPI ID: ${AppConstants.upiId}',
                                style: TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copy UPI ID',
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                await Clipboard.setData(
                                  const ClipboardData(
                                    text: AppConstants.upiId,
                                  ),
                                );
                                Get.snackbar(
                                  'Copied',
                                  'UPI ID copied: ${AppConstants.upiId}',
                                );
                              },
                              icon: const Icon(Icons.copy, size: 16),
                            ),
                          ],
                        ),
                        const Text(
                          'Scan to pay with any UPI app',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    hintText: 'e.g. Paid via GPay QR / Cash at doorstep',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving ? null : () => Get.back<void>(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _savePayment,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Record paid amount'),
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
}
