import 'package:flutter/services.dart';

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

  /// Parse a formatted or decimal string like "1,250", "650.50", or "-50" into integer paise.
  static int parsePaise(Object? raw) {
    if (raw == null) return 0;
    final text = raw.toString().trim().replaceAll(',', '');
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
  /// Whole rupees are displayed by default (e.g. ₹74.88 -> ₹75).
  static String formatInr(
    int paise, {
    bool showDecimals = false,
    bool showPlusSign = false,
    bool withSymbol = true,
  }) {
    final negative = paise < 0;
    final absPaise = paise.abs();

    late final int rupees;
    late final int rem;
    if (showDecimals) {
      rupees = absPaise ~/ 100;
      rem = absPaise % 100;
    } else {
      rupees = (absPaise + 50) ~/ 100;
      rem = 0;
    }

    final groupedRupees = groupIndianDigits(rupees.toString());
    final decimalPart = (showDecimals && rem != 0)
        ? '.${rem.toString().padLeft(2, '0')}'
        : '';

    final sign = (negative && (rupees > 0 || rem > 0))
        ? '-'
        : (showPlusSign && (rupees > 0 || rem > 0) ? '+' : '');
    final symbol = withSymbol ? currencySymbol : '';
    return '$sign$symbol$groupedRupees$decimalPart';
  }

  static String groupIndianDigits(String digits) {
    final cleaned = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.length <= 3) return cleaned;
    final lastThree = cleaned.substring(cleaned.length - 3);
    var rest = cleaned.substring(0, cleaned.length - 3);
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

/// Accepts digits only and formats live with Indian digit grouping (e.g. 1,250).
class IndianAmountInputFormatter extends TextInputFormatter {
  final int maxDigits;

  IndianAmountInputFormatter({this.maxDigits = 7});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > maxDigits) {
      digits = digits.substring(0, maxDigits);
    }
    // Strip accidental leading zeros unless single '0'
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    final formatted = MoneyFormatter.groupIndianDigits(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class IstDateHelper {
  IstDateHelper._();

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Current date/time in Asia/Kolkata (fixed UTC+05:30).
  static DateTime nowIst() => DateTime.now().toUtc().add(_istOffset);

  static String formatYyyyMmDd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String todayIstString() => formatYyyyMmDd(nowIst());

  /// Format "2026-12-16" as "Today, Wed 16 Dec", "Yesterday, Tue 15 Dec", or "Mon 14 Dec".
  static String formatFriendlyDate(String yyyyMmDd, {DateTime? nowOverride}) {
    final parsed = DateTime.tryParse(yyyyMmDd);
    if (parsed == null) return yyyyMmDd;
    final now = nowOverride ?? nowIst();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(parsed.year, parsed.month, parsed.day);
    final diff = today.difference(target).inDays;

    final short = '${_weekdays[target.weekday - 1]} ${target.day} ${_months[target.month - 1]}';
    if (diff == 0) return 'Today, $short';
    if (diff == 1) return 'Yesterday, $short';
    if (target.year != today.year) {
      return '$short ${target.year}';
    }
    return short;
  }

  /// Format "21:00:00" or "21:00" as "9:00 PM".
  static String format12Hour(String rawTime) {
    final parts = rawTime.split(':');
    if (parts.length < 2) return rawTime;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }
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
    } else if (cleaned.startsWith('91') && cleaned.length == 12) {
      cleaned = cleaned.substring(2);
    } else if (cleaned.startsWith('0') && cleaned.length == 11) {
      cleaned = cleaned.substring(1);
    }
    if (!_indianMobileRe.hasMatch(cleaned)) {
      return null;
    }
    return cleaned;
  }
}
