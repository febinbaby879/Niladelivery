import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/orders_repository.dart';
import '../models/order_model.dart';

class FirestoreOrdersRepository implements OrdersRepository {
  FirestoreOrdersRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _ordersRef =>
      _firestore.collection(AppConstants.ordersCollection);

  @override
  Stream<List<OrderEntity>> watchOrders() {
    return _ordersRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      final list = <OrderEntity>[];
      for (final doc in snapshot.docs) {
        try {
          list.add(OrderModel.fromFirestore(doc));
        } catch (e, st) {
          AppLogger.error('OrderParse(${doc.id})', e, st);
        }
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }).transform(
      StreamTransformer<List<OrderEntity>, List<OrderEntity>>.fromHandlers(
        handleError: (Object error, StackTrace st, EventSink<List<OrderEntity>> sink) {
          AppLogger.error('FirestoreWatchOrders', error, st);
          sink.addError(error, st);
        },
      ),
    );
  }

  @override
  Future<List<OrderEntity>> fetchOrders() async {
    try {
      final snapshot =
          await _ordersRef.orderBy('createdAt', descending: true).get();
      final list = <OrderEntity>[];
      for (final doc in snapshot.docs) {
        try {
          list.add(OrderModel.fromFirestore(doc));
        } catch (e, st) {
          AppLogger.error('OrderParse(${doc.id})', e, st);
        }
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreFetchOrders', e, st);
      throw Exception(_mapFirestoreError(e));
    } catch (e, st) {
      AppLogger.error('FirestoreFetchOrders', e, st);
      rethrow;
    }
  }

  @override
  Future<void> updateOrderStatus({
    required String docId,
    required String status,
    required String adminUid,
  }) async {
    try {
      final updates = <String, dynamic>{
        'orderStatus': status,
        'deliveryStatus': status,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedByUid': adminUid,
      };
      if (status == AppConstants.statusDelivered) {
        updates['deliveredAt'] = FieldValue.serverTimestamp();
      }
      await _ordersRef.doc(docId).update(updates);
      AppLogger.info('FirestoreUpdate', 'Order $docId status -> $status');
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreUpdateStatus($docId)', e, st);
      throw Exception(_mapFirestoreError(e));
    } catch (e, st) {
      AppLogger.error('FirestoreUpdateStatus($docId)', e, st);
      rethrow;
    }
  }

  @override
  Future<void> recordPayment({
    required String docId,
    required double amount,
    required String method,
    required String note,
    required String adminUid,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Payment amount must be greater than zero.');
    }
    try {
      await _firestore.runTransaction((txn) async {
        final docRef = _ordersRef.doc(docId);
        final snap = await txn.get(docRef);
        if (!snap.exists) {
          throw StateError('Order document $docId no longer exists.');
        }

        final currentOrder = OrderModel.fromFirestore(snap);
        final outstanding = currentOrder.outstandingAmount;
        if (amount > outstanding + 0.001) {
          throw ArgumentError(
            'Payment exceeds outstanding balance of ₹${outstanding.toStringAsFixed(2)}.',
          );
        }

        final newAmountPaid = currentOrder.collectedAmount + amount;
        final isNowPaid = currentOrder.totalAmount <= 0 ||
            newAmountPaid >= currentOrder.totalAmount - 0.001;
        final clampedPaid = isNowPaid ? currentOrder.totalAmount : newAmountPaid;
        final newPaymentStatus = isNowPaid
            ? AppConstants.paymentPaid
            : AppConstants.paymentPartiallyPaid;

        final paymentEntry = PaymentRecordModel(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          amount: amount,
          method: method,
          note: note,
          paidAt: DateTime.now(),
          recordedByUid: adminUid,
        );

        final updatedHistory = [
          ...currentOrder.paymentHistory.map(
            (p) => PaymentRecordModel(
              id: p.id,
              amount: p.amount,
              method: p.method,
              note: p.note,
              paidAt: p.paidAt,
              recordedByUid: p.recordedByUid,
            ).toFirestoreMap(),
          ),
          paymentEntry.toFirestoreMap(),
        ];

        txn.update(docRef, {
          'amountPaid': clampedPaid,
          'paymentStatus': newPaymentStatus,
          'paymentHistory': updatedHistory,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedByUid': adminUid,
        });
      });
      AppLogger.info(
        'FirestorePayment',
        'Recorded $method ₹${amount.toStringAsFixed(2)} for $docId',
      );
    } on FirebaseException catch (e, st) {
      AppLogger.error('FirestoreRecordPayment($docId)', e, st);
      throw Exception(_mapFirestoreError(e));
    } catch (e, st) {
      AppLogger.error('FirestoreRecordPayment($docId)', e, st);
      rethrow;
    }
  }

  static String formatFirestoreError(Object error) {
    if (error is FirebaseException) return _mapFirestoreError(error);
    return error.toString().replaceFirst('Exception: ', '');
  }

  static String _mapFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'Permission denied: Your account is not authorized to access Firestore orders. Verify your admin sign-in and Firestore security rules.';
      case 'unavailable':
        return 'Network unavailable: Could not reach Cloud Firestore. Check your internet connection.';
      case 'not-found':
        return 'Order document not found in Firestore.';
      case 'failed-precondition':
        return 'Firestore query requires an index or precondition: ${e.message ?? e.code}';
      default:
        return e.message ?? 'Firestore error (${e.code}).';
    }
  }
}
