import 'package:flutter/material.dart';

/// Visual styling tokens for order, delivery, payment, and inventory statuses.
class StatusStyle {
  const StatusStyle({
    required this.background,
    required this.foreground,
    required this.border,
    required this.accent,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final Color border;
  final Color accent;
  final IconData icon;
}

/// Centralized palette giving every status a unique, unmistakable color.
class StatusColors {
  StatusColors._();

  // Order & delivery statuses
  static const StatusStyle orderNew = StatusStyle(
    background: Color(0xFFDBEAFE),
    foreground: Color(0xFF1E40AF),
    border: Color(0xFF93C5FD),
    accent: Color(0xFF2563EB),
    icon: Icons.fiber_new_rounded,
  );

  static const StatusStyle orderPending = StatusStyle(
    background: Color(0xFFFEF3C7),
    foreground: Color(0xFFB45309),
    border: Color(0xFFFCD34D),
    accent: Color(0xFFD97706),
    icon: Icons.schedule_rounded,
  );

  static const StatusStyle orderAccepted = StatusStyle(
    background: Color(0xFFEDE9FE),
    foreground: Color(0xFF6D28D9),
    border: Color(0xFFC4B5FD),
    accent: Color(0xFF7C3AED),
    icon: Icons.thumb_up_alt_outlined,
  );

  static const StatusStyle orderOutForDelivery = StatusStyle(
    background: Color(0xFFCFFAFE),
    foreground: Color(0xFF0E7490),
    border: Color(0xFF67E8F9),
    accent: Color(0xFF0891B2),
    icon: Icons.local_shipping_outlined,
  );

  static const StatusStyle orderDelivered = StatusStyle(
    background: Color(0xFFDCFCE7),
    foreground: Color(0xFF15803D),
    border: Color(0xFF86EFAC),
    accent: Color(0xFF16A34A),
    icon: Icons.check_circle_outline_rounded,
  );

  static const StatusStyle orderCancelled = StatusStyle(
    background: Color(0xFFFEE2E2),
    foreground: Color(0xFFB91C1C),
    border: Color(0xFFFCA5A5),
    accent: Color(0xFFDC2626),
    icon: Icons.cancel_outlined,
  );

  static const StatusStyle neutral = StatusStyle(
    background: Color(0xFFF1F5F9),
    foreground: Color(0xFF334155),
    border: Color(0xFFCBD5E1),
    accent: Color(0xFF475569),
    icon: Icons.info_outline_rounded,
  );

  // Payment statuses
  static const StatusStyle paymentPaid = StatusStyle(
    background: Color(0xFFDCFCE7),
    foreground: Color(0xFF14532D),
    border: Color(0xFF86EFAC),
    accent: Color(0xFF16A34A),
    icon: Icons.verified_outlined,
  );

  static const StatusStyle paymentPartial = StatusStyle(
    background: Color(0xFFFEF9C3),
    foreground: Color(0xFFA16207),
    border: Color(0xFFFDE047),
    accent: Color(0xFFCA8A04),
    icon: Icons.timelapse_rounded,
  );

  static const StatusStyle paymentPending = StatusStyle(
    background: Color(0xFFFFEDD5),
    foreground: Color(0xFFC2410C),
    border: Color(0xFFFDBA74),
    accent: Color(0xFFEA580C),
    icon: Icons.hourglass_bottom_rounded,
  );

  static const StatusStyle paymentUnpaid = StatusStyle(
    background: Color(0xFFFFE4E6),
    foreground: Color(0xFFBE123C),
    border: Color(0xFFFDA4AF),
    accent: Color(0xFFE11D48),
    icon: Icons.error_outline_rounded,
  );

  // Inventory stock statuses
  static const StatusStyle stockIn = StatusStyle(
    background: Color(0xFFCCFBF1),
    foreground: Color(0xFF0F766E),
    border: Color(0xFF5EEAD4),
    accent: Color(0xFF0D9488),
    icon: Icons.inventory_2_outlined,
  );

  static const StatusStyle stockOut = StatusStyle(
    background: Color(0xFFFEE2E2),
    foreground: Color(0xFFB91C1C),
    border: Color(0xFFFCA5A5),
    accent: Color(0xFFDC2626),
    icon: Icons.remove_shopping_cart_outlined,
  );

  static StatusStyle forOrderStatus(String status) {
    return switch (status.trim().toLowerCase()) {
      'new' => orderNew,
      'pending' => orderPending,
      'accepted' => orderAccepted,
      'out for delivery' => orderOutForDelivery,
      'delivered' => orderDelivered,
      'cancelled' => orderCancelled,
      _ => neutral,
    };
  }

  static StatusStyle forPaymentStatus(String status) {
    return switch (status.trim().toLowerCase()) {
      'paid' => paymentPaid,
      'partially paid' => paymentPartial,
      'pending' => paymentPending,
      'unpaid' => paymentUnpaid,
      _ => paymentUnpaid,
    };
  }

  static StatusStyle forStock({required bool inStock}) =>
      inStock ? stockIn : stockOut;
}
