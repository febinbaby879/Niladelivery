import '../../../../core/constants/app_constants.dart';
import '../../../products/domain/entities/catalog_product.dart';

class ProductItem {
  const ProductItem({
    required this.id,
    required this.name,
    required this.price,
    required this.quantity,
    required this.lineTotal,
    this.isCombo = false,
    this.comboItems = const [],
  });

  final String id;
  final String name;
  final double price;
  final int quantity;
  final double lineTotal;
  final bool isCombo;
  final List<ComboProductItem> comboItems;
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.amount,
    required this.method,
    required this.note,
    required this.paidAt,
    this.recordedByUid,
  });

  final String id;
  final double amount;
  final String method;
  final String note;
  final DateTime paidAt;
  final String? recordedByUid;
}

class OrderEntity {
  const OrderEntity({
    required this.docId,
    required this.orderId,
    required this.customerName,
    required this.phoneNumber,
    required this.deliveryAddress,
    required this.products,
    required this.totalAmount,
    required this.orderStatus,
    required this.deliveryStatus,
    required this.paymentStatus,
    required this.createdAt,
    this.latitude,
    this.longitude,
    this.mapUrl,
    this.amountPaid = 0,
    this.paymentHistory = const [],
    this.updatedAt,
    this.deliveredAt,
    this.updatedByUid,
  });

  /// Firestore document ID used for updates (never creates duplicate orders).
  final String docId;

  /// Order ID field stored in Firestore document (`orderId`).
  final String orderId;
  final String customerName;
  final String phoneNumber;
  final String deliveryAddress;
  final List<ProductItem> products;
  final double totalAmount;
  final String orderStatus;
  final String deliveryStatus;
  final String paymentStatus;
  final DateTime createdAt;
  final double? latitude;
  final double? longitude;
  final String? mapUrl;

  /// Backward-compatible optional payment fields added when payments are recorded.
  final double amountPaid;
  final List<PaymentRecord> paymentHistory;
  final DateTime? updatedAt;
  final DateTime? deliveredAt;
  final String? updatedByUid;

  /// Normalized workflow stage combining `orderStatus` and `deliveryStatus`.
  String get effectiveStatus {
    final status = orderStatus.trim().isNotEmpty
        ? orderStatus.trim()
        : deliveryStatus.trim();
    if (status.isEmpty) return AppConstants.statusPending;
    return status;
  }

  bool get isNewOrPending {
    final s = effectiveStatus.toLowerCase();
    return s == 'new' || s == 'pending';
  }

  bool get isAccepted => effectiveStatus.toLowerCase() == 'accepted';

  bool get isOutForDelivery =>
      effectiveStatus.toLowerCase() == 'out for delivery';

  bool get isDelivered => effectiveStatus.toLowerCase() == 'delivered';

  bool get isCancelled => effectiveStatus.toLowerCase() == 'cancelled';

  bool get isActive => !isDelivered && !isCancelled;

  double get collectedAmount => amountPaid.clamp(0.0, totalAmount);

  double get outstandingAmount =>
      (totalAmount - collectedAmount).clamp(0.0, double.infinity);

  String get effectivePaymentStatus {
    if (totalAmount > 0 && collectedAmount >= totalAmount - 0.001) {
      return AppConstants.paymentPaid;
    }
    if (collectedAmount > 0) {
      return AppConstants.paymentPartiallyPaid;
    }
    final raw = paymentStatus.trim().toLowerCase();
    if (raw == 'paid') return AppConstants.paymentPaid;
    if (raw == 'partially paid') return AppConstants.paymentPartiallyPaid;
    return AppConstants.paymentUnpaid;
  }

  bool get isPaid => effectivePaymentStatus == AppConstants.paymentPaid;

  bool get isPartiallyPaid =>
      effectivePaymentStatus == AppConstants.paymentPartiallyPaid;

  bool get isUnpaid => effectivePaymentStatus == AppConstants.paymentUnpaid;

  OrderEntity copyWith({
    String? docId,
    String? orderId,
    String? customerName,
    String? phoneNumber,
    String? deliveryAddress,
    List<ProductItem>? products,
    double? totalAmount,
    String? orderStatus,
    String? deliveryStatus,
    String? paymentStatus,
    DateTime? createdAt,
    double? latitude,
    double? longitude,
    String? mapUrl,
    double? amountPaid,
    List<PaymentRecord>? paymentHistory,
    DateTime? updatedAt,
    DateTime? deliveredAt,
    String? updatedByUid,
  }) =>
      OrderEntity(
        docId: docId ?? this.docId,
        orderId: orderId ?? this.orderId,
        customerName: customerName ?? this.customerName,
        phoneNumber: phoneNumber ?? this.phoneNumber,
        deliveryAddress: deliveryAddress ?? this.deliveryAddress,
        products: products ?? this.products,
        totalAmount: totalAmount ?? this.totalAmount,
        orderStatus: orderStatus ?? this.orderStatus,
        deliveryStatus: deliveryStatus ?? this.deliveryStatus,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        createdAt: createdAt ?? this.createdAt,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        mapUrl: mapUrl ?? this.mapUrl,
        amountPaid: amountPaid ?? this.amountPaid,
        paymentHistory: paymentHistory ?? this.paymentHistory,
        updatedAt: updatedAt ?? this.updatedAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        updatedByUid: updatedByUid ?? this.updatedByUid,
      );
}
