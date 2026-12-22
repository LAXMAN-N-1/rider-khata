import 'package:flutter/services.dart';

const _festiveAudioChannel = MethodChannel('com.riderkhata/festive_audio');

/// Subtle haptic feedback on gift tap or goal celebration.
Future<void> triggerGiftHaptic() async {
  try {
    await HapticFeedback.lightImpact();
  } catch (_) {}
}

Future<void> triggerCelebrationHaptic() async {
  try {
    await HapticFeedback.mediumImpact();
  } catch (_) {}
}

/// Optional quiet holiday chime played ONLY on daily goal done when
/// the user enabled Festive Sounds AND Android ringer mode is Normal.
Future<void> playGentleFestiveJingle({required bool enabled}) async {
  if (!enabled) return;
  try {
    await _festiveAudioChannel.invokeMethod<bool>('playSoftChime');
  } catch (_) {
    // Graceful no-op on Web, iOS, or unit tests without platform audio channel.
  }
}
