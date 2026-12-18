class ComboProductItem {
  const ComboProductItem({
    required this.productId,
    required this.name,
    required this.quantity,
    this.unitPrice = 0,
  });

  final String productId;
  final String name;
  final int quantity;
  final double unitPrice;

  ComboProductItem copyWith({
    String? productId,
    String? name,
    int? quantity,
    double? unitPrice,
  }) =>
      ComboProductItem(
        productId: productId ?? this.productId,
        name: name ?? this.name,
        quantity: quantity ?? this.quantity,
        unitPrice: unitPrice ?? this.unitPrice,
      );

  factory ComboProductItem.fromMap(Map<String, dynamic> map) {
    final rawQty = map['quantity'];
    final qty = rawQty is num
        ? rawQty.toInt()
        : int.tryParse(rawQty?.toString() ?? '') ?? 1;
    final rawPrice = map['unitPrice'] ?? map['price'];
    final price = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice?.toString() ?? '') ?? 0.0;
    final id = (map['productId'] ?? map['id'])?.toString().trim() ?? '';
    final name =
        (map['name'] ?? map['productName'])?.toString().trim() ?? 'Item';
    return ComboProductItem(
      productId: id,
      name: name.isNotEmpty ? name : 'Item',
      quantity: qty < 1 ? 1 : qty,
      unitPrice: price < 0 ? 0 : price,
    );
  }

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'name': name,
        'quantity': quantity,
        if (unitPrice > 0) 'unitPrice': unitPrice,
      };
}

class CatalogProduct {
  const CatalogProduct({
    required this.docId,
    required this.id,
    required this.name,
    required this.price,
    required this.category,
    required this.description,
    required this.inStock,
    required this.createdAt,
    this.images = const [],
    this.isCombo = false,
    this.comboItems = const [],
    this.updatedAt,
  });

  final String docId;
  final String id;
  final String name;
  final double price;
  final String category;
  final String description;
  final bool inStock;
  final DateTime createdAt;
  final List<String> images;
  final bool isCombo;
  final List<ComboProductItem> comboItems;
  final DateTime? updatedAt;

  String get imageUrl => images.isNotEmpty ? images.first : '';

  int get totalComboPieces =>
      comboItems.fold<int>(0, (sum, item) => sum + item.quantity);

  CatalogProduct copyWith({
    String? docId,
    String? id,
    String? name,
    double? price,
    String? category,
    String? description,
    bool? inStock,
    DateTime? createdAt,
    List<String>? images,
    bool? isCombo,
    List<ComboProductItem>? comboItems,
    DateTime? updatedAt,
  }) =>
      CatalogProduct(
        docId: docId ?? this.docId,
        id: id ?? this.id,
        name: name ?? this.name,
        price: price ?? this.price,
        category: category ?? this.category,
        description: description ?? this.description,
        inStock: inStock ?? this.inStock,
        createdAt: createdAt ?? this.createdAt,
        images: images ?? this.images,
        isCombo: isCombo ?? this.isCombo,
        comboItems: comboItems ?? this.comboItems,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
