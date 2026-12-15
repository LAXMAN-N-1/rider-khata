/// Integer-paise money math and Asia/Kolkata date helpers.
/// Never uses IEEE-754 floats for currency parsing or formatting.
class MoneyFormatter {
  MoneyFormatter._();

  static String currencySymbol = '₹';

  static void applyCurrencySymbol(String? symbol) {
    if (symbol != null && symbol.trim().isNotEmpty) {
      currencySymbol = symbol.trim();
    }
  }

  /// Parse a decimal string like "1234.50", "-50.25", or "1000" into integer paise.
  static int parsePaise(Object? raw) {
    if (raw == null) return 0;
    final text = raw.toString().trim();
    if (text.isEmpty) return 0;

    final negative = text.startsWith('-');
    final unsigned = negative || text.startsWith('+') ? text.substring(1) : text;
    final parts = unsigned.split('.');
    final rupeesPart = parts[0].isEmpty ? '0' : parts[0];
    final paiseRaw = parts.length > 1 ? parts[1] : '';
    final paiseTwo = paiseRaw.padRight(2, '0').substring(0, 2);

    final rupees = int.tryParse(rupeesPart) ?? 0;
    final paise = int.tryParse(paiseTwo) ?? 0;
    final total = rupees * 100 + paise;
    return negative ? -total : total;
  }

  /// Convert integer paise back to a 2-decimal API string (e.g. 65050 -> "650.50").
  static String paiseToApiString(int paise) {
    final negative = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final rem = (absPaise % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}$rupees.$rem';
  }

  /// Format integer paise using Indian digit grouping (1,23,456).
  static String formatInr(
    int paise, {
    bool showDecimals = false,
    bool showPlusSign = false,
    bool withSymbol = true,
  }) {
    final negative = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final rem = absPaise % 100;

    final groupedRupees = _groupIndianDigits(rupees.toString());
    final includeDecimals = showDecimals || rem != 0;
    final decimalPart = includeDecimals ? '.${rem.toString().padLeft(2, '0')}' : '';

    final sign = negative ? '-' : (showPlusSign && paise > 0 ? '+' : '');
    final symbol = withSymbol ? currencySymbol : '';
    return '$sign$symbol$groupedRupees$decimalPart';
  }

  static String _groupIndianDigits(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      groups.insert(0, rest);
    }
    return '${groups.join(',')},$lastThree';
  }
}

class IstDateHelper {
  IstDateHelper._();

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);

  /// Current date/time in Asia/Kolkata (fixed UTC+05:30).
  static DateTime nowIst() => DateTime.now().toUtc().add(_istOffset);

  static String formatYyyyMmDd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String todayIstString() => formatYyyyMmDd(nowIst());
}

class PhoneHelper {
  PhoneHelper._();

  static final RegExp _cleanRe = RegExp(r'[\s\-()]+');
  static final RegExp _indianMobileRe = RegExp(r'^[6-9]\d{9}$');

  /// Normalize an Indian mobile input or return null if invalid.
  static String? normalizeOrNull(String raw) {
    var cleaned = raw.trim().replaceAll(_cleanRe, '');
    if (cleaned.startsWith('+91')) {
      cleaned = cleaned.substring(3);
    } else if (cleaned.length == 12 && cleaned.startsWith('91')) {
      cleaned = cleaned.substring(2);
    } else if (cleaned.length == 11 && cleaned.startsWith('0')) {
      cleaned = cleaned.substring(1);
    }
    return _indianMobileRe.hasMatch(cleaned) ? cleaned : null;
  }
}
