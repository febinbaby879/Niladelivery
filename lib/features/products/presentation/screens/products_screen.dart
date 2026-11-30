import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/storage/web_storage.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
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
          PopupMenuButton<String>(
            tooltip: 'Export products backup',
            icon: const Icon(Icons.download_outlined),
            onSelected: (v) => _exportProducts(csv: v == 'csv'),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'csv',
                child: Text('Export Spreadsheet (.csv)'),
              ),
              PopupMenuItem(
                value: 'json',
                child: Text('Export JSON (.json)'),
              ),
            ],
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
        icon: const Icon(Icons.add),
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
        final list = c.filteredProducts;
        final filter = c.stockFilter.value;

        return ResponsivePageContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.paleGreen, Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFD7E8DD)),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircleAvatar(
                          radius: 18,
                          backgroundColor: AppTheme.green,
                          child: Icon(
                            Icons.cleaning_services_outlined,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${allProducts.length} Catalog Products',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: AppTheme.darkGreen,
                              ),
                            ),
                            Text(
                              '$inStockCount in stock  •  $outStockCount out of stock',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final option in const [
                          'All',
                          'In Stock',
                          'Out of Stock',
                        ])
                          ChoiceChip(
                            label: Text(option),
                            selected: filter == option,
                            onSelected: (_) => c.stockFilter.value = option,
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
                            final aspectRatio = width < 520
                                ? 0.72
                                : width < 840
                                    ? 0.92
                                    : 1.05;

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
    final stockBg =
        product.inStock ? AppTheme.paleGreen : const Color(0xFFFFEBEE);
    final stockFg =
        product.inStock ? AppTheme.darkGreen : const Color(0xFFB71C1C);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 12,
                vertical: compact ? 6 : 8,
              ),
              color: product.inStock
                  ? const Color(0xFFF1F8F4)
                  : const Color(0xFFFFF5F5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: compact ? 11 : 14,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.local_drink_outlined,
                      size: compact ? 13 : 16,
                      color: product.inStock ? AppTheme.green : Colors.red,
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: stockBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        product.inStock ? 'In Stock' : 'Out',
                        style: TextStyle(
                          fontSize: compact ? 9 : 11,
                          fontWeight: FontWeight.w600,
                          color: stockFg,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: compact ? 22 : 28,
                    height: compact ? 22 : 28,
                    child: PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      iconSize: compact ? 16 : 18,
                      onSelected: (action) async {
                        if (action == 'edit') {
                          onEdit();
                        } else if (action == 'toggle') {
                          try {
                            await controller.updateProduct(
                              product.copyWith(inStock: !product.inStock),
                            );
                          } catch (e, st) {
                            AppLogger.error('ProductTile.toggleStock', e, st);
                            Get.snackbar('Update failed', e.toString());
                          }
                        } else if (action == 'delete') {
                          await _confirmDelete(controller, product);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(
                            product.inStock
                                ? 'Mark Out of Stock'
                                : 'Mark In Stock',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(color: Color(0xFFB71C1C)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(compact ? 8 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: TextStyle(
                            fontSize: compact ? 12 : 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (product.category.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            product.category,
                            style: TextStyle(
                              fontSize: compact ? 10 : 11,
                              color: AppTheme.green,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (!compact && product.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            product.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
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
                                fontSize: compact ? 14 : 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.darkGreen,
                              ),
                            ),
                          ),
                        ),
                        if (!compact)
                          const Icon(
                            Icons.edit_outlined,
                            size: 15,
                            color: Colors.black38,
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

  Future<void> _confirmDelete(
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
              backgroundColor: const Color(0xFFB71C1C),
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
      } catch (e, st) {
        AppLogger.error('ProductTile.delete', e, st);
        Get.snackbar('Delete failed', e.toString());
      }
    }
  }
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
  late bool _inStock;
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
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _categoryCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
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
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppTheme.paleGreen,
                      child: Icon(
                        _isEditing ? Icons.edit_outlined : Icons.add_box_outlined,
                        color: AppTheme.darkGreen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isEditing ? 'Edit Product' : 'Add New Product',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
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
                        keyboardType: const TextInputType.numberWithOptions(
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
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available / In Stock'),
                  value: _inStock,
                  onChanged: (v) => setState(() => _inStock = v),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving ? null : () => Get.back<void>(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isEditing ? 'Save Changes' : 'Add Product'),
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
