import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../orders/data/repositories/firestore_orders_repository.dart';
import '../../domain/entities/catalog_product.dart';
import '../../domain/repositories/products_repository.dart';
import '../models/catalog_product_model.dart';

class FirestoreProductsRepository implements ProductsRepository {
  FirestoreProductsRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _productsRef =>
      _firestore.collection(AppConstants.productsCollection);

  @override
  Stream<List<CatalogProduct>> watchProducts() {
    return _productsRef.snapshots().map((snapshot) {
      final list = <CatalogProduct>[];
      for (final doc in snapshot.docs) {
        try {
          list.add(CatalogProductModel.fromFirestore(doc));
        } catch (e, st) {
          AppLogger.error('ProductParse(${doc.id})', e, st);
        }
      }
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    }).transform(
      StreamTransformer<List<CatalogProduct>, List<CatalogProduct>>.fromHandlers(
        handleError: (
          Object error,
          StackTrace st,
          EventSink<List<CatalogProduct>> sink,
        ) {
          AppLogger.error('FirestoreWatchProducts', error, st);
          sink.addError(error, st);
        },
      ),
    );
  }

  @override
  Future<List<CatalogProduct>> fetchProducts() async {
    try {
      final snap = await _productsRef.get();
      final list = snap.docs.map(CatalogProductModel.fromFirestore).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreFetchProducts', e, st);
      throw Exception(FirestoreOrdersRepository.formatFirestoreError(e));
    }
  }

  @override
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
  }) async {
    try {
      final docRef = _productsRef.doc(id);
      await docRef.set({
        'id': id,
        'name': name,
        'price': price,
        'category': category,
        'description': description,
        'inStock': inStock,
        'images': images,
        'isCombo': isCombo,
        'comboItems': comboItems.map((e) => e.toMap()).toList(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      AppLogger.info('FirestoreAddProduct', 'Created product $id ($name)');
      return docRef.id;
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreAddProduct', e, st);
      throw Exception(FirestoreOrdersRepository.formatFirestoreError(e));
    }
  }

  @override
  Future<void> updateProduct(CatalogProduct product) async {
    try {
      await _productsRef.doc(product.docId).update({
        'id': product.id,
        'name': product.name,
        'price': product.price,
        'category': product.category,
        'description': product.description,
        'inStock': product.inStock,
        'images': product.images,
        'isCombo': product.isCombo,
        'comboItems': product.comboItems.map((e) => e.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      AppLogger.info(
        'FirestoreUpdateProduct',
        'Updated product ${product.docId} (${product.name})',
      );
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreUpdateProduct(${product.docId})', e, st);
      throw Exception(FirestoreOrdersRepository.formatFirestoreError(e));
    }
  }

  @override
  Future<void> deleteProduct(String docId) async {
    try {
      await _productsRef.doc(docId).delete();
      AppLogger.info('FirestoreDeleteProduct', 'Deleted product $docId');
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreDeleteProduct($docId)', e, st);
      throw Exception(FirestoreOrdersRepository.formatFirestoreError(e));
    }
  }
}
