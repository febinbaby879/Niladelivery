import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../../../orders/presentation/widgets/payment_dialog.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  String _filter = 'Outstanding';

  @override
  Widget build(BuildContext context) {
    final ordersController = Get.find<OrdersController>();
    final dashboard = Get.find<DashboardController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payments & Earnings'),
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
            title: 'Could not load payment records',
            subtitle: error,
            actionLabel: 'Retry',
            onAction: ordersController.startListening,
            isError: true,
          );
        }

        final nonCancelled =
            ordersController.orders.where((o) => !o.isCancelled).toList();
        final filtered = nonCancelled.where((o) {
          if (_filter == 'Outstanding') return o.outstandingAmount > 0;
          if (_filter == 'Paid') return o.isPaid;
          return true;
        }).toList();

        return RefreshIndicator(
          onRefresh: ordersController.refreshOrders,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: ResponsivePageContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 900
                          ? 3
                          : constraints.maxWidth >= 540
                              ? 2
                              : 1;
                      final cards = [
                        _SummaryTile(
                          'Delivered order value',
                          AppFormatters.currency(dashboard.totalDeliveredSales),
                          Icons.storefront_outlined,
                          subtitle: 'Excludes cancelled orders',
                        ),
                        _SummaryTile(
                          'Total collected',
                          AppFormatters.currency(dashboard.totalCollected),
                          Icons.payments_outlined,
                          subtitle: 'Actual payments recorded',
                        ),
                        _SummaryTile(
                          'Outstanding balance',
                          AppFormatters.currency(dashboard.totalOutstanding),
                          Icons.account_balance_wallet_outlined,
                          subtitle: 'Remaining to collect',
                        ),
                        _SummaryTile(
                          'Daily earnings',
                          AppFormatters.currency(dashboard.dailyEarnings),
                          Icons.today_outlined,
                          subtitle: 'Collected today',
                        ),
                        _SummaryTile(
                          'Weekly earnings',
                          AppFormatters.currency(dashboard.weeklyEarnings),
                          Icons.date_range_outlined,
                          subtitle: 'Last 7 days',
                        ),
                        _SummaryTile(
                          'Monthly earnings',
                          AppFormatters.currency(dashboard.monthlyEarnings),
                          Icons.calendar_month_outlined,
                          subtitle: 'Current month',
                        ),
                      ];

                      return GridView.builder(
                        itemCount: cards.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: cols == 1 ? 2.7 : 2.0,
                        ),
                        itemBuilder: (_, i) => cards[i],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Orders',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final option in const [
                        'Outstanding',
                        'Paid',
                        'All',
                      ])
                        ChoiceChip(
                          label: Text(option),
                          selected: _filter == option,
                          onSelected: (_) => setState(() => _filter = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: StateMessageView(
                        icon: Icons.payments_outlined,
                        title: 'No $_filter orders',
                        subtitle: _filter == 'Outstanding'
                            ? 'All active and delivered orders are fully settled.'
                            : 'No orders match this payment filter.',
                      ),
                    )
                  else
                    for (final order in filtered) ...[
                      _PaymentOrderCard(
                        order: order,
                        controller: ordersController,
                      ),
                      const SizedBox(height: 10),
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

class _SummaryTile extends StatelessWidget {
  const _SummaryTile(this.title, this.value, this.icon, {this.subtitle});

  final String title;
  final String value;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, color: AppTheme.green, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: const TextStyle(fontSize: 11, color: Colors.black45),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentOrderCard extends StatelessWidget {
  const _PaymentOrderCard({
    required this.order,
    required this.controller,
  });

  final OrderEntity order;
  final OrdersController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Get.toNamed(AppRoutes.orderDetail, arguments: order.docId),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '#${order.orderId} · ${order.customerName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  PaymentBadge(status: order.effectivePaymentStatus),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Order status: ${order.effectiveStatus}  •  ${AppFormatters.shortDate(order.createdAt)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const Divider(height: 18),
              Wrap(
                spacing: 20,
                runSpacing: 6,
                children: [
                  Text('Total: ${AppFormatters.currency(order.totalAmount)}'),
                  Text(
                    'Collected: ${AppFormatters.currency(order.collectedAmount)}',
                  ),
                  Text(
                    'Outstanding: ${AppFormatters.currency(order.outstandingAmount)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (order.paymentHistory.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'History: ${order.paymentHistory.map((p) => '${p.method} ${AppFormatters.currency(p.amount, compact: true)}').join(' · ')}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
              if (order.outstandingAmount > 0) ...[
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      showRecordPaymentDialog(context, controller, order),
                  icon: const Icon(Icons.add_card_outlined),
                  label: const Text('Record payment'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
