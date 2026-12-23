import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/app_motion.dart';
import 'package:rider_khata/design/appearance_controller.dart';

/// Seven curated message buckets used by [RideBuddyController].
enum RideBuddyMessageCategory {
  greeting,
  goalPace,
  streak,
  endDuty,
  fuelCare,
  milestone,
  roadSafety,
}

/// Flight phase of a single Ride Buddy cameo across the screen margins.
enum RideBuddyPhase { idle, flying }

/// Lightweight snapshot of current rider state used to pick non-nagging lines.
@immutable
class RideBuddyContext {
  final String? firstName;
  final int hourIst;
  final bool goalReached;
  final int ordersToday;
  final int streakDays;
  final bool dutyOpen;
  final bool isPostDutyVisit;

  const RideBuddyContext({
    this.firstName,
    this.hourIst = 14,
    this.goalReached = false,
    this.ordersToday = 0,
    this.streakDays = 0,
    this.dutyOpen = false,
    this.isPostDutyVisit = false,
  });
}

/// Tunable cadence and cooldown parameters (overridden in fast widget tests).
class RideBuddyConfig {
  final Duration initialSettleDelay;
  final Duration cadenceOften;
  final Duration cadenceSometimes;
  final Duration cadenceRarely;
  final Duration messageCooldown;
  final Duration tripDuration;
  final Duration pauseHoldExtension;
  final Duration scrollResumeCooldown;
  final DateTime Function() nowUtc;

  const RideBuddyConfig({
    this.initialSettleDelay = const Duration(milliseconds: 1200),
    this.cadenceOften = const Duration(seconds: 90),
    this.cadenceSometimes = const Duration(seconds: 150),
    this.cadenceRarely = const Duration(seconds: 240),
    this.messageCooldown = const Duration(minutes: 10),
    this.tripDuration = const Duration(milliseconds: 6200),
    this.pauseHoldExtension = const Duration(milliseconds: 2200),
    this.scrollResumeCooldown = const Duration(milliseconds: 900),
    DateTime Function()? nowUtc,
  }) : nowUtc = nowUtc ?? DateTime.now;

  Duration cadenceFor(RideBuddyFrequency frequency) {
    switch (frequency) {
      case RideBuddyFrequency.often:
        return cadenceOften;
      case RideBuddyFrequency.sometimes:
        return cadenceSometimes;
      case RideBuddyFrequency.rarely:
        return cadenceRarely;
    }
  }
}

/// Explicit auto-suppression flags evaluated before or during any cameo.
@immutable
class RideBuddySuppressionState {
  final bool disabledByPreference;
  final bool minimalAnimations;
  final bool reduceMotion;
  final bool keyboardOpen;
  final bool textFieldFocused;
  final bool modalOpen;
  final bool fastScrolling;
  final bool appBackgrounded;
  final bool batterySaver;
  final bool tabHidden;

  const RideBuddySuppressionState({
    this.disabledByPreference = false,
    this.minimalAnimations = false,
    this.reduceMotion = false,
    this.keyboardOpen = false,
    this.textFieldFocused = false,
    this.modalOpen = false,
    this.fastScrolling = false,
    this.appBackgrounded = false,
    this.batterySaver = false,
    this.tabHidden = false,
  });

  bool get isSuppressed =>
      disabledByPreference ||
      minimalAnimations ||
      reduceMotion ||
      keyboardOpen ||
      textFieldFocused ||
      modalOpen ||
      fastScrolling ||
      appBackgrounded ||
      batterySaver ||
      tabHidden;

  RideBuddySuppressionState copyWith({
    bool? disabledByPreference,
    bool? minimalAnimations,
    bool? reduceMotion,
    bool? keyboardOpen,
    bool? textFieldFocused,
    bool? modalOpen,
    bool? fastScrolling,
    bool? appBackgrounded,
    bool? batterySaver,
    bool? tabHidden,
  }) {
    return RideBuddySuppressionState(
      disabledByPreference: disabledByPreference ?? this.disabledByPreference,
      minimalAnimations: minimalAnimations ?? this.minimalAnimations,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      keyboardOpen: keyboardOpen ?? this.keyboardOpen,
      textFieldFocused: textFieldFocused ?? this.textFieldFocused,
      modalOpen: modalOpen ?? this.modalOpen,
      fastScrolling: fastScrolling ?? this.fastScrolling,
      appBackgrounded: appBackgrounded ?? this.appBackgrounded,
      batterySaver: batterySaver ?? this.batterySaver,
      tabHidden: tabHidden ?? this.tabHidden,
    );
  }
}

