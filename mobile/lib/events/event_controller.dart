import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/events/event_registry.dart';
import 'package:rider_khata/events/event_theme.dart';

const _festiveEnabledKey = 'event_festive_theme_enabled';
const _festiveSoundsKey = 'event_festive_sounds_enabled';
const _serverOffsetMsKey = 'event_server_clock_offset_ms';
const _lastServerUtcMsKey = 'event_last_known_server_utc_ms';
const _serverEventsJsonKey = 'event_server_overrides_json';

class ServerEventOverride {
  final String id;
  final DateTime? startsAtUtc;
  final DateTime? endsAtUtc;
  final bool enabled;

  const ServerEventOverride({
    required this.id,
    this.startsAtUtc,
    this.endsAtUtc,
    required this.enabled,
  });

  factory ServerEventOverride.fromApi(AppEventOut ev) {
    return ServerEventOverride(
      id: ev.id,
      startsAtUtc: DateTime.tryParse(ev.startsAt)?.toUtc(),
      endsAtUtc: DateTime.tryParse(ev.endsAt)?.toUtc(),
      enabled: ev.enabled ?? true,
    );
  }

  factory ServerEventOverride.fromJson(Map<String, dynamic> json) {
    return ServerEventOverride(
      id: (json['id'] ?? '').toString(),
      startsAtUtc: json['starts_at'] == null
          ? null
          : DateTime.tryParse(json['starts_at'].toString())?.toUtc(),
      endsAtUtc: json['ends_at'] == null
          ? null
          : DateTime.tryParse(json['ends_at'].toString())?.toUtc(),
      enabled: json['enabled'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        if (startsAtUtc != null) 'starts_at': startsAtUtc!.toIso8601String(),
        if (endsAtUtc != null) 'ends_at': endsAtUtc!.toIso8601String(),
        'enabled': enabled,
      };
}

class EventState {
  /// Currently scheduled event within its active server-verified time window
  /// (ignoring the user's personal toggle, so Profile still shows the switch).
  final EventTheme? scheduledEvent;

  /// Active event actually applied to the UI ([scheduledEvent] when
  /// [festiveThemeEnabled] is true).
  final EventTheme? activeEvent;

  final bool festiveThemeEnabled;
  final bool festiveSoundsEnabled;
  final int? serverClockOffsetMs;
  final int? lastKnownServerUtcMs;
  final Map<String, ServerEventOverride> overrides;

  const EventState({
    this.scheduledEvent,
    this.activeEvent,
    this.festiveThemeEnabled = true,
    this.festiveSoundsEnabled = false,
    this.serverClockOffsetMs,
    this.lastKnownServerUtcMs,
    this.overrides = const {},
  });

  bool get isEventActive => activeEvent != null;

  EventState copyWith({
    EventTheme? scheduledEvent,
    bool clearScheduled = false,
    EventTheme? activeEvent,
    bool clearActive = false,
    bool? festiveThemeEnabled,
    bool? festiveSoundsEnabled,
    int? serverClockOffsetMs,
    int? lastKnownServerUtcMs,
    Map<String, ServerEventOverride>? overrides,
  }) {
    return EventState(
      scheduledEvent: clearScheduled ? null : (scheduledEvent ?? this.scheduledEvent),
      activeEvent: clearActive ? null : (activeEvent ?? this.activeEvent),
      festiveThemeEnabled: festiveThemeEnabled ?? this.festiveThemeEnabled,
      festiveSoundsEnabled: festiveSoundsEnabled ?? this.festiveSoundsEnabled,
      serverClockOffsetMs: serverClockOffsetMs ?? this.serverClockOffsetMs,
      lastKnownServerUtcMs: lastKnownServerUtcMs ?? this.lastKnownServerUtcMs,
      overrides: overrides ?? this.overrides,
    );
  }
}

final eventControllerProvider =
    StateNotifierProvider<EventController, EventState>((ref) {
  return EventController();
});

final activeEventProvider = Provider<EventTheme?>((ref) {
  return ref.watch(eventControllerProvider).activeEvent;
});

class EventController extends StateNotifier<EventState> {
  final List<EventTheme> _events;
  final DateTime Function() _deviceNowUtc;
  final bool _persistPrefs;

  DateTime? _liveSyncServerUtc;
  Stopwatch? _liveSyncStopwatch;
  Timer? _expiryTimer;

  EventController({
    List<EventTheme>? events,
    DateTime Function()? deviceNowUtc,
    bool persistPrefs = true,
  })  : _events = events ?? EventRegistry.all,
        _deviceNowUtc = deviceNowUtc ?? (() => DateTime.now().toUtc()),
        _persistPrefs = persistPrefs,
        super(const EventState()) {
    _recompute();
    if (_persistPrefs) {
      unawaited(_loadFromPrefs());
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  /// Returns current UTC time anchored to live server time (or monotonic
  /// cached server time if offline) so changing the phone date backwards or
  /// forwards cannot keep an expired theme alive.
  DateTime effectiveNowUtc() {
    final deviceUtc = _deviceNowUtc();
    if (_liveSyncServerUtc != null && _liveSyncStopwatch != null) {
      return _liveSyncServerUtc!.add(_liveSyncStopwatch!.elapsed);
    }
    final offsetMs = state.serverClockOffsetMs;
    final highWaterMs = state.lastKnownServerUtcMs;
    var candidateMs = deviceUtc.millisecondsSinceEpoch + (offsetMs ?? 0);
    if (highWaterMs != null && candidateMs < highWaterMs) {
      candidateMs = highWaterMs;
    }
    return DateTime.fromMillisecondsSinceEpoch(candidateMs, isUtc: true);
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeEnabled = prefs.getBool(_festiveEnabledKey) ?? true;
      final soundsEnabled = prefs.getBool(_festiveSoundsKey) ?? false;
      final offsetMs = prefs.getInt(_serverOffsetMsKey);
      final highWaterMs = prefs.getInt(_lastServerUtcMsKey);
      final rawOverrides = prefs.getString(_serverEventsJsonKey);

      final loadedOverrides = <String, ServerEventOverride>{};
      if (rawOverrides != null && rawOverrides.isNotEmpty) {
        final decoded = jsonDecode(rawOverrides);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              loadedOverrides[entry.key] =
                  ServerEventOverride.fromJson(entry.value as Map<String, dynamic>);
            }
          }
        }
      }

      if (!mounted) return;
      state = state.copyWith(
        festiveThemeEnabled: themeEnabled,
        festiveSoundsEnabled: soundsEnabled,
        serverClockOffsetMs: offsetMs,
        lastKnownServerUtcMs: highWaterMs,
        overrides: loadedOverrides,
      );
      _recompute();
    } catch (_) {
      // Safe fallback when SharedPreferences is not available.
    }
  }

