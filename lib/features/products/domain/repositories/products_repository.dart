import '../entities/catalog_product.dart';

abstract class ProductsRepository {
  Stream<List<CatalogProduct>> watchProducts();

  Future<List<CatalogProduct>> fetchProducts();

  Future<String> addProduct({
    required String id,
    required String name,
    required double price,
    required String category,
    required String description,
    required bool inStock,
    List<String> images = const [],
    bool isCombo = false,
    List<ComboProductItem> comboItems = const [],
  });

  Future<void> updateProduct(CatalogProduct product);

  Future<void> deleteProduct(String docId);
}
