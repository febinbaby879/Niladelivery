import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../products/data/models/catalog_product_model.dart';
import '../../domain/entities/order_entity.dart';

class ProductModel extends ProductItem {
  const ProductModel({
    required super.id,
    required super.name,
    required super.price,
    required super.quantity,
    required super.lineTotal,
    super.isCombo = false,
    super.comboItems = const [],
  });

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    final price = _toDouble(map['price']);
    final quantity = _toInt(map['quantity'], fallback: 1);
    final rawLineTotal = map['lineTotal'];
    final lineTotal =
        rawLineTotal != null ? _toDouble(rawLineTotal) : price * quantity;
    final comboItems = CatalogProductModel.parseComboItems(
      map['comboItems'] ?? map['bundleItems'] ?? map['items'],
    );
    final isCombo =
        (map['isCombo'] is bool ? map['isCombo'] as bool : false) ||
            comboItems.isNotEmpty;

    return ProductModel(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString().trim().isNotEmpty == true
          ? map['name'].toString().trim()
          : 'Product',
      price: price,
      quantity: quantity,
      lineTotal: lineTotal,
      isCombo: isCombo,
      comboItems: comboItems,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'price': price,
        'quantity': quantity,
        'lineTotal': lineTotal,
        if (isCombo) 'isCombo': isCombo,
        if (comboItems.isNotEmpty)
          'comboItems': comboItems.map((e) => e.toMap()).toList(),
      };
}

class PaymentRecordModel extends PaymentRecord {
  const PaymentRecordModel({
    required super.id,
    required super.amount,
    required super.method,
    required super.note,
    required super.paidAt,
    super.recordedByUid,
  });

  factory PaymentRecordModel.fromMap(Map<String, dynamic> map) {
    return PaymentRecordModel(
      id: map['id']?.toString() ?? '',
      amount: _toDouble(map['amount']),
      method: map['method']?.toString().trim().isNotEmpty == true
          ? map['method'].toString().trim()
          : 'Cash',
      note: map['note']?.toString() ?? '',
      paidAt: _toDateTime(map['paidAt']) ?? DateTime.now(),
      recordedByUid: map['recordedByUid']?.toString(),
    );
  }

  Map<String, dynamic> toFirestoreMap() => {
        'id': id,
        'amount': amount,
        'method': method,
        'note': note,
        'paidAt': Timestamp.fromDate(paidAt),
        if (recordedByUid != null) 'recordedByUid': recordedByUid,
      };

  Map<String, dynamic> toJsonMap() => {
        'id': id,
        'amount': amount,
        'method': method,
        'note': note,
        'paidAt': paidAt.toIso8601String(),
        if (recordedByUid != null) 'recordedByUid': recordedByUid,
      };
}

class OrderModel extends OrderEntity {
  const OrderModel({
    required super.docId,
    required super.orderId,
    required super.customerName,
    required super.phoneNumber,
    required super.deliveryAddress,
    required super.products,
    required super.totalAmount,
    required super.orderStatus,
    required super.deliveryStatus,
    required super.paymentStatus,
    required super.createdAt,
    super.latitude,
    super.longitude,
    super.mapUrl,
    super.amountPaid,
    super.paymentHistory,
    super.updatedAt,
    super.deliveredAt,
    super.updatedByUid,
  });

  factory OrderModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return OrderModel.fromMap(doc.id, data);
  }

  factory OrderModel.fromMap(String docId, Map<String, dynamic> data) {
    final rawProducts = data['products'];
    final products = <ProductModel>[];
    if (rawProducts is List) {
      for (final item in rawProducts) {
        if (item is Map) {
          products.add(
            ProductModel.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawPayments = data['paymentHistory'];
    final paymentHistory = <PaymentRecordModel>[];
    if (rawPayments is List) {
      for (final entry in rawPayments) {
        if (entry is Map) {
          paymentHistory.add(
            PaymentRecordModel.fromMap(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }

    final totalFromProducts =
        products.fold<double>(0, (acc, p) => acc + p.lineTotal);
    final totalAmount = data['totalAmount'] != null
        ? _toDouble(data['totalAmount'])
        : totalFromProducts;

    final rawAmountPaid = data['amountPaid'];
    final amountPaid = rawAmountPaid != null
        ? _toDouble(rawAmountPaid)
        : paymentHistory.fold<double>(0, (acc, p) => acc + p.amount);

    final orderId = data['orderId']?.toString().trim().isNotEmpty == true
        ? data['orderId'].toString().trim()
        : docId;

    return OrderModel(
      docId: docId,
      orderId: orderId,
      customerName: data['customerName']?.toString().trim().isNotEmpty == true
          ? data['customerName'].toString().trim()
          : 'Customer',
      phoneNumber: data['phoneNumber']?.toString().trim() ?? '',
      deliveryAddress: data['deliveryAddress']?.toString().trim() ?? '',
      products: products,
      totalAmount: totalAmount,
      orderStatus: data['orderStatus']?.toString().trim().isNotEmpty == true
          ? data['orderStatus'].toString().trim()
          : 'Pending',
      deliveryStatus:
          data['deliveryStatus']?.toString().trim().isNotEmpty == true
              ? data['deliveryStatus'].toString().trim()
              : (data['orderStatus']?.toString().trim() ?? 'Pending'),
      paymentStatus: data['paymentStatus']?.toString().trim().isNotEmpty == true
          ? data['paymentStatus'].toString().trim()
          : 'Pending',
      createdAt: _toDateTime(data['createdAt']) ?? DateTime.now(),
      latitude: _toNullableDouble(data['latitude']),
      longitude: _toNullableDouble(data['longitude']),
      mapUrl: data['mapUrl']?.toString(),
      amountPaid: amountPaid,
      paymentHistory: paymentHistory,
      updatedAt: _toDateTime(data['updatedAt']),
      deliveredAt: _toDateTime(data['deliveredAt']),
      updatedByUid: data['updatedByUid']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'docId': docId,
        'orderId': orderId,
        'customerName': customerName,
        'phoneNumber': phoneNumber,
        'deliveryAddress': deliveryAddress,
        'latitude': latitude,
        'longitude': longitude,
        'mapUrl': mapUrl,
        'orderStatus': orderStatus,
        'deliveryStatus': deliveryStatus,
        'paymentStatus': effectivePaymentStatus,
        'totalAmount': totalAmount,
        'amountPaid': amountPaid,
        'outstandingAmount': outstandingAmount,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'deliveredAt': deliveredAt?.toIso8601String(),
        'products': products
            .map(
              (p) => ProductModel(
                id: p.id,
                name: p.name,
                price: p.price,
                quantity: p.quantity,
                lineTotal: p.lineTotal,
              ).toMap(),
            )
            .toList(),
        'paymentHistory': paymentHistory
            .map(
              (p) => PaymentRecordModel(
                id: p.id,
                amount: p.amount,
                method: p.method,
                note: p.note,
                paidAt: p.paidAt,
                recordedByUid: p.recordedByUid,
              ).toJsonMap(),
            )
            .toList(),
      };
}

double _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? 0.0;
  return 0.0;
}

double? _toNullableDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String && value.trim().isNotEmpty) {
    return double.tryParse(value.trim());
  }
  return null;
}

int _toInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

DateTime? _toDateTime(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}
