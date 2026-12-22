import 'package:flutter/services.dart';

class KmEvalResult {
  final double? value;
  final bool isExpression;
  final bool isValid;
  final String? error;

  const KmEvalResult({
    required this.value,
    required this.isExpression,
    required this.isValid,
    this.error,
  });

  String? get formattedOneDecimal =>
      value == null ? null : ((value! * 10).round() / 10).toStringAsFixed(1);
}

/// Parses a km text input or `+` sum expression like `2.1+1.4` or `2+` -> `2.0`.
/// Rejects invalid characters, `++`, `-`, multiple dots in one operand, or values > [maxKm].
KmEvalResult evaluateKmExpression(
  String raw, {
  double maxKm = 80.0,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return const KmEvalResult(value: 0.0, isExpression: false, isValid: true);
  }

  if (!RegExp(r'^[0-9.+]+$').hasMatch(trimmed)) {
    return const KmEvalResult(
      value: null,
      isExpression: false,
      isValid: false,
      error: 'Only digits, dot and + allowed',
    );
  }
  if (trimmed.startsWith('+') || trimmed.contains('++')) {
    return const KmEvalResult(
      value: null,
      isExpression: true,
      isValid: false,
      error: 'Check + in expression',
    );
  }

  // Ignore trailing '+' while typing (e.g. "2+" -> 2.0)
  final normalized = trimmed.endsWith('+')
      ? trimmed.substring(0, trimmed.length - 1)
      : trimmed;
  if (normalized.isEmpty) {
    return const KmEvalResult(value: 0.0, isExpression: false, isValid: true);
  }

  final hasPlus = trimmed.contains('+');
  final parts = normalized.split('+');
  var sum = 0.0;

  for (final part in parts) {
    if (part.isEmpty || part == '.') {
      return const KmEvalResult(
        value: null,
        isExpression: true,
        isValid: false,
        error: 'Incomplete number',
      );
    }
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(part)) {
      return KmEvalResult(
        value: null,
        isExpression: hasPlus,
        isValid: false,
        error: 'Invalid km number',
      );
    }
    final parsed = double.tryParse(part);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return KmEvalResult(
        value: null,
        isExpression: hasPlus,
        isValid: false,
        error: 'Invalid km number',
      );
    }
    sum += parsed;
  }

  final rounded = (sum * 10).round() / 10.0;
  if (rounded < 0 || rounded > maxKm) {
    return KmEvalResult(
      value: null,
      isExpression: hasPlus,
      isValid: false,
      error: 'Max ${maxKm.toStringAsFixed(0)} km',
    );
  }

  return KmEvalResult(
    value: rounded,
    isExpression: hasPlus,
    isValid: true,
  );
}

/// TextInputFormatter allowing digits, single dots per term, and `+` sum separators.
class KmExpressionInputFormatter extends TextInputFormatter {
  final double maxKm;

  KmExpressionInputFormatter({this.maxKm = 80.0});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final next = newValue.text;
    if (next.isEmpty) return newValue;
    if (!RegExp(r'^[0-9.+]+$').hasMatch(next)) return oldValue;
    if (next.startsWith('+') || next.contains('++')) return oldValue;

    // Validate each operand has at most 1 decimal point and at most 2 decimals while typing
    final parts = next.split('+');
    for (var i = 0; i < parts.length; i++) {
      final p = parts[i];
      if (p.isEmpty) continue; // trailing + allows empty last segment while typing
      if ('.'.allMatches(p).length > 1) return oldValue;
      final dotIdx = p.indexOf('.');
      if (dotIdx >= 0 && p.length - dotIdx - 1 > 2) return oldValue;
      if (dotIdx == -1 && p.length > 3) return oldValue;
      if (dotIdx > 3) return oldValue;
    }

    // Cap overly huge evaluated sums unless still typing an incomplete part
    final eval = evaluateKmExpression(next, maxKm: maxKm);
    if (eval.error != null && eval.error!.startsWith('Max ')) {
      return oldValue;
    }
    return newValue;
  }
}
