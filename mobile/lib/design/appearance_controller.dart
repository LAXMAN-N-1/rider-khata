import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/design/app_motion.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

const _prefsKeyAppearance = 'rk_appearance_prefs_v2';

/// App-wide visual style dimension, orthogonal to light/dark [ThemeMode].
enum ThemeStyle {
  regular('regular', 'Regular'),
  event('event', 'Event');

  final String slug;
  final String label;
  const ThemeStyle(this.slug, this.label);

  static ThemeStyle? fromSlug(String? slug) {
    for (final v in ThemeStyle.values) {
      if (v.slug == slug) return v;
    }
    return null;
  }
}

/// Ride buddy appearance cadence on calm idle moments.
enum RideBuddyFrequency {
  often('often', 'Often'),
  sometimes('sometimes', 'Sometimes'),
  rarely('rarely', 'Rarely');

  final String slug;
  final String label;
  const RideBuddyFrequency(this.slug, this.label);

  static RideBuddyFrequency fromSlug(String? slug) {
    return RideBuddyFrequency.values.firstWhere(
      (v) => v.slug == slug,
      orElse: () => RideBuddyFrequency.sometimes,
    );
  }
}

/// Immutable user preferences for Style, Mode, Contrast, Motion, and Ride Buddy.
@immutable
class AppearanceState {
  /// Explicit user choice (`null` means follow Event while active, else Regular).
  final ThemeStyle? stylePreference;
  final ThemeMode themeMode;
  final bool highContrast;
  final AnimationTier animationTier;
  final bool rideBuddyEnabled;
  final RideBuddyFrequency rideBuddyFrequency;
  final bool soundsEnabled;
  final bool hapticsEnabled;
  final bool celebrationsEnabled;
  final String? lastBigCelebrationIstDate;
  final List<String> seenEventIds;
  final String? lastActiveEventId;
  final String? pendingEventEndedNotice;

  const AppearanceState({
    this.stylePreference,
    this.themeMode = ThemeMode.system,
    this.highContrast = false,
    this.animationTier = AnimationTier.balanced,
    this.rideBuddyEnabled = true,
    this.rideBuddyFrequency = RideBuddyFrequency.sometimes,
    this.soundsEnabled = false,
    this.hapticsEnabled = true,
    this.celebrationsEnabled = true,
    this.lastBigCelebrationIstDate,
    this.seenEventIds = const [],
    this.lastActiveEventId,
    this.pendingEventEndedNotice,
  });

  /// Effective style given the current [scheduledEvent].
  ThemeStyle effectiveStyle(EventTheme? scheduledEvent) {
    if (scheduledEvent == null) return ThemeStyle.regular;
    return stylePreference ?? ThemeStyle.event;
  }

  /// Active [EventTheme] to apply only when an event is scheduled AND selected.
  EventTheme? resolveActiveEvent(EventTheme? scheduledEvent) {
    if (scheduledEvent == null) return null;
    return effectiveStyle(scheduledEvent) == ThemeStyle.event
        ? scheduledEvent
        : null;
  }

  /// Returns [scheduledEvent] if the user has not yet seen its arrival prompt.
  EventTheme? unseenArrivalEvent(EventTheme? scheduledEvent) {
    if (scheduledEvent == null) return null;
    if (seenEventIds.contains(scheduledEvent.id)) return null;
    return scheduledEvent;
  }

  Map<String, dynamic> toServerJson() => <String, dynamic>{
    if (stylePreference != null) 'style': stylePreference!.slug,
    'mode': themeMode.name,
    'high_contrast': highContrast,
    'animation_tier': animationTier.slug,
    'ride_buddy_enabled': rideBuddyEnabled,
    'ride_buddy_frequency': rideBuddyFrequency.slug,
    'sounds_enabled': soundsEnabled,
    'haptics_enabled': hapticsEnabled,
    'celebrations_enabled': celebrationsEnabled,
    'seen_event_ids': seenEventIds,
  };