@immutable
class RideBuddyState {
  final RideBuddyPhase phase;
  final String message;
  final RideBuddyMessageCategory category;
  final int visitId;
  final int tapBurstCount;
  final bool isPostDutyVisit;
  final RideBuddySuppressionState suppression;

  const RideBuddyState({
    this.phase = RideBuddyPhase.idle,
    this.message = '',
    this.category = RideBuddyMessageCategory.greeting,
    this.visitId = 0,
    this.tapBurstCount = 0,
    this.isPostDutyVisit = false,
    this.suppression = const RideBuddySuppressionState(),
  });

  bool get isActive =>
      phase == RideBuddyPhase.flying && !suppression.isSuppressed;

  RideBuddyState copyWith({
    RideBuddyPhase? phase,
    String? message,
    RideBuddyMessageCategory? category,
    int? visitId,
    int? tapBurstCount,
    bool? isPostDutyVisit,
    RideBuddySuppressionState? suppression,
  }) {
    return RideBuddyState(
      phase: phase ?? this.phase,
      message: message ?? this.message,
      category: category ?? this.category,
      visitId: visitId ?? this.visitId,
      tapBurstCount: tapBurstCount ?? this.tapBurstCount,
      isPostDutyVisit: isPostDutyVisit ?? this.isPostDutyVisit,
      suppression: suppression ?? this.suppression,
    );
  }
}

/// Global overlay depth incremented by [RideBuddyRouteObserver] whenever a modal
/// sheet, dialog, or pushed route covers the shell.
final rkOverlayRouteCountProvider = StateProvider<int>((ref) => 0);

/// Optional battery-saver suppression signal (injectable in device/tests).
final batterySaverActiveProvider = StateProvider<bool>((ref) => false);

/// Injectable config for deterministic tests vs calm production timing.
final rideBuddyConfigProvider = Provider<RideBuddyConfig>(
  (ref) => const RideBuddyConfig(),
);

final rideBuddyProvider =
    StateNotifierProvider<RideBuddyController, RideBuddyState>((ref) {
      final config = ref.watch(rideBuddyConfigProvider);
      final controller = RideBuddyController(config: config);
      ref.listen<AppearanceState>(appearanceProvider, (_, next) {
        controller.updateAppearance(next);
      }, fireImmediately: true);
      ref.listen<int>(rkOverlayRouteCountProvider, (_, count) {
        controller.setSuppression(modalOpen: count > 0);
      }, fireImmediately: true);
      ref.listen<bool>(batterySaverActiveProvider, (_, saver) {
        controller.setSuppression(batterySaver: saver);
      }, fireImmediately: true);
      return controller;
    });

/// Picks context-aware rider-to-rider lines with 10-minute deduplication.
class RideBuddyMessagePicker {
  final Map<String, DateTime> _recentShown = <String, DateTime>{};
  final math.Random _rng;
  RideBuddyMessageCategory _lastCategory = RideBuddyMessageCategory.roadSafety;

  RideBuddyMessagePicker({math.Random? random})
    : _rng = random ?? math.Random();

  ({String text, RideBuddyMessageCategory category}) nextMessage({
    required RideBuddyContext context,
    required DateTime nowUtc,
    required Duration cooldown,
  }) {
    _recentShown.removeWhere(
      (_, seenAt) => nowUtc.difference(seenAt) >= cooldown,
    );

    final orderedCategories = _prioritizeCategories(context);
    for (final cat in orderedCategories) {
      if (cat == _lastCategory && orderedCategories.length > 1) continue;
      final picked = _pickUnseenFromCategory(cat, context, nowUtc);
      if (picked != null) {
        _lastCategory = cat;
        return (text: picked, category: cat);
      }
    }

    // Fallback pass without skipping _lastCategory before recycling.
    for (final cat in orderedCategories) {
      final picked = _pickUnseenFromCategory(cat, context, nowUtc);
      if (picked != null) {
        _lastCategory = cat;
        return (text: picked, category: cat);
      }
    }

    // If all 42+ lines were shown inside the 10-min window, reset oldest.
    _recentShown.clear();
    final fallbackCat = orderedCategories.first;
    final rawPool = _rawMessagesFor(fallbackCat);
    final raw = rawPool[_rng.nextInt(rawPool.length)];
    _recentShown[raw] = nowUtc;
    _lastCategory = fallbackCat;
    return (
      text: _formatMessage(raw, context.firstName),
      category: fallbackCat,
    );
  }

