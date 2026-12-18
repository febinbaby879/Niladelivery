import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../products/domain/entities/catalog_product.dart';
import '../../../products/presentation/controllers/products_controller.dart';
import '../../domain/entities/order_entity.dart';

/// Displays an easy-to-scan, structured list of ordered items, expanding any
/// combo products into their respective included items and piece counts.
class OrderItemsList extends StatelessWidget {
  const OrderItemsList({
    super.key,
    required this.items,
    this.catalogProducts,
    this.compact = true,
  });

  final List<ProductItem> items;
  final List<CatalogProduct>? catalogProducts;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Text(
          'No line items listed.',
          style: TextStyle(color: Colors.black54, fontSize: 13),
        ),
      );
    }

    if (catalogProducts == null && Get.isRegistered<ProductsController>()) {
      final prodCtrl = Get.find<ProductsController>();
      return Obx(
        () => _buildContent(prodCtrl.products.toList(growable: false)),
      );
    }

    return _buildContent(catalogProducts ?? const <CatalogProduct>[]);
  }

  Widget _buildContent(List<CatalogProduct> catalog) {
    var totalOrderUnits = 0;
    var totalPhysicalPieces = 0;
    var hasAnyCombo = false;

    final resolved = <_ResolvedOrderItem>[];
    for (final item in items) {
      totalOrderUnits += item.quantity;
      final subItems = _resolveComboItems(item, catalog);
      final isCombo = item.isCombo || subItems.isNotEmpty;
      if (isCombo) hasAnyCombo = true;

      if (subItems.isNotEmpty) {
        for (final sub in subItems) {
          totalPhysicalPieces += item.quantity * sub.quantity;
        }
      } else {
        totalPhysicalPieces += item.quantity;
      }

      resolved.add(
        _ResolvedOrderItem(
          item: item,
          isCombo: isCombo,
          comboItems: subItems,
        ),
      );
    }

    final pieceSummary = hasAnyCombo && totalPhysicalPieces != totalOrderUnits
        ? '$totalOrderUnits ordered · $totalPhysicalPieces pcs pack'
        : '$totalPhysicalPieces ${totalPhysicalPieces == 1 ? 'pc' : 'pcs'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Items (${items.length})',
              style: TextStyle(
                fontSize: compact ? 12 : 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF334155),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Text(
                pieceSummary,
                style: TextStyle(
                  fontSize: compact ? 10.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF334155),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < resolved.length; i++) ...[
          _StructuredOrderItemRow(
            index: i + 1,
            resolved: resolved[i],
            compact: compact,
          ),
          if (i < resolved.length - 1) SizedBox(height: compact ? 6 : 8),
        ],
      ],
    );
  }

  static List<ComboProductItem> _resolveComboItems(
    ProductItem item,
    List<CatalogProduct> catalog,
  ) {
    if (item.comboItems.isNotEmpty) return item.comboItems;
    final itemId = item.id.trim().toLowerCase();
    final itemName = item.name.trim().toLowerCase();
    for (final p in catalog) {
      final matchesId = itemId.isNotEmpty &&
          (p.id.trim().toLowerCase() == itemId ||
              p.docId.trim().toLowerCase() == itemId);
      final matchesName =
          itemName.isNotEmpty && p.name.trim().toLowerCase() == itemName;
      if ((matchesId || matchesName) && (p.isCombo || p.comboItems.isNotEmpty)) {
        return p.comboItems;
      }
    }
    return const [];
  }
}

class _ResolvedOrderItem {
  const _ResolvedOrderItem({
    required this.item,
    required this.isCombo,
    required this.comboItems,
  });

  final ProductItem item;
  final bool isCombo;
  final List<ComboProductItem> comboItems;
}

class _StructuredOrderItemRow extends StatelessWidget {
  const _StructuredOrderItemRow({
    required this.index,
    required this.resolved,
    required this.compact,
  });

  final int index;
  final _ResolvedOrderItem resolved;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final item = resolved.item;
    final isCombo = resolved.isCombo;
    const comboStyle = StatusColors.orderAccepted;

    final containerBg = isCombo
        ? comboStyle.background.withOpacity(0.32)
        : const Color(0xFFF8FBF9);
    final containerBorder =
        isCombo ? comboStyle.border : const Color(0xFFE0EBE4);
    final qtyBg = isCombo ? comboStyle.background : AppTheme.paleGreen;
    final qtyFg = isCombo ? comboStyle.foreground : AppTheme.darkGreen;
    final qtyBorder = isCombo ? comboStyle.border : const Color(0xFFB7DFC4);

    return Container(
      padding: EdgeInsets.all(compact ? 9 : 11),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: containerBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                constraints: BoxConstraints(minWidth: compact ? 36 : 42),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 7 : 9,
                  vertical: compact ? 4 : 5,
                ),
                decoration: BoxDecoration(
                  color: qtyBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: qtyBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      '×${item.quantity}',
                      style: TextStyle(
                        fontSize: compact ? 13 : 14,
                        fontWeight: FontWeight.w800,
                        color: qtyFg,
                      ),
                    ),
                    if (!compact)
                      Text(
                        '#$index',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: qtyFg.withOpacity(0.8),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (compact)
                          Text(
                            '$index.',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.black45,
                            ),
                          ),
                        Text(
                          item.name,
                          style: TextStyle(
                            fontSize: compact ? 13 : 14.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        if (isCombo)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: comboStyle.background,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: comboStyle.border),
                            ),
                            child: Text(
                              'COMBO',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: comboStyle.foreground,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${AppFormatters.currency(item.price, compact: true)} each'
                      '${!compact && item.id.isNotEmpty ? '  •  ID: ${item.id}' : ''}',
                      style: TextStyle(
                        fontSize: compact ? 11.5 : 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppFormatters.currency(item.lineTotal, compact: compact),
                style: TextStyle(
                  fontSize: compact ? 13 : 14.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          if (resolved.comboItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: comboStyle.border.withOpacity(0.75)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Combo includes (${item.quantity > 1 ? 'for ${item.quantity} combos' : '1 combo'}):',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: comboStyle.foreground,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final sub in resolved.comboItems)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(
                            Icons.subdirectory_arrow_right_rounded,
                            size: 14,
                            color: comboStyle.accent,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              sub.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: comboStyle.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item.quantity > 1
                                  ? '×${sub.quantity * item.quantity} pcs (${sub.quantity}×${item.quantity})'
                                  : '×${sub.quantity} ${sub.quantity == 1 ? 'pc' : 'pcs'}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: comboStyle.foreground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
