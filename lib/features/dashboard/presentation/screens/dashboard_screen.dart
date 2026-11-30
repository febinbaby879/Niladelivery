import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../../../orders/presentation/widgets/order_card.dart';
import '../controllers/dashboard_controller.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DashboardController>();
    final ordersController = Get.find<OrdersController>();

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
                        'Delivery & Payment Overview',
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
                      final crossAxisCount = width >= 920
                          ? 3
                          : width >= 540
                              ? 2
                              : 1;
                      final aspectRatio = width >= 920
                          ? 2.1
                          : width >= 540
                              ? 1.85
                              : 2.8;

                      final metrics = [
                        _MetricData(
                          'Total orders',
                          '${c.totalOrders}',
                          Icons.inventory_2_outlined,
                        ),
                        _MetricData(
                          'New orders',
                          '${c.newOrders}',
                          Icons.fiber_new_outlined,
                        ),
                        _MetricData(
                          'Pending orders',
                          '${c.pendingOrders}',
                          Icons.pending_actions_outlined,
                        ),
                        _MetricData(
                          'Out for delivery',
                          '${c.outForDeliveryOrders}',
                          Icons.local_shipping_outlined,
                        ),
                        _MetricData(
                          'Delivered orders',
                          '${c.deliveredOrders}',
                          Icons.task_alt,
                        ),
                        _MetricData(
                          'Cancelled orders',
                          '${c.cancelledOrders}',
                          Icons.cancel_outlined,
                        ),
                        _MetricData(
                          'Total delivered sales',
                          AppFormatters.currency(
                            c.totalDeliveredSales,
                            compact: true,
                          ),
                          Icons.storefront_outlined,
                        ),
                        _MetricData(
                          'Total amount collected',
                          AppFormatters.currency(
                            c.totalCollected,
                            compact: true,
                          ),
                          Icons.payments_outlined,
                        ),
                        _MetricData(
                          'Outstanding payments',
                          AppFormatters.currency(
                            c.totalOutstanding,
                            compact: true,
                          ),
                          Icons.account_balance_wallet_outlined,
                        ),
                      ];

                      return GridView.builder(
                        itemCount: metrics.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: aspectRatio,
                        ),
                        itemBuilder: (_, i) => _MetricCard(data: metrics[i]),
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
                      final wide = constraints.maxWidth >= 600;
                      final cards = [
                        _MetricCard(
                          data: _MetricData(
                            'Daily earnings',
                            AppFormatters.currency(
                              c.dailyEarnings,
                              compact: true,
                            ),
                            Icons.today_outlined,
                          ),
                        ),
                        _MetricCard(
                          data: _MetricData(
                            'Weekly earnings (7d)',
                            AppFormatters.currency(
                              c.weeklyEarnings,
                              compact: true,
                            ),
                            Icons.date_range_outlined,
                          ),
                        ),
                        _MetricCard(
                          data: _MetricData(
                            'Monthly earnings',
                            AppFormatters.currency(
                              c.monthlyEarnings,
                              compact: true,
                            ),
                            Icons.calendar_month_outlined,
                          ),
                        ),
                      ];
                      if (wide) {
                        return Row(
                          children: [
                            for (var i = 0; i < cards.length; i++) ...[
                              if (i > 0) const SizedBox(width: 12),
                              Expanded(child: cards[i]),
                            ],
                          ],
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            SizedBox(width: double.infinity, child: cards[i]),
                          ],
                        ],
                      );
                    },
                  ),
                  if (recentNewOrders.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'Newly Placed Orders',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final order in recentNewOrders) ...[
                      OrderCard(order: order),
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
  const _MetricData(this.title, this.value, this.icon);

  final String title;
  final String value;
  final IconData icon;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.data});

  final _MetricData data;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(data.icon, color: AppTheme.green),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                data.value,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              data.title,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