  Map<String, dynamic> toLocalJson() => <String, dynamic>{
    ...toServerJson(),
    if (lastActiveEventId != null) 'last_active_event_id': lastActiveEventId,
    if (lastBigCelebrationIstDate != null)
      'last_big_celebration_ist_date': lastBigCelebrationIstDate,
  };

  factory AppearanceState.fromJson(Map<String, dynamic> json) {
    final modeRaw = json['mode']?.toString();
    final mode = switch (modeRaw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final seenRaw = json['seen_event_ids'];
    final seen = seenRaw is List
        ? seenRaw.map((e) => e.toString()).toList()
        : const <String>[];

    return AppearanceState(
      stylePreference: ThemeStyle.fromSlug(json['style']?.toString()),
      themeMode: mode,
      highContrast: json['high_contrast'] as bool? ?? false,
      animationTier: AnimationTier.fromSlug(json['animation_tier']?.toString()),
      rideBuddyEnabled: json['ride_buddy_enabled'] as bool? ?? true,
      rideBuddyFrequency: RideBuddyFrequency.fromSlug(
        json['ride_buddy_frequency']?.toString(),
      ),
      soundsEnabled: json['sounds_enabled'] as bool? ?? false,
      hapticsEnabled: json['haptics_enabled'] as bool? ?? true,
      celebrationsEnabled: json['celebrations_enabled'] as bool? ?? true,
      lastBigCelebrationIstDate: json['last_big_celebration_ist_date']
          ?.toString(),
      seenEventIds: seen,
      lastActiveEventId: json['last_active_event_id']?.toString(),
    );
  }

  AppearanceState copyWith({
    ThemeStyle? stylePreference,
    bool clearStylePreference = false,
    ThemeMode? themeMode,
    bool? highContrast,
    AnimationTier? animationTier,
    bool? rideBuddyEnabled,
    RideBuddyFrequency? rideBuddyFrequency,
    bool? soundsEnabled,
    bool? hapticsEnabled,
    bool? celebrationsEnabled,
    String? lastBigCelebrationIstDate,
    List<String>? seenEventIds,
    String? lastActiveEventId,
    bool clearLastActiveEventId = false,
    String? pendingEventEndedNotice,
    bool clearPendingEventEndedNotice = false,
  }) {
    return AppearanceState(
      stylePreference: clearStylePreference
          ? null
          : (stylePreference ?? this.stylePreference),
      themeMode: themeMode ?? this.themeMode,
      highContrast: highContrast ?? this.highContrast,
      animationTier: animationTier ?? this.animationTier,
      rideBuddyEnabled: rideBuddyEnabled ?? this.rideBuddyEnabled,
      rideBuddyFrequency: rideBuddyFrequency ?? this.rideBuddyFrequency,
      soundsEnabled: soundsEnabled ?? this.soundsEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      celebrationsEnabled: celebrationsEnabled ?? this.celebrationsEnabled,
      lastBigCelebrationIstDate:
          lastBigCelebrationIstDate ?? this.lastBigCelebrationIstDate,
      seenEventIds: seenEventIds ?? this.seenEventIds,
      lastActiveEventId: clearLastActiveEventId
          ? null
          : (lastActiveEventId ?? this.lastActiveEventId),
      pendingEventEndedNotice: clearPendingEventEndedNotice
          ? null
          : (pendingEventEndedNotice ?? this.pendingEventEndedNotice),
    );
  }
}

/// Global trigger for the 500ms circular reveal overlay in [RiderKhataApp].
final styleCircularRevealProvider = Provider<ValueNotifier<Offset?>>((ref) {
  final notifier = ValueNotifier<Offset?>(null);
  ref.onDispose(notifier.dispose);
  return notifier;
});

/// Central Appearance state combining local persistence, server `/me`
/// preference sync, and active [EventController] schedule bridging.
final appearanceProvider =
    StateNotifierProvider<AppearanceController, AppearanceState>((ref) {
      final ctrl = AppearanceController(
        persistPrefs: true,
        onSyncToServer: (prefs) async {
          final authState = ref.read(authProvider);
          if (authState.status != AuthStatus.authenticated) return;
          try {
            await ref
                .read(authProvider.notifier)
                .updateMe(UpdateMeRequest(preferences: prefs));
          } catch (_) {
            // Non-blocking: local prefs are already saved and will retry later.
          }
        },
        onSyncEventController: (stylePref, scheduled, sounds) async {
          final evCtrl = ref.read(eventControllerProvider.notifier);
          final enableEvent =
              scheduled != null &&
              (stylePref == null || stylePref == ThemeStyle.event);
          await evCtrl.setFestiveThemeEnabled(enableEvent);
          await evCtrl.setFestiveSoundsEnabled(sounds);
        },
        onSyncLegacyThemeMode: (mode) =>
            ref.read(themeModeProvider.notifier).setThemeMode(mode),
      );

      ref.listen<AuthState>(authProvider, (prev, next) {
        final serverPrefs = next.user?.preferences;
        if (next.status == AuthStatus.authenticated &&
            serverPrefs != null &&
            serverPrefs.isNotEmpty &&
            prev?.user?.preferences != serverPrefs) {
          unawaited(ctrl.applyServerPreferences(serverPrefs));
        }
      });

      ref.listen<EventState>(eventControllerProvider, (prev, next) {
        if (prev?.scheduledEvent?.id != next.scheduledEvent?.id) {
          unawaited(ctrl.handleEventWindowChange(next.scheduledEvent));
        }
      });

      return ctrl;
    });

/// Derived provider resolving the effective [EventTheme] cleanly for the app.
final effectiveStyleEventProvider = Provider<EventTheme?>((ref) {
  final scheduled = ref.watch(eventControllerProvider).scheduledEvent;
  final appearance = ref.watch(appearanceProvider);
  return appearance.resolveActiveEvent(scheduled);
});

/// StateNotifier managing rider Style, Mode, Contrast, Motion & Ride Buddy.
class AppearanceController extends StateNotifier<AppearanceState> {
  final bool _persistPrefs;
  final Future<void> Function(Map<String, dynamic>)? _onSyncToServer;
  final Future<void> Function(
    ThemeStyle? stylePref,
    EventTheme? scheduled,
    bool soundsEnabled,
  )?
  _onSyncEventController;
  final Future<void> Function(ThemeMode mode)? _onSyncLegacyThemeMode;