  List<RideBuddyMessageCategory> _prioritizeCategories(RideBuddyContext ctx) {
    final cats = <RideBuddyMessageCategory>[];
    if (ctx.isPostDutyVisit) {
      cats.add(RideBuddyMessageCategory.endDuty);
      cats.add(RideBuddyMessageCategory.milestone);
    } else if (ctx.goalReached) {
      cats.add(RideBuddyMessageCategory.milestone);
      cats.add(RideBuddyMessageCategory.greeting);
    } else if (ctx.dutyOpen && ctx.hourIst >= 20) {
      cats.add(RideBuddyMessageCategory.endDuty);
      cats.add(RideBuddyMessageCategory.roadSafety);
    } else {
      cats.add(RideBuddyMessageCategory.greeting);
      cats.add(RideBuddyMessageCategory.goalPace);
    }
    if (ctx.streakDays >= 2) {
      cats.add(RideBuddyMessageCategory.streak);
    }
    for (final cat in RideBuddyMessageCategory.values) {
      if (!cats.contains(cat)) cats.add(cat);
    }
    return cats;
  }

  String? _pickUnseenFromCategory(
    RideBuddyMessageCategory cat,
    RideBuddyContext ctx,
    DateTime nowUtc,
  ) {
    final rawList = _rawMessagesFor(cat);
    final unseen = rawList
        .where((raw) => !_recentShown.containsKey(raw))
        .toList();
    if (unseen.isEmpty) return null;
    final chosen = unseen[_rng.nextInt(unseen.length)];
    _recentShown[chosen] = nowUtc;
    return _formatMessage(chosen, ctx.firstName);
  }

  List<String> _rawMessagesFor(RideBuddyMessageCategory cat) {
    switch (cat) {
      case RideBuddyMessageCategory.greeting:
        return AppStrings.buddyGreetingMessages;
      case RideBuddyMessageCategory.goalPace:
        return AppStrings.buddyGoalPaceMessages;
      case RideBuddyMessageCategory.streak:
        return AppStrings.buddyStreakMessages;
      case RideBuddyMessageCategory.endDuty:
        return AppStrings.buddyEndDutyMessages;
      case RideBuddyMessageCategory.fuelCare:
        return AppStrings.buddyFuelCareMessages;
      case RideBuddyMessageCategory.milestone:
        return AppStrings.buddyMilestoneMessages;
      case RideBuddyMessageCategory.roadSafety:
        return AppStrings.buddyRoadSafetyMessages;
    }
  }

  String _formatMessage(String raw, String? firstName) {
    final clean = firstName?.trim() ?? '';
    final replacement = clean.isEmpty ? 'rider' : clean;
    return raw.replaceAll('{name}', replacement);
  }

  @visibleForTesting
  int get cachedCooldownCount => _recentShown.length;
}

/// Manages Ride Buddy cadence, suppression signals, post-duty visits, and taps.
class RideBuddyController extends StateNotifier<RideBuddyState> {
  final RideBuddyConfig config;
  final RideBuddyMessagePicker picker;

  AppearanceState _appearance = const AppearanceState();
  RideBuddyContext _context = const RideBuddyContext();
  int _activeTab = 0;
  bool _initialSettled = false;
  Timer? _idleTimer;
  Timer? _scrollDebounceTimer;
  Timer? _postDutyClearTimer;

  RideBuddyController({required this.config, RideBuddyMessagePicker? picker})
    : picker = picker ?? RideBuddyMessagePicker(),
      super(const RideBuddyState());

  void updateAppearance(AppearanceState appearance) {
    _appearance = appearance;
    setSuppression(
      disabledByPreference: !appearance.rideBuddyEnabled,
      minimalAnimations: appearance.animationTier == AnimationTier.minimal,
    );
  }

  void updateRiderContext(RideBuddyContext ctx) {
    _context = RideBuddyContext(
      firstName: ctx.firstName,
      hourIst: ctx.hourIst,
      goalReached: ctx.goalReached,
      ordersToday: ctx.ordersToday,
      streakDays: ctx.streakDays,
      dutyOpen: ctx.dutyOpen,
      isPostDutyVisit: state.isPostDutyVisit,
    );
  }

  void setActiveTab(int tabIndex) {
    _activeTab = tabIndex;
    final allowTab = tabIndex == 0 || (tabIndex == 1 && state.isPostDutyVisit);
    setSuppression(tabHidden: !allowTab);
  }

  /// Called when initial Home data finishes settling so the buddy greets once.
  void scheduleInitialAppearance() {
    if (_initialSettled) return;
    _initialSettled = true;
    _idleTimer?.cancel();
    if (state.suppression.isSuppressed) return;
    _idleTimer = Timer(config.initialSettleDelay, startVisit);
  }

