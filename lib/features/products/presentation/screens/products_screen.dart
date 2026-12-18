import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/storage/web_storage.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/product_image_helper.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../domain/entities/catalog_product.dart';
import '../controllers/products_controller.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _exportProducts({required bool csv}) async {
    final c = Get.find<ProductsController>();
    final dateTag = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final filename =
        csv ? 'nila-products-$dateTag.csv' : 'nila-products-$dateTag.json';
    final content = csv ? c.exportProductsCsv() : c.exportProductsJson();
    final mime =
        csv ? 'text/csv;charset=utf-8' : 'application/json;charset=utf-8';
    if (downloadTextFile(filename, content, mimeType: mime)) {
      Get.snackbar('Exported', 'Downloaded $filename');
      return;
    }
    await Clipboard.setData(ClipboardData(text: content));
    Get.snackbar('Copied', 'Products backup copied to clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<ProductsController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Catalog'),
        actions: [
          IconButton(
            tooltip: 'Export Spreadsheet (.csv)',
            onPressed: () => _exportProducts(csv: true),
            icon: const Icon(Icons.table_view_outlined),
          ),
          IconButton(
            tooltip: 'Export JSON (.json)',
            onPressed: () => _exportProducts(csv: false),
            icon: const Icon(Icons.data_object_outlined),
          ),
          IconButton(
            tooltip: 'Refresh products',
            onPressed: c.refreshProducts,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProductDialog(context, c),
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Add Product'),
      ),
      body: Obx(() {
        if (c.isLoading.value && c.products.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final error = c.errorMessage.value;
        if (error != null && c.products.isEmpty) {
          return StateMessageView(
            icon: Icons.error_outline,
            title: 'Could not load products',
            subtitle: error,
            actionLabel: 'Retry',
            onAction: c.startListening,
            isError: true,
          );
        }

        final allProducts = c.products;
        final inStockCount = allProducts.where((p) => p.inStock).length;
        final outStockCount = allProducts.length - inStockCount;
        final comboCount = allProducts.where((p) => p.isCombo).length;
        final list = c.filteredProducts;
        final filter = c.stockFilter.value;
        final typeFilter = c.typeFilter.value;

        return ResponsivePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.paleGreen, Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFD0E5D7)),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.green,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.cleaning_services_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${allProducts.length} Catalog Products',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AppTheme.darkGreen,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '$inStockCount In Stock',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: StatusColors.stockIn.foreground,
                                  ),
                                ),
                                const Text(
                                  '•',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black38,
                                  ),
                                ),
                                Text(
                                  '$outStockCount Out of Stock',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: StatusColors.stockOut.foreground,
                                  ),
                                ),
                                const Text(
                                  '•',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black38,
                                  ),
                                ),
                                Text(
                                  '$comboCount Combos',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: StatusColors.orderAccepted.foreground,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final option in [
                          ('All', StatusColors.neutral),
                          ('In Stock', StatusColors.stockIn),
                          ('Out of Stock', StatusColors.stockOut),
                        ])
                          ChoiceChip(
                            avatar: Container(
                              width: 8,
                              height: 8,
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
                            onSelected: (_) => c.stockFilter.value = option.$1,
                            visualDensity: VisualDensity.compact,
                          ),
                        for (final kind in [
                          ('Single', 'Single', StatusColors.stockIn),
                          ('Combo', 'Combos', StatusColors.orderAccepted),
                        ])
                          ChoiceChip(
                            avatar: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: kind.$3.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            label: Text(
                              kind.$2,
                              style: TextStyle(
                                color: typeFilter == kind.$1
                                    ? kind.$3.foreground
                                    : null,
                                fontWeight: typeFilter == kind.$1
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                            selected: typeFilter == kind.$1,
                            selectedColor: kind.$3.background,
                            side: BorderSide(
                              color: typeFilter == kind.$1
                                  ? kind.$3.border
                                  : const Color(0xFFDCE5DF),
                            ),
                            onSelected: (selected) => c.typeFilter.value =
                                selected ? kind.$1 : 'All',
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SearchInputField(
                controller: _searchController,
                hintText: 'Search products by name, ID, category or description',
                hasQuery: c.searchQuery.value.isNotEmpty,
                onChanged: (v) => c.searchQuery.value = v,
                onClear: () => c.searchQuery.value = '',
              ),
              const SizedBox(height: 10),
              Expanded(
                child: list.isEmpty
                    ? const StateMessageView(
                        icon: Icons.cleaning_services_outlined,
                        title: 'No products found',
                        subtitle:
                            'Tap "Add Product" to create your first Nila Home Care product.',
                      )
                    : RefreshIndicator(
                        onRefresh: c.refreshProducts,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            final cols = width >= 1080 ? 4 : 3;
                            final spacing = width < 600 ? 8.0 : 12.0;
                            final aspectRatio = width < 480
                                ? 0.52
                                : width < 720
                                    ? 0.64
                                    : 0.74;

                            return GridView.builder(
                              padding: const EdgeInsets.only(bottom: 84),
                              itemCount: list.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                crossAxisSpacing: spacing,
                                mainAxisSpacing: spacing,
                                childAspectRatio: aspectRatio,
                              ),
                              itemBuilder: (_, i) => _ProductGridTile(
                                product: list[i],
                                controller: c,
                                compact: width < 600,
                                onEdit: () =>
                                    _showProductDialog(context, c, list[i]),
                              ),
                            );
                          },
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

class _ProductGridTile extends StatelessWidget {
  const _ProductGridTile({
    required this.product,
    required this.controller,
    required this.compact,
    required this.onEdit,
  });

  final CatalogProduct product;
  final ProductsController controller;
  final bool compact;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final stockStyle = StatusColors.forStock(inStock: product.inStock);

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: stockStyle.border.withOpacity(0.75)),
      ),
      child: InkWell(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: stockStyle.background.withOpacity(0.35),
                    ),
                    child: _ProductImageView(
                      imageUrl: product.imageUrl,
                      inStock: product.inStock,
                      compact: compact,
                    ),
                  ),
                  Positioned(
                    top: compact ? 6 : 8,
                    right: compact ? 6 : 8,
                    child: StockStatusBadge(
                      inStock: product.inStock,
                      compact: compact,
                    ),
                  ),
                  if (product.isCombo)
                    Positioned(
                      top: compact ? 6 : 8,
                      left: compact ? 6 : 8,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 5 : 7,
                          vertical: compact ? 2 : 3,
                        ),
                        decoration: BoxDecoration(
                          color: StatusColors.orderAccepted.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: StatusColors.orderAccepted.border,
                          ),
                        ),
                        child: Text(
                          compact
                              ? 'COMBO'
                              : 'COMBO · ${product.totalComboPieces} pcs',
                          style: TextStyle(
                            fontSize: compact ? 8.5 : 10,
                            fontWeight: FontWeight.w800,
                            color: StatusColors.orderAccepted.foreground,
                          ),
                        ),
                      ),
                    ),
                  if (product.images.length > 1)
                    Positioned(
                      bottom: compact ? 6 : 8,
                      right: compact ? 6 : 8,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 6 : 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.68),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.collections_outlined,
                              size: compact ? 10 : 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${product.images.length}',
                              style: TextStyle(
                                fontSize: compact ? 10 : 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 6,
              child: Padding(
                padding: EdgeInsets.all(compact ? 8 : 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: TextStyle(
                        fontSize: compact ? 11.5 : 14,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (product.category.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 5 : 7,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          product.category,
                          style: TextStyle(
                            fontSize: compact ? 9 : 10.5,
                            color: const Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    if (product.isCombo && product.comboItems.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 5 : 7,
                            vertical: compact ? 3 : 4,
                          ),
                          decoration: BoxDecoration(
                            color: StatusColors.orderAccepted.background
                                .withOpacity(0.45),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: StatusColors.orderAccepted.border
                                  .withOpacity(0.65),
                            ),
                          ),
                          child: Text(
                            product.comboItems
                                .map((ci) => '${ci.name} ×${ci.quantity}')
                                .join(' + '),
                            style: TextStyle(
                              fontSize: compact ? 9 : 11,
                              fontWeight: FontWeight.w600,
                              color: StatusColors.orderAccepted.foreground,
                              height: 1.2,
                            ),
                            maxLines: compact ? 2 : 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ] else if (!compact && product.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Expanded(
                        child: Text(
                          product.description,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.black54,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ] else
                      const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              AppFormatters.currency(
                                product.price,
                                compact: true,
                              ),
                              style: TextStyle(
                                fontSize: compact ? 13.5 : 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.darkGreen,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _MiniActionButton(
                          tooltip: product.inStock
                              ? 'Mark Out of Stock'
                              : 'Mark In Stock',
                          icon: product.inStock
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: stockStyle.foreground,
                          background: stockStyle.background,
                          compact: compact,
                          onTap: () => _toggleStock(controller, product),
                        ),
                        _MiniActionButton(
                          tooltip: 'Edit product',
                          icon: Icons.edit_outlined,
                          color: AppTheme.darkGreen,
                          background: AppTheme.paleGreen,
                          compact: compact,
                          onTap: onEdit,
                        ),
                        _MiniActionButton(
                          tooltip: 'Delete product',
                          icon: Icons.delete_outline,
                          color: StatusColors.orderCancelled.foreground,
                          background: StatusColors.orderCancelled.background,
                          compact: compact,
                          onTap: () => _confirmDelete(controller, product),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStock(
    ProductsController controller,
    CatalogProduct product,
  ) async {
    try {
      await controller.updateProduct(
        product.copyWith(inStock: !product.inStock),
      );
    } catch (e, st) {
      AppLogger.error('ProductTile.toggleStock', e, st);
      Get.snackbar('Update failed', e.toString());
    }
  }
}

class _MiniActionButton extends StatelessWidget {
  const _MiniActionButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.background,
    required this.compact,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final Color background;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.all(compact ? 4 : 6),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: compact ? 14 : 16,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _ProductImageView extends StatelessWidget {
  const _ProductImageView({
    required this.imageUrl,
    required this.inStock,
    required this.compact,
  });

  final String imageUrl;
  final bool inStock;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl.trim();
    if (trimmed.isNotEmpty) {
      final decoded = ProductImageHelper.decodeDataUrl(trimmed);
      if (decoded != null) {
        return Image.memory(
          decoded,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(),
        );
      }
      return Image.network(
        trimmed,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    final style = StatusColors.forStock(inStock: inStock);
    return Center(
      child: CircleAvatar(
        radius: compact ? 20 : 26,
        backgroundColor: Colors.white,
        child: Icon(
          Icons.cleaning_services_outlined,
          size: compact ? 20 : 26,
          color: style.accent,
        ),
      ),
    );
  }
}

Future<bool> _confirmDelete(
  ProductsController controller,
  CatalogProduct product,
) async {
  final confirmed = await Get.dialog<bool>(
    AlertDialog(
      title: const Text('Delete product'),
      content: Text('Delete "${product.name}" (${product.id})?'),
      actions: [
        TextButton(
          onPressed: () => Get.back(result: false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Get.back(result: true),
          style: FilledButton.styleFrom(
            backgroundColor: StatusColors.orderCancelled.accent,
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    try {
      await controller.deleteProduct(product.docId);
      Get.snackbar('Deleted', '${product.name} removed.');
      return true;
    } catch (e, st) {
      AppLogger.error('ProductTile.delete', e, st);
      Get.snackbar('Delete failed', e.toString());
    }
  }
  return false;
}

Future<void> _showProductDialog(
  BuildContext context,
  ProductsController controller, [
  CatalogProduct? existing,
]) {
  return Get.dialog<void>(
    _ProductEditorDialog(controller: controller, existing: existing),
  );
}

class _ProductEditorDialog extends StatefulWidget {
  const _ProductEditorDialog({
    required this.controller,
    this.existing,
  });

  final ProductsController controller;
  final CatalogProduct? existing;

  @override
  State<_ProductEditorDialog> createState() => _ProductEditorDialogState();
}

class _ProductEditorDialogState extends State<_ProductEditorDialog> {
  late final TextEditingController _idCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _descriptionCtrl;
  final _customItemCtrl = TextEditingController();
  late bool _inStock;
  late bool _isCombo;
  late List<ComboProductItem> _comboItems;
  late List<String> _images;
  String? _selectedCatalogProductId;
  String? _imageError;
  bool _pickingImage = false;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _idCtrl = TextEditingController(text: e?.id ?? '');
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _priceCtrl = TextEditingController(
      text: e != null ? e.price.toStringAsFixed(2) : '',
    );
    _categoryCtrl = TextEditingController(text: e?.category ?? '');
    _descriptionCtrl = TextEditingController(text: e?.description ?? '');
    _inStock = e?.inStock ?? true;
    _isCombo = e?.isCombo ?? false;
    _comboItems = List<ComboProductItem>.from(e?.comboItems ?? const []);
    _images = List<String>.from(e?.images ?? const []);
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _categoryCtrl.dispose();
    _descriptionCtrl.dispose();
    _customItemCtrl.dispose();
    super.dispose();
  }

  List<CatalogProduct> get _availableCatalogItems {
    final editingDocId = widget.existing?.docId;
    return widget.controller.products
        .where((p) => !p.isCombo && p.docId != editingDocId)
        .toList();
  }

  void _addCatalogItemToCombo(CatalogProduct product) {
    setState(() {
      final idx = _comboItems.indexWhere(
        (ci) =>
            ci.productId.isNotEmpty &&
            ci.productId.toLowerCase() == product.id.toLowerCase(),
      );
      if (idx != -1) {
        _comboItems[idx] = _comboItems[idx].copyWith(
          quantity: _comboItems[idx].quantity + 1,
        );
      } else {
        _comboItems.add(
          ComboProductItem(
            productId: product.id,
            name: product.name,
            quantity: 1,
            unitPrice: product.price,
          ),
        );
      }
      _selectedCatalogProductId = null;
    });
  }

  void _addCustomItemToCombo() {
    final name = _customItemCtrl.text.trim();
    if (name.isEmpty) return;
    final generatedId = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    setState(() {
      final idx = _comboItems.indexWhere(
        (ci) => ci.name.trim().toLowerCase() == name.toLowerCase(),
      );
      if (idx != -1) {
        _comboItems[idx] = _comboItems[idx].copyWith(
          quantity: _comboItems[idx].quantity + 1,
        );
      } else {
        _comboItems.add(
          ComboProductItem(
            productId: generatedId.isEmpty ? name : generatedId,
            name: name,
            quantity: 1,
          ),
        );
      }
      _customItemCtrl.clear();
    });
  }

  void _updateComboItemQty(int index, int delta) {
    final nextQty = _comboItems[index].quantity + delta;
    setState(() {
      if (nextQty <= 0) {
        _comboItems.removeAt(index);
      } else {
        _comboItems[index] = _comboItems[index].copyWith(quantity: nextQty);
      }
    });
  }

  Future<void> _pickImages() async {
    setState(() {
      _pickingImage = true;
      _imageError = null;
    });
    try {
      final pickedList = await pickProductImageFiles();
      if (!mounted) return;
      if (pickedList.isNotEmpty) {
        final next = <String>[
          ..._images,
          for (final item in pickedList) item.dataUrl,
        ];
        ProductImageHelper.validateImageArrayTotalSize(next);
        setState(() {
          _images = next;
          _imageError = null;
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() => _imageError = e.message);
      }
    } catch (e, st) {
      AppLogger.error('ProductDialog.pickImages', e, st);
      if (mounted) {
        setState(
          () => _imageError =
              'Could not load image. Please select valid PNG or WebP files.',
        );
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  void _removeImageAt(int index) {
    setState(() {
      _images = List<String>.from(_images)..removeAt(index);
      _imageError = null;
    });
  }

  void _makeCoverImage(int index) {
    if (index <= 0 || index >= _images.length) return;
    final next = List<String>.from(_images);
    final selected = next.removeAt(index);
    next.insert(0, selected);
    setState(() => _images = next);
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim());
    var id = _idCtrl.text.trim();
    if (id.isEmpty && name.isNotEmpty) {
      id = name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
    }

    if (name.isEmpty || id.isEmpty || price == null || price < 0) {
      Get.snackbar(
        'Check product fields',
        'Enter a valid product name, ID, and non-negative price.',
      );
      return;
    }

    if (_isCombo && _comboItems.isEmpty) {
      Get.snackbar(
        'Combo items required',
        'Add at least one included product to this combo pack.',
      );
      return;
    }

    final finalComboItems = _isCombo
        ? List<ComboProductItem>.unmodifiable(_comboItems)
        : const <ComboProductItem>[];

    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await widget.controller.updateProduct(
          widget.existing!.copyWith(
            id: id,
            name: name,
            price: price,
            category: _categoryCtrl.text.trim(),
            description: _descriptionCtrl.text.trim(),
            inStock: _inStock,
            images: List<String>.unmodifiable(_images),
            isCombo: _isCombo,
            comboItems: finalComboItems,
          ),
        );
      } else {
        await widget.controller.addProduct(
          id: id,
          name: name,
          price: price,
          category: _categoryCtrl.text.trim(),
          description: _descriptionCtrl.text.trim(),
          inStock: _inStock,
          images: List<String>.unmodifiable(_images),
          isCombo: _isCombo,
          comboItems: finalComboItems,
        );
      }
      Get.back<void>();
      Get.snackbar(
        _isEditing ? 'Product updated' : 'Product added',
        '$name (${AppFormatters.currency(price)}) saved.',
      );
    } catch (e, st) {
      AppLogger.error('ProductDialog.save', e, st);
      if (mounted) setState(() => _saving = false);
      Get.snackbar(
        'Save failed',
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stockStyle = StatusColors.forStock(inStock: _inStock);
    final coverImage = _images.isNotEmpty ? _images.first : '';
    final formatBadge = ProductImageHelper.formatLabelFromUrl(coverImage);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.darkGreen, AppTheme.green],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _isEditing
                            ? Icons.edit_outlined
                            : Icons.add_photo_alternate_outlined,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEditing ? 'Edit Product' : 'Create Product',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            'Upload PNG or WebP image & product details',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _saving ? null : () => Get.back<void>(),
                      icon: const Icon(Icons.close, color: Colors.white),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6FAF7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _imageError != null
                              ? StatusColors.orderCancelled.border
                              : const Color(0xFFD5E6DA),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 80,
                                  height: 80,
                                  color: Colors.white,
                                  child: coverImage.isNotEmpty
                                      ? _ProductImageView(
                                          imageUrl: coverImage,
                                          inStock: _inStock,
                                          compact: false,
                                        )
                                      : Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.image_outlined,
                                              size: 30,
                                              color: Colors.grey.shade500,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'No Image',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Flexible(
                                          child: Text(
                                            'Product Images',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                StatusColors.orderNew.background,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            formatBadge ??
                                                '${_images.length} saved',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: StatusColors
                                                  .orderNew.foreground,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'PNG or WebP format only • Stored as string array (${_images.length})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    FilledButton.tonalIcon(
                                      onPressed: _pickingImage || _saving
                                          ? null
                                          : _pickImages,
                                      icon: _pickingImage
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.upload_file_outlined,
                                              size: 18,
                                            ),
                                      label: Text(
                                        _images.isEmpty
                                            ? 'Upload PNG / WebP'
                                            : 'Add PNG / WebP',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (_images.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 72,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _images.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, index) {
                                  final img = _images[index];
                                  final isCover = index == 0;
                                  return Stack(
                                    children: [
                                      InkWell(
                                        onTap: () => _makeCoverImage(index),
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          width: 72,
                                          height: 72,
                                          clipBehavior: Clip.antiAlias,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: isCover
                                                  ? AppTheme.green
                                                  : const Color(0xFFD5E6DA),
                                              width: isCover ? 2 : 1,
                                            ),
                                          ),
                                          child: _ProductImageView(
                                            imageUrl: img,
                                            inStock: _inStock,
                                            compact: true,
                                          ),
                                        ),
                                      ),
                                      if (isCover)
                                        Positioned(
                                          left: 4,
                                          bottom: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.darkGreen,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Cover',
                                              style: TextStyle(
                                                fontSize: 9,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        top: 3,
                                        right: 3,
                                        child: InkWell(
                                          onTap: _saving
                                              ? null
                                              : () => _removeImageAt(index),
                                          child: Container(
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              color: StatusColors
                                                  .orderCancelled.accent,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.close,
                                              size: 13,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_imageError != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: StatusColors.orderCancelled.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: StatusColors.orderCancelled.border,
                          ),
                        ),
                        child: Text(
                          _imageError!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: StatusColors.orderCancelled.foreground,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Product name',
                        prefixIcon: Icon(Icons.cleaning_services_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _idCtrl,
                      enabled: !_isEditing,
                      decoration: const InputDecoration(
                        labelText: 'Product ID (optional, auto-generated)',
                        hintText: 'e.g. dishwash',
                        prefixIcon: Icon(Icons.tag),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _priceCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Price (₹)',
                              prefixIcon: Icon(Icons.currency_rupee),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _categoryCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _descriptionCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildComboSection(),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: stockStyle.background.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: stockStyle.border),
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _inStock ? 'In Stock (Available)' : 'Out of Stock',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: stockStyle.foreground,
                          ),
                        ),
                        value: _inStock,
                        onChanged: (v) => setState(() => _inStock = v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (_isEditing) ...[
                          TextButton.icon(
                            onPressed: _saving
                                ? null
                                : () async {
                                    final deleted = await _confirmDelete(
                                      widget.controller,
                                      widget.existing!,
                                    );
                                    if (deleted && mounted) {
                                      Get.back<void>();
                                    }
                                  },
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Delete'),
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  StatusColors.orderCancelled.accent,
                            ),
                          ),
                          const Spacer(),
                        ],
                        TextButton(
                          onPressed: _saving ? null : () => Get.back<void>(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  _isEditing
                                      ? Icons.save_outlined
                                      : Icons.add_circle_outline,
                                  size: 18,
                                ),
                          label: Text(
                            _isEditing ? 'Save Changes' : 'Create Product',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComboSection() {
    const comboStyle = StatusColors.orderAccepted;
    final catalogOptions = _availableCatalogItems;
    final itemsValueSum = _comboItems.fold<double>(
      0,
      (sum, item) => sum + (item.unitPrice * item.quantity),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isCombo
            ? comboStyle.background.withOpacity(0.32)
            : const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isCombo ? comboStyle.border : const Color(0xFFDDE4EB),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            secondary: CircleAvatar(
              radius: 16,
              backgroundColor:
                  _isCombo ? comboStyle.background : const Color(0xFFE2E8F0),
              child: Icon(
                Icons.layers_outlined,
                size: 18,
                color: _isCombo ? comboStyle.foreground : Colors.black54,
              ),
            ),
            title: Text(
              'Combo Product',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _isCombo ? comboStyle.foreground : null,
              ),
            ),
            subtitle: const Text(
              'Bundle multiple products; orders & packing expand them automatically',
              style: TextStyle(fontSize: 11.5),
            ),
            value: _isCombo,
            onChanged: (v) => setState(() => _isCombo = v),
          ),
          if (_isCombo) ...[
            const Divider(height: 16),
            if (catalogOptions.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                value: _selectedCatalogProductId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Add item from catalog',
                  prefixIcon: Icon(Icons.playlist_add_outlined),
                  isDense: true,
                ),
                items: [
                  for (final p in catalogOptions)
                    DropdownMenuItem<String>(
                      value: p.docId,
                      child: Text(
                        '${p.name} (${AppFormatters.currency(p.price, compact: true)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (docId) {
                  if (docId == null) return;
                  final match = catalogOptions.firstWhere(
                    (p) => p.docId == docId,
                  );
                  _addCatalogItemToCombo(match);
                },
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customItemCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Or type item name to include',
                      hintText: 'e.g. Fresh Dish Wash',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addCustomItemToCombo(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _addCustomItemToCombo,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_comboItems.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'No items added to this combo yet.',
                  style: TextStyle(
                    fontSize: 12,
                    color: comboStyle.foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )
            else ...[
              for (var i = 0; i < _comboItems.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: comboStyle.border.withOpacity(0.75),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _comboItems[i].name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              if (_comboItems[i].unitPrice > 0)
                                Text(
                                  '${AppFormatters.currency(_comboItems[i].unitPrice, compact: true)} each',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _updateComboItemQty(i, -1),
                          icon: const Icon(Icons.remove_circle_outline, size: 18),
                        ),
                        Text(
                          '${_comboItems[i].quantity}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _updateComboItemQty(i, 1),
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _comboItems.removeAt(i)),
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: StatusColors.orderCancelled.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (itemsValueSum > 0)
                Text(
                  'Individual items value: ${AppFormatters.currency(itemsValueSum)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: comboStyle.foreground,
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
