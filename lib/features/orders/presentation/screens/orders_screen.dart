import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../controllers/orders_controller.dart';
import '../widgets/order_card.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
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
        title: const Text('Current Orders'),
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
            title: 'Could not fetch orders',
            subtitle: error,
            actionLabel: 'Retry',
            onAction: c.startListening,
            isError: true,
          );
        }

        final list = c.currentOrders;
        final activeFilter = c.currentFilter.value;
        final query = c.searchQuery.value;

        return ResponsivePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 780;
                  final searchField = TextField(
                    controller: _searchController,
                    onChanged: (v) => c.searchQuery.value = v,
                    decoration: InputDecoration(
                      hintText:
                          'Search by order ID, customer, phone, address or product',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                c.searchQuery.value = '';
                              },
                              icon: const Icon(Icons.clear),
                            )
                          : null,
                      isDense: true,
                    ),
                  );
                  final filters = Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final option in const [
                        ('All', 'Pending / Active'),
                        ('New', 'New'),
                        ('Accepted', 'Accepted'),
                        ('Out for Delivery', 'Out for Delivery'),
                        ('Cancelled', 'Cancelled'),
                      ])
                        ChoiceChip(
                          label: Text(option.$2),
                          selected: activeFilter == option.$1,
                          onSelected: (_) => c.currentFilter.value = option.$1,
                        ),
                    ],
                  );
                  if (wide) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        searchField,
                        const SizedBox(height: 10),
                        filters,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      searchField,
                      const SizedBox(height: 10),
                      filters,
                    ],
                  );
                },
              ),
              const SizedBox(height: 6),
              Expanded(
                child: list.isEmpty
                    ? StateMessageView(
                        icon: Icons.inbox_outlined,
                        title: 'No matching orders',
                        subtitle: query.isNotEmpty
                            ? 'Try clearing your search or switching filters.'
                            : 'New orders from the Nila Home Care website appear here automatically.',
                      )
                    : RefreshIndicator(
                        onRefresh: c.refreshOrders,
                        child: ResponsiveCardRows(
                          itemCount: list.length,
                          itemBuilder: (_, i) => OrderCard(order: list[i]),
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