  /// Called right after `End Duty` finishes so buddy cheers on Earnings/Home.
  void triggerPostDutyVisit() {
    _postDutyClearTimer?.cancel();
    state = state.copyWith(isPostDutyVisit: true);
    final allowTab = _activeTab == 0 || _activeTab == 1;
    setSuppression(tabHidden: !allowTab);
    if (!state.suppression.isSuppressed) {
      startVisit(postDuty: true);
    }
    _postDutyClearTimer = Timer(
      config.tripDuration + const Duration(seconds: 4),
      () {
        if (!mounted) return;
        state = state.copyWith(isPostDutyVisit: false);
        setActiveTab(_activeTab);
      },
    );
  }

  void notifyFastScroll() {
    setSuppression(fastScrolling: true);
    _scrollDebounceTimer?.cancel();
    _scrollDebounceTimer = Timer(config.scrollResumeCooldown, () {
      if (!mounted) return;
      setSuppression(fastScrolling: false);
    });
  }

  void setSuppression({
    bool? disabledByPreference,
    bool? minimalAnimations,
    bool? reduceMotion,
    bool? keyboardOpen,
    bool? textFieldFocused,
    bool? modalOpen,
    bool? fastScrolling,
    bool? appBackgrounded,
    bool? batterySaver,
    bool? tabHidden,
  }) {
    final nextSuppression = state.suppression.copyWith(
      disabledByPreference: disabledByPreference,
      minimalAnimations: minimalAnimations,
      reduceMotion: reduceMotion,
      keyboardOpen: keyboardOpen,
      textFieldFocused: textFieldFocused,
      modalOpen: modalOpen,
      fastScrolling: fastScrolling,
      appBackgrounded: appBackgrounded,
      batterySaver: batterySaver,
      tabHidden: tabHidden,
    );

    final wasSuppressed = state.suppression.isSuppressed;
    final nowSuppressed = nextSuppression.isSuppressed;

    if (nowSuppressed) {
      _idleTimer?.cancel();
      state = state.copyWith(
        phase: RideBuddyPhase.idle,
        suppression: nextSuppression,
      );
      return;
    }

    state = state.copyWith(suppression: nextSuppression);
    if (wasSuppressed && _initialSettled && _idleTimer == null) {
      _scheduleNextIdleVisit();
    } else if (_initialSettled &&
        state.phase == RideBuddyPhase.idle &&
        !(_idleTimer?.isActive ?? false)) {
      _scheduleNextIdleVisit();
    }
  }

  void startVisit({bool postDuty = false}) {
    if (!mounted || state.suppression.isSuppressed) return;
    _idleTimer?.cancel();

    final msg = picker.nextMessage(
      context: RideBuddyContext(
        firstName: _context.firstName,
        hourIst: _context.hourIst,
        goalReached: _context.goalReached,
        ordersToday: _context.ordersToday,
        streakDays: _context.streakDays,
        dutyOpen: _context.dutyOpen,
        isPostDutyVisit: postDuty || state.isPostDutyVisit,
      ),
      nowUtc: config.nowUtc(),
      cooldown: config.messageCooldown,
    );

    state = state.copyWith(
      phase: RideBuddyPhase.flying,
      message: msg.text,
      category: msg.category,
      visitId: state.visitId + 1,
      isPostDutyVisit: postDuty || state.isPostDutyVisit,
    );
  }

  /// Cycles to a fresh curated note when the rider taps the passing bike.
  void handleBuddyTap() {
    if (state.phase != RideBuddyPhase.flying ||
        state.suppression.isSuppressed) {
      return;
    }
    final msg = picker.nextMessage(
      context: _context,
      nowUtc: config.nowUtc(),
      cooldown: config.messageCooldown,
    );
    state = state.copyWith(
      message: msg.text,
      category: msg.category,
      tapBurstCount: state.tapBurstCount + 1,
    );
  }

  void finishVisit() {
    if (!mounted) return;
    state = state.copyWith(phase: RideBuddyPhase.idle, isPostDutyVisit: false);
    setActiveTab(_activeTab);
    if (!state.suppression.isSuppressed) {
      _scheduleNextIdleVisit();
    }
  }

  void _scheduleNextIdleVisit() {
    _idleTimer?.cancel();
    if (state.suppression.isSuppressed) return;
    final wait = config.cadenceFor(_appearance.rideBuddyFrequency);
    _idleTimer = Timer(wait, () {
      if (!mounted) return;
      startVisit();
    });
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _scrollDebounceTimer?.cancel();
    _postDutyClearTimer?.cancel();
    super.dispose();
  }
}
