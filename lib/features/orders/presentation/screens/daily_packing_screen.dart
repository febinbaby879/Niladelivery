import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../controllers/orders_controller.dart';

class DailyPackingScreen extends StatefulWidget {
  const DailyPackingScreen({super.key});

  @override
  State<DailyPackingScreen> createState() => _DailyPackingScreenState();
}

class _DailyPackingScreenState extends State<DailyPackingScreen> {
  final _searchController = TextEditingController();
  DateTime? _selectedDate = DateTime.now();
  bool _activeOnly = true;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _showItemBreakdown(PackingItemSummary item) {
    Get.dialog<void>(
      Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${item.productName} (× ${item.totalQuantity} pcs)',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.orderCount} ${item.orderCount == 1 ? 'order' : 'orders'}  •  ${AppFormatters.currency(item.totalValue)}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const Divider(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: item.orderBreakdowns.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final b = item.orderBreakdowns[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('#${b.orderId} · ${b.customerName}'),
                        subtitle: b.viaCombo != null
                            ? Text(
                                'via ${b.viaCombo}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF6D28D9),
                                  fontWeight: FontWeight.w500,
                                ),
                              )
                            : null,
                        trailing: Text(
                          '× ${b.quantity}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.darkGreen,
                          ),
                        ),
                        onTap: () {
                          Get.back<void>();
                          Get.toNamed(
                            AppRoutes.orderDetail,
                            arguments: b.docId,
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Get.back<void>(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ordersController = Get.find<OrdersController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Item Load'),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: ordersController.refreshOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Obx(() {
        final allItems = ordersController.buildPackingList(
          dateFilter: _selectedDate,
          activeOnly: _activeOnly,
        );
        final q = _query.trim().toLowerCase();
        final items = q.isEmpty
            ? allItems
            : allItems
                .where(
                  (item) =>
                      item.productName.toLowerCase().contains(q) ||
                      item.productId.toLowerCase().contains(q) ||
                      item.orderBreakdowns.any(
                        (b) =>
                            b.orderId.toLowerCase().contains(q) ||
                            b.customerName.toLowerCase().contains(q) ||
                            (b.viaCombo?.toLowerCase().contains(q) ?? false),
                      ),
                )
                .toList();
        final totalPieces =
            items.fold<int>(0, (acc, item) => acc + item.totalQuantity);
        final totalValue =
            items.fold<double>(0, (acc, item) => acc + item.totalValue);

        return ResponsivePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              SearchInputField(
                controller: _searchController,
                hintText: 'Search item name, product ID, order ID or customer',
                hasQuery: _query.isNotEmpty,
                onChanged: (v) => setState(() => _query = v),
                onClear: () => setState(() => _query = ''),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Today'),
                    selected: _selectedDate != null &&
                        _isSameDay(_selectedDate!, DateTime.now()),
                    onSelected: (_) =>
                        setState(() => _selectedDate = DateTime.now()),
                  ),
                  ChoiceChip(
                    label: const Text('All Dates'),
                    selected: _selectedDate == null,
                    onSelected: (_) => setState(() => _selectedDate = null),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.calendar_today, size: 16),
                    label: Text(
                      _selectedDate == null
                          ? 'Pick date'
                          : AppFormatters.shortDate(_selectedDate),
                    ),
                    onPressed: _pickDate,
                  ),
                  FilterChip(
                    label: const Text('Active / Pending only'),
                    selected: _activeOnly,
                    onSelected: (v) => setState(() => _activeOnly = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                color: AppTheme.paleGreen,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      _StatPill(
                        label: 'Total Pieces to Pack',
                        value: '$totalPieces pcs',
                      ),
                      _StatPill(
                        label: 'Distinct Products',
                        value: '${items.length}',
                      ),
                      _StatPill(
                        label: 'Load Value',
                        value: AppFormatters.currency(totalValue),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: items.isEmpty
                    ? StateMessageView(
                        icon: Icons.inventory_2_outlined,
                        title: 'No items to pack',
                        subtitle: _selectedDate == null
                            ? 'No orders match the current filter.'
                            : 'No orders found for ${AppFormatters.shortDate(_selectedDate)}. Try "All Dates" to view all active orders.',
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final cols = width >= 1080 ? 4 : 3;
                          final spacing = width < 600 ? 8.0 : 12.0;
                          final aspectRatio = width < 520
                              ? 0.85
                              : width < 840
                                  ? 1.15
                                  : 1.35;

                          return GridView.builder(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: items.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              crossAxisSpacing: spacing,
                              mainAxisSpacing: spacing,
                              childAspectRatio: aspectRatio,
                            ),
                            itemBuilder: (_, i) => _PackingGridTile(
                              item: items[i],
                              compact: width < 600,
                              onTap: () => _showItemBreakdown(items[i]),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      }),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.darkGreen,
          ),
        ),
      ],
    );
  }
}

class _PackingGridTile extends StatelessWidget {
  const _PackingGridTile({
    required this.item,
    required this.compact,
    required this.onTap,
  });

  final PackingItemSummary item;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 10 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 8 : 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.paleGreen,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '× ${item.totalQuantity} pcs',
                    style: TextStyle(
                      fontSize: compact ? 12 : 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.darkGreen,
                    ),
                  ),
                ),
              ),
              Text(
                item.productName,
                style: TextStyle(
                  fontSize: compact ? 12 : 14,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${item.orderCount} ${item.orderCount == 1 ? 'order' : 'orders'} · ${AppFormatters.currency(item.totalValue, compact: true)}',
                style: TextStyle(
                  fontSize: compact ? 10 : 12,
                  color: Colors.black54,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
