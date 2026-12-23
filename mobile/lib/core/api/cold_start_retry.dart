import 'dart:async';

import 'package:rider_khata/core/api/api_client.dart';

/// Configuration & capped exponential backoff helper for Render / Neon
/// cold-start wakeups (`502`, `503`, `504`, or gateway timeouts) up to 90s.
class ColdStartRetryConfig {
  /// Backoff intervals (2s -> 4s -> 6s -> 8s -> 10s, then 10s repeated).
  static const List<Duration> defaultDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 6),
    Duration(seconds: 8),
    Duration(seconds: 10),
  ];

  final List<Duration> backoffDelays;
  final Duration maxTotalDuration;
  final Future<void> Function(Duration delay) sleep;
  final DateTime Function() nowUtc;

  const ColdStartRetryConfig({
    this.backoffDelays = defaultDelays,
    this.maxTotalDuration = const Duration(seconds: 90),
    this.sleep = _defaultSleep,
    this.nowUtc = _defaultNowUtc,
  });

  static Future<void> _defaultSleep(Duration delay) =>
      Future<void>.delayed(delay);

  static DateTime _defaultNowUtc() => DateTime.now().toUtc();

  Duration delayForAttempt(int attemptIndex) {
    if (backoffDelays.isEmpty) return const Duration(seconds: 2);
    if (attemptIndex < backoffDelays.length) {
      return backoffDelays[attemptIndex];
    }
    return backoffDelays.last;
  }
}

/// Returns true only when [err] represents a recoverable cold-start /
/// sleeping-server condition (`502`, `503`, `504`, or connection/socket wakeup
/// failure) and NOT a 4xx auth/validation failure or internal 500 bug.
bool isColdStartRecoverable(ApiException err) {
  final code = err.statusCode;
  if (code == 502 || code == 503 || code == 504) return true;
  if (code == null && err.code == 'network_error') return true;
  return false;
}

/// Executes [operation] with capped exponential backoff up to [config.maxTotalDuration]
/// whenever a Render/Neon cold-start error (`502`, `503`, `504`, or gateway
/// timeout) occurs, invoking [onWakingUp] before sleeping so the splash UI keeps
/// the rider cruising calmly instead of surfacing raw HTTP exceptions.
Future<T> runWithColdStartRetry<T>({
  required Future<T> Function() operation,
  ColdStartRetryConfig config = const ColdStartRetryConfig(),
  void Function(int attempt, Duration elapsed)? onWakingUp,
}) async {
  final startedAt = config.nowUtc();
  var attempt = 0;

  while (true) {
    try {
      return await operation();
    } on ApiException catch (e) {
      if (!isColdStartRecoverable(e)) rethrow;

      final elapsed = config.nowUtc().difference(startedAt);
      if (elapsed >= config.maxTotalDuration) {
        rethrow;
      }

      var wait = config.delayForAttempt(attempt);
      final remaining = config.maxTotalDuration - elapsed;
      if (remaining <= Duration.zero) rethrow;
      if (wait > remaining) wait = remaining;

      attempt += 1;
      onWakingUp?.call(attempt, elapsed);
      await config.sleep(wait);
    }
  }
}