  /// Apply `/app/config` response. Set [fromLiveServer] to true only for live HTTP
  /// responses (not stale local cache) so `serverTime` anchors the clock safely.
  Future<void> applyAppConfig(
    AppConfigOut config, {
    required bool fromLiveServer,
  }) async {
    final overrideMap = <String, ServerEventOverride>{};
    for (final ev in config.events ?? const <AppEventOut>[]) {
      overrideMap[ev.id] = ServerEventOverride.fromApi(ev);
    }

    int? nextOffset = state.serverClockOffsetMs;
    int? nextHighWater = state.lastKnownServerUtcMs;
    final parsedServer = DateTime.tryParse(config.serverTime)?.toUtc();
    if (parsedServer != null) {
      final serverMs = parsedServer.millisecondsSinceEpoch;
      if (fromLiveServer) {
        _liveSyncServerUtc = parsedServer;
        _liveSyncStopwatch = Stopwatch()..start();
        nextOffset = serverMs - _deviceNowUtc().millisecondsSinceEpoch;
      }
      if (nextHighWater == null || serverMs > nextHighWater) {
        nextHighWater = serverMs;
      }
    }

    state = state.copyWith(
      serverClockOffsetMs: nextOffset,
      lastKnownServerUtcMs: nextHighWater,
      overrides: overrideMap.isEmpty && !fromLiveServer ? state.overrides : overrideMap,
    );
    _recompute();

    if (_persistPrefs) {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (nextOffset != null) await prefs.setInt(_serverOffsetMsKey, nextOffset);
        if (nextHighWater != null) await prefs.setInt(_lastServerUtcMsKey, nextHighWater);
        final serialized = jsonEncode(
          state.overrides.map((k, v) => MapEntry(k, v.toJson())),
        );
        await prefs.setString(_serverEventsJsonKey, serialized);
      } catch (_) {}
    }
  }

  Future<void> setFestiveThemeEnabled(bool enabled) async {
    if (!mounted || state.festiveThemeEnabled == enabled) return;
    state = state.copyWith(festiveThemeEnabled: enabled);
    _recompute();
    if (_persistPrefs) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_festiveEnabledKey, enabled);
      } catch (_) {}
    }
  }

  Future<void> setFestiveSoundsEnabled(bool enabled) async {
    if (!mounted || state.festiveSoundsEnabled == enabled) return;
    state = state.copyWith(festiveSoundsEnabled: enabled);
    if (_persistPrefs) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_festiveSoundsKey, enabled);
      } catch (_) {}
    }
  }

  @visibleForTesting
  void recomputeForTest() => _recompute();

  void _recompute() {
    if (!mounted) return;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    final now = effectiveNowUtc();

    EventTheme? scheduled;
    DateTime? activeEndUtc;

    for (final ev in _events) {
      final ov = state.overrides[ev.id];
      if (ov != null && !ov.enabled) {
        continue;
      }
      final effStart = ov?.startsAtUtc ?? ev.startsAtUtc;
      final effEnd = ov?.endsAtUtc ?? ev.endsAtUtc;
      if (!now.isBefore(effStart) && !now.isAfter(effEnd)) {
        scheduled = ev;
        activeEndUtc = effEnd;
        break;
      }
    }

    final active =
        (scheduled != null && state.festiveThemeEnabled) ? scheduled : null;
    state = state.copyWith(
      scheduledEvent: scheduled,
      clearScheduled: scheduled == null,
      activeEvent: active,
      clearActive: active == null,
    );

    if (!mounted) return;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    if (scheduled != null && activeEndUtc != null) {
      final remaining = activeEndUtc.difference(now) + const Duration(milliseconds: 50);
      if (remaining > Duration.zero && remaining <= const Duration(days: 20)) {
        _expiryTimer = Timer(remaining, () {
          if (mounted) _recompute();
        });
      }
    }
  }
}
