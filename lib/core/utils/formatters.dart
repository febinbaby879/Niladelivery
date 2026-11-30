import 'package:intl/intl.dart';
import '../constants/app_constants.dart';

class AppFormatters {
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _compactCurrency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String currency(double amount, {bool compact = false}) {
    if (compact && amount % 1 == 0) {
      return _compactCurrency.format(amount);
    }
    return _currency.format(amount);
  }

  static String dateTime(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM yyyy, h:mm a').format(dt.toLocal());
  }

  static String shortDate(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  static String sanitizePhoneForDial(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9+]'), '');
  }

  /// Formats phone for `https://wa.me/<digits>` (defaults 10-digit numbers to India +91).
  static String sanitizePhoneForWhatsApp(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '91$digits';
    if (digits.startsWith('0') && digits.length == 11) {
      return '91${digits.substring(1)}';
    }
    return digits;
  }

  static Uri? buildMapsUri({
    String? mapUrl,
    double? latitude,
    double? longitude,
    String? address,
  }) {
    final trimmedUrl = mapUrl?.trim() ?? '';
    if (trimmedUrl.isNotEmpty) {
      final parsed = Uri.tryParse(trimmedUrl);
      if (parsed != null &&
          (parsed.scheme == 'http' || parsed.scheme == 'https')) {
        return parsed;
      }
    }
    if (latitude != null && longitude != null) {
      return Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude&travelmode=driving',
      );
    }
    final trimmedAddress = address?.trim() ?? '';
    if (trimmedAddress.isNotEmpty) {
      return Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': trimmedAddress,
      });
    }
    return null;
  }

  static String buildUpiPaymentLink({
    required double amount,
    required String orderId,
  }) {
    final formattedAmount = amount.toStringAsFixed(2);
    final params = <String, String>{
      'pa': AppConstants.upiId,
      'pn': AppConstants.upiPayeeName,
      if (amount > 0) 'am': formattedAmount,
      'cu': 'INR',
      'tn': 'Nila Home Care #$orderId',
    };
    final query = params.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');
    return 'upi://pay?$query';
  }

  static String csvCell(Object? value) {
    final raw = (value ?? '').toString();
    final escaped = raw.replaceAll('"', '""');
    return '"$escaped"';
  }

  static String buildCsvRow(List<Object?> cells) =>
      cells.map(csvCell).join(',');
}
