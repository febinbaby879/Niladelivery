class AppConstants {
  static const String appName = 'Nila Home Care';
  static const String ordersCollection = 'orders';

  /// Optional compile-time admin email restriction:
  /// flutter run -d chrome --dart-define=ADMIN_EMAIL=owner@example.com
  static const String configuredAdminEmail =
      String.fromEnvironment('ADMIN_EMAIL');

  static const String statusNew = 'New';
  static const String statusPending = 'Pending';
  static const String statusAccepted = 'Accepted';
  static const String statusOutForDelivery = 'Out for Delivery';
  static const String statusDelivered = 'Delivered';
  static const String statusCancelled = 'Cancelled';

  static const String paymentPending = 'Pending';
  static const String paymentUnpaid = 'Unpaid';
  static const String paymentPartiallyPaid = 'Partially Paid';
  static const String paymentPaid = 'Paid';

  static const List<String> paymentMethods = ['Cash', 'Online', 'UPI'];
}
