import 'package:material_ui/material_ui.dart';

class AppConstants {
  AppConstants._();

  static const List<String> paymentMethods = [
    'Cash',
    'UPI',
    'Debit Card',
    'Credit Card',
    'Bank Transfer',
  ];

  static const List<String> cashBookEntryTypes = [
    'Income',
    'Return Cash',
    'Cash Customer',
    'Other Receipts',
    'Other Cash Outflow',
    'Cash Adjustment',
  ];

  static const List<String> recurringFrequencies = [
    'daily',
    'weekly',
    'monthly',
    'yearly',
  ];

  /// Clean icon options for categories (no emojis).
  static const Map<String, IconData> categoryIcons = {
    'payments': Icons.payments_outlined,
    'credit_score': Icons.credit_score_outlined,
    'person_outline': Icons.person_outline,
    'local_gas_station': Icons.local_gas_station_outlined,
    'swap_horiz': Icons.swap_horiz,
    'category': Icons.category_outlined,
    'restaurant': Icons.restaurant_outlined,
    'lunch_dining': Icons.lunch_dining_outlined,
    'receipt_long': Icons.receipt_long_outlined,
    'shopping_cart': Icons.shopping_cart_outlined,
    'directions_car': Icons.directions_car_outlined,
    'bolt': Icons.bolt_outlined,
    'wifi': Icons.wifi_outlined,
    'home_work': Icons.home_work_outlined,
    'build': Icons.build_outlined,
    'medical_services': Icons.medical_services_outlined,
    'flight': Icons.flight_outlined,
    'inventory_2': Icons.inventory_2_outlined,
    'subscriptions': Icons.subscriptions_outlined,
    'work': Icons.work_outline,
  };

  static IconData iconForCategory(String? iconName) {
    if (iconName == null) return Icons.receipt_long_outlined;
    return categoryIcons[iconName] ?? Icons.receipt_long_outlined;
  }

  static IconData iconForPaymentMethod(String method) {
    switch (method) {
      case 'Cash':
        return Icons.payments_outlined;
      case 'UPI':
        return Icons.qr_code_2_outlined;
      case 'Debit Card':
        return Icons.credit_card_outlined;
      case 'Credit Card':
        return Icons.credit_score_outlined;
      case 'Bank Transfer':
        return Icons.account_balance_outlined;
      default:
        return Icons.payment_outlined;
    }
  }

  static Color colorForPaymentMethod(String method) {
    switch (method) {
      case 'Cash':
        return const Color(0xFF0F766E);
      case 'UPI':
        return const Color(0xFF2563EB);
      case 'Debit Card':
        return const Color(0xFF7C3AED);
      case 'Credit Card':
        return const Color(0xFFD97706);
      case 'Bank Transfer':
        return const Color(0xFF475569);
      default:
        return const Color(0xFF64748B);
    }
  }

  static const List<Color> chartPalette = [
    Color(0xFF0F4C81),
    Color(0xFF0D9488),
    Color(0xFFD97706),
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
    Color(0xFFDC2626),
    Color(0xFF059669),
    Color(0xFFDB2777),
    Color(0xFF475569),
    Color(0xFFEA580C),
  ];

  static String frequencyLabel(String freq) {
    switch (freq) {
      case 'daily':
        return 'Daily';
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      case 'yearly':
        return 'Yearly';
      default:
        return freq;
    }
  }
}
