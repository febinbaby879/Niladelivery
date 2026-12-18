import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/catalog_product.dart';

class CatalogProductModel extends CatalogProduct {
  const CatalogProductModel({
    required super.docId,
    required super.id,
    required super.name,
    required super.price,
    required super.category,
    required super.description,
    required super.inStock,
    required super.createdAt,
    super.images = const [],
    super.isCombo = false,
    super.comboItems = const [],
    super.updatedAt,
  });

  factory CatalogProductModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return CatalogProductModel.fromMap(doc.id, data);
  }

  factory CatalogProductModel.fromMap(
    String docId,
    Map<String, dynamic> data,
  ) {
    final rawPrice = data['price'];
    final price = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice?.toString() ?? '') ?? 0.0;
    final comboItems = parseComboItems(data['comboItems']);
    final isCombo =
        (data['isCombo'] is bool ? data['isCombo'] as bool : false) ||
            comboItems.isNotEmpty;

    return CatalogProductModel(
      docId: docId,
      id: data['id']?.toString().trim().isNotEmpty == true
          ? data['id'].toString().trim()
          : docId,
      name: data['name']?.toString().trim().isNotEmpty == true
          ? data['name'].toString().trim()
          : 'Unnamed Product',
      price: price,
      category: data['category']?.toString().trim() ?? '',
      description: data['description']?.toString().trim() ?? '',
      inStock: data['inStock'] is bool ? data['inStock'] as bool : true,
      createdAt: _parseDate(data['createdAt']) ?? DateTime.now(),
      images: _parseImages(data),
      isCombo: isCombo,
      comboItems: comboItems,
      updatedAt: _parseDate(data['updatedAt']),
    );
  }

  static List<ComboProductItem> parseComboItems(Object? raw) {
    if (raw is! Iterable) return const [];
    final items = <ComboProductItem>[];
    for (final entry in raw) {
      if (entry is Map) {
        items.add(ComboProductItem.fromMap(Map<String, dynamic>.from(entry)));
      }
    }
    return items;
  }

  static List<String> _parseImages(Map<String, dynamic> data) {
    final rawList = data['images'];
    if (rawList is Iterable) {
      final parsed = rawList
          .map((e) => e?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (parsed.isNotEmpty) return parsed;
    }
    final legacySingle = data['imageUrl']?.toString().trim() ?? '';
    if (legacySingle.isNotEmpty) return [legacySingle];
    return const [];
  }

  static DateTime? _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim());
    }
    return null;
  }
}
