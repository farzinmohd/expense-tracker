import 'package:intl/intl.dart';

/// Supported currencies: INR, USD, Saudi Riyal, UAE Dirham and Arabian/GCC currencies.
class AppCurrency {
  final String code;
  final String name;
  final String symbol;
  final String pdfSymbol;
  final int decimalDigits;
  final bool useIndianGrouping;

  const AppCurrency({
    required this.code,
    required this.name,
    required this.symbol,
    required this.pdfSymbol,
    this.decimalDigits = 2,
    this.useIndianGrouping = false,
  });

  String format(double amount, {bool forPdf = false, bool showSign = false}) {
    final absAmount = amount.abs();
    final formattedNumber = _formatNumber(absAmount);
    final prefix = forPdf ? '$pdfSymbol ' : '$symbol ';
    if (amount < 0) return '-$prefix$formattedNumber';
    if (showSign && amount > 0) return '+$prefix$formattedNumber';
    return '$prefix$formattedNumber';
  }

  String _formatNumber(double value) {
    if (useIndianGrouping) {
      return _formatIndianNumber(value, decimalDigits);
    }
    final pattern = decimalDigits == 3 ? '#,##0.000' : '#,##0.00';
    return NumberFormat(pattern, 'en_US').format(value);
  }

  static String _formatIndianNumber(double value, int decimals) {
    final fixed = value.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final fracPart = parts.length > 1 ? '.${parts[1]}' : '';
    if (intPart.length <= 3) return '$intPart$fracPart';

    final lastThree = intPart.substring(intPart.length - 3);
    var rest = intPart.substring(0, intPart.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    return '${groups.join(',')},$lastThree$fracPart';
  }

  String formatCompact(double amount, {bool forPdf = false}) {
    final absVal = amount.abs();
    final sym = forPdf ? '$pdfSymbol ' : symbol;
    final neg = amount < 0 ? '-' : '';
    if (useIndianGrouping) {
      if (absVal >= 10000000) {
        return '$neg$sym${(absVal / 10000000).toStringAsFixed(1)}Cr';
      }
      if (absVal >= 100000) {
        return '$neg$sym${(absVal / 100000).toStringAsFixed(1)}L';
      }
      if (absVal >= 1000) {
        return '$neg$sym${(absVal / 1000).toStringAsFixed(1)}K';
      }
    } else {
      if (absVal >= 1000000) {
        return '$neg$sym${(absVal / 1000000).toStringAsFixed(1)}M';
      }
      if (absVal >= 1000) {
        return '$neg$sym${(absVal / 1000).toStringAsFixed(1)}K';
      }
    }
    return '$neg$sym${absVal.toStringAsFixed(0)}';
  }
}

class CurrencyConfig {
  CurrencyConfig._();

  static const AppCurrency inr = AppCurrency(
    code: 'INR',
    name: 'Indian Rupee',
    symbol: '₹',
    pdfSymbol: 'INR',
    decimalDigits: 2,
    useIndianGrouping: true,
  );

  static const AppCurrency usd = AppCurrency(
    code: 'USD',
    name: 'US Dollar',
    symbol: '\$',
    pdfSymbol: 'USD',
    decimalDigits: 2,
  );

  static const AppCurrency sar = AppCurrency(
    code: 'SAR',
    name: 'Saudi Riyal',
    symbol: 'SAR',
    pdfSymbol: 'SAR',
    decimalDigits: 2,
  );

  static const AppCurrency aed = AppCurrency(
    code: 'AED',
    name: 'UAE Dirham',
    symbol: 'AED',
    pdfSymbol: 'AED',
    decimalDigits: 2,
  );

  static const AppCurrency qar = AppCurrency(
    code: 'QAR',
    name: 'Qatari Riyal',
    symbol: 'QAR',
    pdfSymbol: 'QAR',
    decimalDigits: 2,
  );

  static const AppCurrency kwd = AppCurrency(
    code: 'KWD',
    name: 'Kuwaiti Dinar',
    symbol: 'KWD',
    pdfSymbol: 'KWD',
    decimalDigits: 3,
  );

  static const AppCurrency bhd = AppCurrency(
    code: 'BHD',
    name: 'Bahraini Dinar',
    symbol: 'BHD',
    pdfSymbol: 'BHD',
    decimalDigits: 3,
  );

  static const AppCurrency omr = AppCurrency(
    code: 'OMR',
    name: 'Omani Rial',
    symbol: 'OMR',
    pdfSymbol: 'OMR',
    decimalDigits: 3,
  );

  static const List<AppCurrency> supported = [
    inr,
    usd,
    sar,
    aed,
    qar,
    kwd,
    bhd,
    omr,
  ];

  static AppCurrency byCode(String? code) {
    if (code == null) return inr;
    final upper = code.toUpperCase();
    return supported.firstWhere(
      (c) => c.code == upper,
      orElse: () => inr,
    );
  }
}
