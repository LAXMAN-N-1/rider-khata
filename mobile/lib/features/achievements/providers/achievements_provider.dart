import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/features/achievements/data/achievements_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

final achievementsListProvider = FutureProvider<List<AchievementItem>>((
  ref,
) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const [];
  }
  return ref.read(achievementsRepositoryProvider).listAll();
});

@immutable
class CelebrationQueueState {
  final AchievementItem? active;
  final List<AchievementItem> queued;
  final bool loading;

  const CelebrationQueueState({
    this.active,
    this.queued = const [],
    this.loading = false,
  });

  CelebrationQueueState copyWith({
    AchievementItem? active,
    bool clearActive = false,
    List<AchievementItem>? queued,
    bool? loading,
  }) {
    return CelebrationQueueState(
      active: clearActive ? null : (active ?? this.active),
      queued: queued ?? this.queued,
      loading: loading ?? this.loading,
    );
  }
}

/// Manages pending milestone celebrations with fair pacing:
/// - Maximum 1 `big` celebration per IST day; overflow stays queued.
/// - Zero popups when the user disables `Celebrations` in Profile > Achievements.
class CelebrationQueueController extends StateNotifier<CelebrationQueueState> {
  final AchievementsRepository _repo;
  final Ref _ref;
  final String Function() _todayIst;
  final Set<String> _handledIds = <String>{};

  CelebrationQueueController(
    this._repo,
    this._ref, {
    String Function()? todayIstFn,
  }) : _todayIst = todayIstFn ?? IstDateHelper.todayIstString,
       super(const CelebrationQueueState()) {
    _ref.listen<AppearanceState>(appearanceProvider, (prev, next) {
      if (prev?.celebrationsEnabled == true && !next.celebrationsEnabled) {
        clearAll();
      }
    });
  }

  Future<void> pollPending() async {
    final appearance = _ref.read(appearanceProvider);
    if (!appearance.celebrationsEnabled) return;
    if (state.loading) return;

    state = state.copyWith(loading: true);
    try {
      final pending = await _repo.listPending();
      if (!mounted) return;
      enqueueItems(pending);
    } catch (_) {
      // Non-blocking: offline or cold server will re-poll on next ledger refresh.
    } finally {
      if (mounted) {
        state = state.copyWith(loading: false);
      }
    }
  }

  void enqueueItems(List<AchievementItem> items) {
    final appearance = _ref.read(appearanceProvider);
    if (!appearance.celebrationsEnabled) return;

    final pendingAdditions = <AchievementItem>[];
    for (final item in items) {
      final id = item.id;
      if (id == null || _handledIds.contains(id)) continue;
      if (state.active?.id == id) continue;
      if (state.queued.any((q) => q.id == id)) continue;
      pendingAdditions.add(item);
    }
    if (pendingAdditions.isEmpty) return;

    final combined = [...state.queued, ...pendingAdditions];
    state = state.copyWith(queued: combined);
    _promoteNextIfIdle();
  }

  void _promoteNextIfIdle() {
    if (state.active != null) return;
    final appearance = _ref.read(appearanceProvider);
    if (!appearance.celebrationsEnabled) return;

    final today = _todayIst();
    final bigUsedToday = appearance.lastBigCelebrationIstDate == today;

    int chosenIndex = -1;
    for (var i = 0; i < state.queued.length; i++) {
      final candidate = state.queued[i];
      if (candidate.tier == AchievementTier.big && bigUsedToday) {
        continue;
      }
      chosenIndex = i;
      break;
    }

    if (chosenIndex < 0) return;

    final chosen = state.queued[chosenIndex];
    final remaining = [...state.queued]..removeAt(chosenIndex);
    state = state.copyWith(active: chosen, queued: remaining);
  }

  Future<void> dismissActive({bool markServerSeen = true}) async {
    final current = state.active;
    if (current == null) return;

    final id = current.id;
    if (id != null) {
      _handledIds.add(id);
    }
    if (current.tier == AchievementTier.big) {
      await _ref
          .read(appearanceProvider.notifier)
          .recordBigCelebrationDate(_todayIst());
    }

    state = state.copyWith(clearActive: true);

    if (markServerSeen && id != null) {
      try {
        await _repo.markSeen(id);
        _ref.invalidate(achievementsListProvider);
      } catch (_) {
        // Safe to ignore if offline; id remains suppressed this session.
      }
    }

    _promoteNextIfIdle();
  }

  void clearAll() {
    state = const CelebrationQueueState();
  }
}

final celebrationQueueProvider =
    StateNotifierProvider<CelebrationQueueController, CelebrationQueueState>((
      ref,
    ) {
      final repo = ref.read(achievementsRepositoryProvider);
      return CelebrationQueueController(repo, ref);
    });
