import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../../../orders/presentation/widgets/order_card.dart';

class CompletedOrdersScreen extends StatefulWidget {
  const CompletedOrdersScreen({super.key});

  @override
  State<CompletedOrdersScreen> createState() => _CompletedOrdersScreenState();
}

class _CompletedOrdersScreenState extends State<CompletedOrdersScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<OrdersController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivered Orders'),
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
            title: 'Could not load delivered orders',
            subtitle: error,
            actionLabel: 'Retry',
            onAction: c.startListening,
            isError: true,
          );
        }

        final filter = c.completedPaymentFilter.value;
        final query = c.deliveredSearchQuery.value;
        final list = c.deliveredOrders;

        return ResponsivePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              SearchInputField(
                controller: _searchController,
                hintText:
                    'Search delivered orders by ID, customer, phone or product',
                hasQuery: query.isNotEmpty,
                onChanged: (v) => c.deliveredSearchQuery.value = v,
                onClear: () => c.deliveredSearchQuery.value = '',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in const [
                    ('All', 'All delivered'),
                    (AppConstants.paymentPaid, 'Paid'),
                    (AppConstants.paymentPartiallyPaid, 'Partially Paid'),
                    (AppConstants.paymentUnpaid, 'Unpaid'),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: filter == option.$1,
                      onSelected: (_) =>
                          c.completedPaymentFilter.value = option.$1,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: list.isEmpty
                    ? StateMessageView(
                        icon: Icons.task_alt,
                        title: 'No delivered orders',
                        subtitle: query.isNotEmpty
                            ? 'Try clearing your search or switching filters.'
                            : (filter == 'All'
                                ? 'Orders marked as Delivered will appear here.'
                                : 'No delivered orders match the "$filter" filter.'),
                      )
                    : RefreshIndicator(
                        onRefresh: c.refreshOrders,
                        child: ResponsiveCardRows(
                          itemCount: list.length,
                          itemBuilder: (_, i) => OrderCard(
                            order: list[i],
                            showDeliveryActions: false,
                          ),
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
