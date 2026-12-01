import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/theme/status_colors.dart';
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
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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

        final filter = ordersController.paymentTabFilter.value;
        final nonCancelled =
            ordersController.orders.where((o) => !o.isCancelled).toList();
        final filtered = nonCancelled.where((o) {
          if (filter == 'Outstanding' && o.outstandingAmount <= 0) return false;
          if (filter == 'Paid' && !o.isPaid) return false;
          return ordersController.matchesOrderQuery(o, _query);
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
                      final width = constraints.maxWidth;
                      final spacing = width < 600 ? 8.0 : 12.0;
                      final aspectRatio = width < 520
                          ? 0.90
                          : width < 840
                              ? 1.25
                              : 1.85;
                      final compact = width < 600;
                      final cards = [
                        _SummaryTile(
                          'Delivered sales',
                          AppFormatters.currency(
                            dashboard.totalDeliveredSales,
                            compact: compact,
                          ),
                          Icons.storefront_outlined,
                          subtitle: 'Excludes cancelled',
                          compact: compact,
                        ),
                        _SummaryTile(
                          'Total collected',
                          AppFormatters.currency(
                            dashboard.totalCollected,
                            compact: compact,
                          ),
                          Icons.payments_outlined,
                          subtitle: 'Actual recorded',
                          compact: compact,
                        ),
                        _SummaryTile(
                          'Outstanding',
                          AppFormatters.currency(
                            dashboard.totalOutstanding,
                            compact: compact,
                          ),
                          Icons.account_balance_wallet_outlined,
                          subtitle: 'To collect',
                          compact: compact,
                        ),
                        _SummaryTile(
                          'Daily earnings',
                          AppFormatters.currency(
                            dashboard.dailyEarnings,
                            compact: compact,
                          ),
                          Icons.today_outlined,
                          subtitle: 'Today',
                          compact: compact,
                        ),
                        _SummaryTile(
                          'Weekly earnings',
                          AppFormatters.currency(
                            dashboard.weeklyEarnings,
                            compact: compact,
                          ),
                          Icons.date_range_outlined,
                          subtitle: 'Last 7 days',
                          compact: compact,
                        ),
                        _SummaryTile(
                          'Monthly earnings',
                          AppFormatters.currency(
                            dashboard.monthlyEarnings,
                            compact: compact,
                          ),
                          Icons.calendar_month_outlined,
                          subtitle: 'This month',
                          compact: compact,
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
                        itemBuilder: (_, i) => cards[i],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  SearchInputField(
                    controller: _searchController,
                    hintText:
                        'Search payment orders by ID, customer, phone or product',
                    hasQuery: _query.isNotEmpty,
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () => setState(() => _query = ''),
                  ),
                  const SizedBox(height: 12),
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
                      for (final option in [
                        ('Outstanding', StatusColors.paymentUnpaid),
                        ('Paid', StatusColors.paymentPaid),
                        ('All', StatusColors.neutral),
                      ])
                        ChoiceChip(
                          avatar: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: option.$2.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          label: Text(
                            option.$1,
                            style: TextStyle(
                              color: filter == option.$1
                                  ? option.$2.foreground
                                  : null,
                              fontWeight: filter == option.$1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                          selected: filter == option.$1,
                          selectedColor: option.$2.background,
                          side: BorderSide(
                            color: filter == option.$1
                                ? option.$2.border
                                : const Color(0xFFDCE5DF),
                          ),
                          onSelected: (_) => ordersController
                              .paymentTabFilter.value = option.$1,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: StateMessageView(
                        icon: Icons.payments_outlined,
                        title: 'No $filter orders',
                        subtitle: filter == 'Outstanding'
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
  const _SummaryTile(
    this.title,
    this.value,
    this.icon, {
    this.subtitle,
    this.compact = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final String? subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 10 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: AppTheme.green, size: compact ? 18 : 20),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: compact ? 16 : 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: compact ? 11 : 12,
                    color: Colors.black54,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && !compact)
                  Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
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
                  icon: const Icon(Icons.qr_code_2_outlined),
                  label: const Text('Collect / Record payment'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
