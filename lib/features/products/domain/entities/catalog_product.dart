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
  final DateTime? updatedAt;

  CatalogProduct copyWith({
    String? docId,
    String? id,
    String? name,
    double? price,
    String? category,
    String? description,
    bool? inStock,
    DateTime? createdAt,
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
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
