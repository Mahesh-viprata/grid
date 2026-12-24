/// Indian Rupee currency formatter with standard Lakh/Crore comma grouping
/// (e.g., 293100 -> '₹2,93,100', 17450 -> '₹17,450').
class AppCurrency {
  const AppCurrency._();

  /// Formats [amount] using Indian digit grouping (##,##,###).
  /// When [showSymbol] is true (default), prefixes `'₹'`.
  /// Negative values render as `'-₹1,200'`.
  static String format(
    num amount, {
    bool showSymbol = true,
    bool showDecimals = false,
  }) {
    final isNegative = amount < 0;
    final absVal = amount.abs();
    final fixed = showDecimals
        ? absVal.toStringAsFixed(2)
        : absVal.round().toString();
    final parts = fixed.split('.');
    final intPart = parts[0];
    final decPart = parts.length > 1 ? '.${parts[1]}' : '';

    final formattedInt = _indianGroup(intPart);
    final sign = isNegative ? '-' : '';
    final symbol = showSymbol ? '₹' : '';
    return '$sign$symbol$formattedInt$decPart';
  }

  /// Compact Indian formatting for tight badges (e.g. ₹2.93L, ₹17.5K).
  static String compact(num amount, {bool showSymbol = true}) {
    final isNegative = amount < 0;
    final absVal = amount.abs().toDouble();
    final sign = isNegative ? '-' : '';
    final symbol = showSymbol ? '₹' : '';

    if (absVal >= 10000000) {
      return '$sign$symbol${_trimZero((absVal / 10000000).toStringAsFixed(2))}Cr';
    }
    if (absVal >= 100000) {
      return '$sign$symbol${_trimZero((absVal / 100000).toStringAsFixed(2))}L';
    }
    if (absVal >= 10000) {
      return '$sign$symbol${_trimZero((absVal / 1000).toStringAsFixed(1))}K';
    }
    return format(amount, showSymbol: showSymbol);
  }

  static String _indianGroup(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    final rest = digits.substring(0, digits.length - 3);
    final buf = StringBuffer();
    var count = 0;
    for (var i = rest.length - 1; i >= 0; i--) {
      buf.write(rest[i]);
      count++;
      if (count == 2 && i != 0) {
        buf.write(',');
        count = 0;
      }
    }
    final groupedRest = buf.toString().split('').reversed.join();
    return '$groupedRest,$lastThree';
  }

  static String _trimZero(String s) {
    if (!s.contains('.')) return s;
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
