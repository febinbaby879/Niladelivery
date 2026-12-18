import 'dart:async';
import 'dart:convert';
import 'package:get/get.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/formatters.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../../orders/data/repositories/firestore_orders_repository.dart';
import '../../data/repositories/firestore_products_repository.dart';
import '../../domain/entities/catalog_product.dart';
import '../../domain/repositories/products_repository.dart';
import '../../../orders/domain/entities/order_entity.dart';

class ProductsController extends GetxController {
  ProductsController({
    ProductsRepository? repository,
    bool autoStart = true,
  })  : _repository = repository,
        _autoStart = autoStart;

  final ProductsRepository? _repository;
  final bool _autoStart;

  ProductsRepository get _repo => _repository ?? FirestoreProductsRepository();

  final products = <CatalogProduct>[].obs;
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();
  final searchQuery = ''.obs;
  final stockFilter = 'All'.obs;
  final typeFilter = 'All'.obs; // 'All', 'Single', 'Combo'

  StreamSubscription<List<CatalogProduct>>? _sub;
  Worker? _authWorker;

  @override
  void onInit() {
    super.onInit();
    if (!_autoStart) return;

    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      if (auth.isAuthenticated.value) {
        startListening();
      }
      _authWorker = ever<bool>(auth.isAuthenticated, (signedIn) {
        if (signedIn) {
          startListening();
        } else {
          stopListening();
        }
      });
    } else {
      startListening();
    }
  }

  void startListening() {
    _sub?.cancel();
    isLoading.value = true;
    errorMessage.value = null;

    _sub = _repo.watchProducts().listen(
      (data) {
        products.assignAll(data);
        isLoading.value = false;
        errorMessage.value = null;
      },
      onError: (Object error, StackTrace st) {
        AppLogger.error('ProductsController.watch', error, st);
        isLoading.value = false;
        errorMessage.value =
            FirestoreOrdersRepository.formatFirestoreError(error);
      },
    );
  }

  void stopListening() {
    _sub?.cancel();
    _sub = null;
    products.clear();
    isLoading.value = false;
    errorMessage.value = null;
  }

  Future<void> refreshProducts() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      products.assignAll(await _repo.fetchProducts());
    } catch (e, st) {
      AppLogger.error('ProductsController.refresh', e, st);
      errorMessage.value = FirestoreOrdersRepository.formatFirestoreError(e);
    } finally {
      isLoading.value = false;
    }
  }

  List<CatalogProduct> get filteredProducts {
    final q = searchQuery.value.trim().toLowerCase();
    final filter = stockFilter.value;
    final kind = typeFilter.value;
    return products.where((p) {
      if (filter == 'In Stock' && !p.inStock) return false;
      if (filter == 'Out of Stock' && p.inStock) return false;
      if (kind == 'Single' && p.isCombo) return false;
      if (kind == 'Combo' && !p.isCombo) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.id.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q) ||
          p.comboItems.any(
            (ci) =>
                ci.name.toLowerCase().contains(q) ||
                ci.productId.toLowerCase().contains(q),
          );
    }).toList();
  }

  CatalogProduct? findProductForOrderItem(ProductItem item) {
    final itemId = item.id.trim().toLowerCase();
    if (itemId.isNotEmpty) {
      for (final p in products) {
        if (p.id.trim().toLowerCase() == itemId ||
            p.docId.trim().toLowerCase() == itemId) {
          return p;
        }
      }
    }
    final itemName = item.name.trim().toLowerCase();
    if (itemName.isNotEmpty) {
      for (final p in products) {
        if (p.name.trim().toLowerCase() == itemName) {
          return p;
        }
      }
    }
    return null;
  }

  Future<void> addProduct({
    required String id,
    required String name,
    required double price,
    required String category,
    required String description,
    required bool inStock,
    List<String> images = const [],
    bool isCombo = false,
    List<ComboProductItem> comboItems = const [],
  }) async {
    isSaving.value = true;
    try {
      await _repo.addProduct(
        id: id,
        name: name,
        price: price,
        category: category,
        description: description,
        inStock: inStock,
        images: images,
        isCombo: isCombo,
        comboItems: comboItems,
      );
      if (_sub == null) {
        await refreshProducts();
      }
    } catch (e, st) {
      AppLogger.error('ProductsController.addProduct', e, st);
      rethrow;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> updateProduct(CatalogProduct product) async {
    isSaving.value = true;
    try {
      await _repo.updateProduct(product);
      if (_sub == null) {
        await refreshProducts();
      }
    } catch (e, st) {
      AppLogger.error('ProductsController.updateProduct', e, st);
      rethrow;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteProduct(String docId) async {
    isSaving.value = true;
    try {
      await _repo.deleteProduct(docId);
      if (_sub == null) {
        await refreshProducts();
      }
    } catch (e, st) {
      AppLogger.error('ProductsController.deleteProduct', e, st);
      rethrow;
    } finally {
      isSaving.value = false;
    }
  }

  String exportProductsJson() {
    final payload = {
      'app': AppConstants.appName,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': products.length,
      'products': products
          .map(
            (p) => {
              'docId': p.docId,
              'id': p.id,
              'name': p.name,
              'price': p.price,
              'category': p.category,
              'description': p.description,
              'inStock': p.inStock,
              'images': p.images,
              'isCombo': p.isCombo,
              'comboItems': p.comboItems.map((e) => e.toMap()).toList(),
              'createdAt': p.createdAt.toIso8601String(),
              'updatedAt': p.updatedAt?.toIso8601String(),
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  String exportProductsCsv() {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(
      AppFormatters.buildCsvRow(const [
        'Product ID',
        'Name',
        'Category',
        'Price',
        'In Stock',
        'Description',
        'Created At',
      ]),
    );
    for (final p in products) {
      buffer.writeln(
        AppFormatters.buildCsvRow([
          p.id,
          p.name,
          p.category,
          p.price.toStringAsFixed(2),
          p.inStock ? 'Yes' : 'No',
          p.description,
          p.createdAt.toIso8601String(),
        ]),
      );
    }
    return buffer.toString();
  }

  @override
  void onClose() {
    _authWorker?.dispose();
    _sub?.cancel();
    super.onClose();
  }
}