  AppearanceController({
    bool persistPrefs = true,
    Future<void> Function(Map<String, dynamic>)? onSyncToServer,
    Future<void> Function(
      ThemeStyle? stylePref,
      EventTheme? scheduled,
      bool soundsEnabled,
    )?
    onSyncEventController,
    Future<void> Function(ThemeMode mode)? onSyncLegacyThemeMode,
  }) : _persistPrefs = persistPrefs,
       _onSyncToServer = onSyncToServer,
       _onSyncEventController = onSyncEventController,
       _onSyncLegacyThemeMode = onSyncLegacyThemeMode,
       super(const AppearanceState()) {
    if (_persistPrefs) {
      unawaited(_loadFromPrefs());
    }
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyAppearance);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && mounted) {
        state = AppearanceState.fromJson(decoded);
        await _onSyncLegacyThemeMode?.call(state.themeMode);
      }
    } catch (_) {}
  }

  Future<void> _saveLocalAndRemote({bool pushRemote = true}) async {
    if (_persistPrefs) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _prefsKeyAppearance,
          jsonEncode(state.toLocalJson()),
        );
      } catch (_) {}
    }
    if (pushRemote) {
      await _onSyncToServer?.call(state.toServerJson());
    }
  }

  /// Applies server-stored `users.preferences` after login or bootstrap so a
  /// fresh install restores Style, Mode, Motion, and Ride Buddy preferences.
  Future<void> applyServerPreferences(Map<String, dynamic> serverPrefs) async {
    if (!mounted || serverPrefs.isEmpty) return;
    final parsed = AppearanceState.fromJson(serverPrefs);
    state = state.copyWith(
      stylePreference: parsed.stylePreference,
      clearStylePreference: parsed.stylePreference == null,
      themeMode: parsed.themeMode,
      highContrast: parsed.highContrast,
      animationTier: parsed.animationTier,
      rideBuddyEnabled: parsed.rideBuddyEnabled,
      rideBuddyFrequency: parsed.rideBuddyFrequency,
      soundsEnabled: parsed.soundsEnabled,
      hapticsEnabled: parsed.hapticsEnabled,
      celebrationsEnabled: parsed.celebrationsEnabled,
      seenEventIds: parsed.seenEventIds.isNotEmpty
          ? parsed.seenEventIds
          : state.seenEventIds,
    );
    await _onSyncLegacyThemeMode?.call(state.themeMode);
    await _saveLocalAndRemote(pushRemote: false);
  }

  /// Handles scheduled event transitions (activation vs expiry back to Regular).
  Future<void> handleEventWindowChange(EventTheme? scheduledEvent) async {
    if (!mounted) return;
    final prevId = state.lastActiveEventId;
    if (scheduledEvent == null && prevId != null) {
      state = state.copyWith(
        clearLastActiveEventId: true,
        pendingEventEndedNotice: 'Event theme ended — switched back to Regular',
      );
      await _onSyncEventController?.call(
        state.stylePreference,
        null,
        state.soundsEnabled,
      );
      await _saveLocalAndRemote(pushRemote: false);
    } else if (scheduledEvent != null) {
      state = state.copyWith(lastActiveEventId: scheduledEvent.id);
      await _onSyncEventController?.call(
        state.stylePreference,
        scheduledEvent,
        state.soundsEnabled,
      );
      await _saveLocalAndRemote(pushRemote: false);
    }
  }

  Future<void> dismissEventEndedNotice() async {
    state = state.copyWith(clearPendingEventEndedNotice: true);
  }

  Future<void> markEventPromptSeen(String eventId) async {
    if (state.seenEventIds.contains(eventId)) return;
    state = state.copyWith(seenEventIds: [...state.seenEventIds, eventId]);
    await _saveLocalAndRemote();
  }

  Future<void> setStyle(ThemeStyle style, {EventTheme? scheduledEvent}) async {
    state = state.copyWith(stylePreference: style);
    await _onSyncEventController?.call(
      style,
      scheduledEvent,
      state.soundsEnabled,
    );
    await _saveLocalAndRemote();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _onSyncLegacyThemeMode?.call(mode);
    await _saveLocalAndRemote();
  }

  Future<void> setHighContrast(bool value) async {
    state = state.copyWith(highContrast: value);
    await _saveLocalAndRemote();
  }

  Future<void> setAnimationTier(AnimationTier tier) async {
    state = state.copyWith(animationTier: tier);
    await _saveLocalAndRemote();
  }

  Future<void> setRideBuddyEnabled(bool value) async {
    state = state.copyWith(rideBuddyEnabled: value);
    await _saveLocalAndRemote();
  }

  Future<void> setRideBuddyFrequency(RideBuddyFrequency frequency) async {
    state = state.copyWith(rideBuddyFrequency: frequency);
    await _saveLocalAndRemote();
  }

  Future<void> setSoundsEnabled(
    bool value, {
    EventTheme? scheduledEvent,
  }) async {
    state = state.copyWith(soundsEnabled: value);
    await _onSyncEventController?.call(
      state.stylePreference,
      scheduledEvent,
      value,
    );
    await _saveLocalAndRemote();
  }

  Future<void> setHapticsEnabled(bool value) async {
    state = state.copyWith(hapticsEnabled: value);
    await _saveLocalAndRemote();
  }

  Future<void> setCelebrationsEnabled(bool value) async {
    state = state.copyWith(celebrationsEnabled: value);
    await _saveLocalAndRemote();
  }

  Future<void> recordBigCelebrationDate(String istDate) async {
    state = state.copyWith(lastBigCelebrationIstDate: istDate);
    await _saveLocalAndRemote(pushRemote: false);
  }
}
