import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/events/christmas/festive_celebration_overlay.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';
import 'package:rider_khata/features/targets/ui/road_goal_track.dart';
import 'package:rider_khata/features/targets/ui/smart_set_aside_sheet.dart';

const _uuid = Uuid();

const List<TargetTypeOut> _fallbackTargetTypes = [
  TargetTypeOut(slug: 'loan', name: 'Loan'),
  TargetTypeOut(slug: 'emi', name: 'EMI'),
  TargetTypeOut(slug: 'savings', name: 'Savings'),
  TargetTypeOut(slug: 'other', name: 'Other'),
];

/// Open Target create/edit modal from Targets tab or AppShell extended FAB.
Future<void> showTargetFormSheet(
  BuildContext context,
  WidgetRef ref,
  TargetOut? existing,
) async {
  final config = ref.read(authProvider).config;
  final targetTypes = (config != null && config.targetTypes.isNotEmpty)
      ? config.targetTypes
      : _fallbackTargetTypes;
  await showRkSheet<void>(
    context: context,
    builder: (ctx) =>
        _TargetFormSheet(existing: existing, targetTypes: targetTypes),
  );
}

class TargetsScreen extends ConsumerStatefulWidget {
  const TargetsScreen({super.key});

  @override
  ConsumerState<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends ConsumerState<TargetsScreen> {
  final Set<String> _expandedIds = <String>{};

  void _toggleExpanded(String id) {
    setState(() {
      if (_expandedIds.contains(id)) {
        _expandedIds.remove(id);
      } else {
        _expandedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.rkType;
    final s = context.rkSpacing;

    final targetsAsync = ref.watch(targetsListProvider);
    final auth = ref.watch(authProvider);
    final config = auth.config;
    final targetTypes = (config != null && config.targetTypes.isNotEmpty)
        ? config.targetTypes
        : _fallbackTargetTypes;
    final dailyGoalPaise = auth.user?.dailyGoalPaise ?? 100000;

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.navTargets, style: t.title)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            refreshAllLedgerData(ref);
            await ref.read(targetsListProvider.future);
          },
          child: targetsAsync.when(
            loading: () => ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                RkSkeletonCard(),
                SizedBox(height: 10),
                RkSkeletonCard(),
                SizedBox(height: 10),
                RkSkeletonCard(),
              ],
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: RkEmptyState(
                icon: AppIcons.alert,
                title: 'Could not load targets',
                message: err.toString(),
                actionLabel: AppStrings.retry,
                onAction: () => refreshAllLedgerData(ref),
                isError: true,
              ),
            ),
            data: (targets) {
              if (targets.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    RkEmptyState(
                      icon: AppIcons.targets,
                      title: 'No targets yet',
                      message:
                          'Track a bike loan, EMI, or emergency savings and set money aside after your shifts.',
                      actionLabel: AppStrings.addTarget,
                      onAction: () =>
                          _showTargetFormSheet(context, null, targetTypes),
                    ),
                  ],
                );
              }

              final active =
                  targets.where((item) => item.status == 'active').toList()
                    ..sort((a, b) {
                      if (a.isPaused != b.isPaused) return a.isPaused ? 1 : -1;
                      if (a.priority != b.priority) {
                        return a.priority.compareTo(b.priority);
                      }
                      final ad = a.effectiveDueDate;
                      final bd = b.effectiveDueDate;
                      if (ad == null && bd == null) return 0;
                      if (ad == null) return 1;
                      if (bd == null) return -1;
                      return ad.compareTo(bd);
                    });
              final completed = targets
                  .where((item) => item.status == 'completed')
                  .toList();

              final unpausedActive = active.where((t) => !t.isPaused).toList();
              final totalDailyNeeded = unpausedActive.fold<int>(
                0,
                (sum, item) => sum + (item.dailyNeededPaise ?? 0),
              );
              final totalRemainingPaise = unpausedActive.fold<int>(
                0,
                (sum, item) => sum + item.remainingPaise,
              );
              final tightest = unpausedActive
                  .where((item) => item.effectiveDueDate != null)
                  .firstOrNull;

              return ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  s.scrollBottomClearance,
                ),
                children: [
                  _CalmOverviewStrip(
                    activeCount: unpausedActive.length,
                    totalRemainingPaise: totalRemainingPaise,
                    totalDailyNeededPaise: totalDailyNeeded,
                    dailyGoalPaise: dailyGoalPaise,
                    hasOverdue: unpausedActive.any(
                      (i) => i.paceStatus == 'over',
                    ),
                    hasTightTarget: unpausedActive.any(
                      (i) => i.paceStatus == 'tight' || i.paceStatus == 'over',
                    ),
                    onAdjustDeadline: tightest == null
                        ? null
                        : () => _adjustDeadlineForTarget(tightest),
                    onSplitPlan: unpausedActive.isEmpty
                        ? null
                        : () => showSmartSetAsideSheet(
                            context,
                            suggestedAmountPaise: totalDailyNeeded > 0
                                ? totalDailyNeeded
                                : 30000,
                          ),
                  ),
                  const SizedBox(height: 12),
                  ...active.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final item = entry.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TargetCard(
                        target: item,
                        typeLabel: _labelForType(item.type, targetTypes),
                        expanded: _expandedIds.contains(item.id),
                        canMoveUp: idx > 0 && !item.isPaused,
                        canMoveDown: idx < unpausedActive.length - 1,
                        onToggleExpand: () => _toggleExpanded(item.id),
                        onSetAside: item.isPaused
                            ? null
                            : () => _showSetAsideDialog(context, item),
                        onEdit: () =>
                            _showTargetFormSheet(context, item, targetTypes),
                        onTogglePause: () => _togglePause(item),
                        onMarkPaid: () => _markPaid(item),
                        onMoveUp: () =>
                            _swapPriority(unpausedActive, idx, idx - 1),
                        onMoveDown: () =>
                            _swapPriority(unpausedActive, idx, idx + 1),
                      ),
                    );
                  }),
                  if (completed.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _CompletedHeaderCard(count: completed.length),
                    const SizedBox(height: 10),
                    ...completed.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TargetCard(
                          target: item,
                          typeLabel: _labelForType(item.type, targetTypes),
                          expanded: _expandedIds.contains(item.id),
                          canMoveUp: false,
                          canMoveDown: false,
                          onToggleExpand: () => _toggleExpanded(item.id),
                          onSetAside: null,
                          onEdit: () =>
                              _showTargetFormSheet(context, item, targetTypes),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _labelForType(String slug, List<TargetTypeOut> types) {
    return types.where((t) => t.slug == slug).firstOrNull?.name ??
        slug.toUpperCase();
  }

  Future<void> _adjustDeadlineForTarget(TargetOut target) async {
    final now = IstDateHelper.nowIst();
    final initial =
        DateTime.tryParse(target.effectiveDueDate ?? '') ??
        now.add(const Duration(days: 14));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now)
          ? now.add(const Duration(days: 7))
          : initial,
      firstDate: now,
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (picked == null || !mounted) return;
    final dateStr = IstDateHelper.formatYyyyMmDd(picked);
    await ref
        .read(targetsRepositoryProvider)
        .updateTarget(
          target.id,
          TargetUpdate(
            deadline: dateStr,
            nextDueDate: target.isRecurringMonthly ? dateStr : null,
          ),
        );
    refreshAllLedgerData(ref);
  }

  Future<void> _togglePause(TargetOut target) async {
    final repo = ref.read(targetsRepositoryProvider);
    if (target.isPaused) {
      await repo.resumeTarget(target.id);
    } else {
      await repo.pauseTarget(target.id);
    }
    refreshAllLedgerData(ref);
  }

  Future<void> _markPaid(TargetOut target) async {
    await ref.read(targetsRepositoryProvider).markTargetPaid(target.id);
    refreshAllLedgerData(ref);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          target.isRecurringMonthly
              ? '${target.name} marked paid — next cycle scheduled'
              : AppStrings.targetCompletedCelebration,
        ),
      ),
    );
  }

  Future<void> _swapPriority(List<TargetOut> list, int a, int b) async {
    if (a < 0 || b < 0 || a >= list.length || b >= list.length) return;
    final ids = list.map((e) => e.id).toList();
    final tmp = ids[a];
    ids[a] = ids[b];
    ids[b] = tmp;
    await ref.read(targetsRepositoryProvider).reorderTargets(ids);
    refreshAllLedgerData(ref);
  }

  Future<void> _showSetAsideDialog(
    BuildContext context,
    TargetOut target,
  ) async {
    final completed = await showDialog<bool>(
      context: context,
      builder: (_) => _SetAsideDialog(target: target),
    );
    if (completed != null) {
      refreshAllLedgerData(ref);
      final activeEvent = context.mounted
          ? ProviderScope.containerOf(context).read(effectiveStyleEventProvider)
          : null;
      if (completed == true &&
          context.mounted &&
          activeEvent != null &&
          activeEvent.hasEffect(EventEffect.themedComponents)) {
        await showTargetGiftUnwrapDialog(
          context,
          targetName: target.name,
          fontFamily: activeEvent.displayFontFamily,
        );
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              completed
                  ? AppStrings.targetCompletedCelebration
                  : 'Money set aside!',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showTargetFormSheet(
    BuildContext context,
    TargetOut? existing,
    List<TargetTypeOut> targetTypes,
  ) async {
    await showRkSheet<void>(
      context: context,
      builder: (ctx) =>
          _TargetFormSheet(existing: existing, targetTypes: targetTypes),
    );
  }
}

class _CalmOverviewStrip extends StatelessWidget {
  final int activeCount;
  final int totalRemainingPaise;
  final int totalDailyNeededPaise;
  final int dailyGoalPaise;
  final bool hasOverdue;
  final bool hasTightTarget;
  final VoidCallback? onAdjustDeadline;
  final VoidCallback? onSplitPlan;

  const _CalmOverviewStrip({
    required this.activeCount,
    required this.totalRemainingPaise,
    required this.totalDailyNeededPaise,
    required this.dailyGoalPaise,
    required this.hasOverdue,
    required this.hasTightTarget,
    this.onAdjustDeadline,
    this.onSplitPlan,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    late final String statusLabel;
    late final RkBadgeTone statusTone;
    if (hasOverdue ||
        (dailyGoalPaise > 0 && totalDailyNeededPaise > dailyGoalPaise)) {
      statusLabel = 'Over';
      statusTone = RkBadgeTone.danger;
    } else if (hasTightTarget ||
        (dailyGoalPaise > 0 && totalDailyNeededPaise > dailyGoalPaise * 0.45)) {
      statusLabel = 'Tight';
      statusTone = RkBadgeTone.warning;
    } else {
      statusLabel = 'On track';
      statusTone = RkBadgeTone.income;
    }

    return RkCard(
      raised: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.badgeBackground(c.violet),
                  borderRadius: r.smRadius,
                ),
                alignment: Alignment.center,
                child: Icon(AppIcons.savings, size: 20, color: c.violet),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Remaining across $activeCount active',
                      style: t.caption,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      MoneyFormatter.formatInr(totalRemainingPaise),
                      style: t.tabularMetric.copyWith(fontSize: 18),
                    ),
                  ],
                ),
              ),
              RkBadge(label: statusLabel, tone: statusTone),
            ],
          ),
          if (totalDailyNeededPaise > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Combined pace: ${MoneyFormatter.formatInr(totalDailyNeededPaise)}/day',
              style: t.label.copyWith(color: c.textMuted),
            ),
          ],
          if (onAdjustDeadline != null || onSplitPlan != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if ((statusTone == RkBadgeTone.warning ||
                        statusTone == RkBadgeTone.danger) &&
                    onAdjustDeadline != null)
                  RkButton(
                    label: 'Adjust deadline',
                    icon: AppIcons.calendar,
                    variant: RkButtonVariant.outline,
                    compact: true,
                    fullWidth: false,
                    onPressed: onAdjustDeadline,
                  ),
                if (onSplitPlan != null)
                  RkButton(
                    label: 'Split the plan',
                    icon: AppIcons.magic,
                    variant: RkButtonVariant.calm,
                    compact: true,
                    fullWidth: false,
                    onPressed: onSplitPlan,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CompletedHeaderCard extends StatelessWidget {
  final int count;
  const _CompletedHeaderCard({required this.count});

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    return RkCard(
      borderColor: c.incomeInk,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(AppIcons.trophy, color: c.incomeInk, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${AppStrings.completedTargets} ($count)',
              style: t.subtitle.copyWith(color: c.incomeInk),
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetCard extends ConsumerWidget {
  final TargetOut target;
  final String typeLabel;
  final bool expanded;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onToggleExpand;
  final VoidCallback? onSetAside;
  final VoidCallback onEdit;
  final VoidCallback? onTogglePause;
  final VoidCallback? onMarkPaid;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  const _TargetCard({
    required this.target,
    required this.typeLabel,
    required this.expanded,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onToggleExpand,
    required this.onSetAside,
    required this.onEdit,
    this.onTogglePause,
    this.onMarkPaid,
    this.onMoveUp,
    this.onMoveDown,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rkColors;
    final t = context.rkType;

    final pct = (double.tryParse(target.progressPercent) ?? 0).clamp(
      0.0,
      100.0,
    );
    final isCompleted = target.status == 'completed';
    final accent = isCompleted
        ? c.incomeInk
        : (target.isPaused ? c.textMuted : c.flame);
    final useCandyCane =
        ref
            .watch(effectiveStyleEventProvider)
            ?.hasEffect(EventEffect.themedComponents) ==
        true;

    return RkCard(
      onTap: onToggleExpand,
      borderColor: target.isPaused ? c.outline : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                AppIcons.forAchievement(target.iconKey),
                size: 18,
                color: target.isPaused ? c.textMuted : c.violet,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(target.name, style: t.subtitle)),
              _PaceBadge(target: target),
              const SizedBox(width: 6),
              Icon(
                expanded ? AppIcons.arrowUp : AppIcons.arrowDown,
                size: 16,
                color: c.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${MoneyFormatter.formatInr(target.paidPaise)} of ${MoneyFormatter.formatInr(target.totalAmountPaise)}',
                  style: t.tabularMetric.copyWith(fontSize: 17),
                ),
              ),
              if (target.isRecurringMonthly)
                RkBadge(
                  label:
                      'Monthly${target.recurrenceDay != null ? ' • ${target.recurrenceDay}th' : ''}',
                  tone: RkBadgeTone.violet,
                  icon: AppIcons.repeat,
                )
              else
                RkBadge(label: typeLabel),
            ],
          ),
          const SizedBox(height: 10),
          if (useCandyCane)
            CandyCaneProgressBar(value: pct / 100.0, height: 10)
          else
            RoadGoalTrack(
              progressPercent: pct,
              accentColor: accent,
              paused: target.isPaused,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '${pct.toStringAsFixed(0)}% done',
                style: t.label.copyWith(color: accent),
              ),
              Text(
                'Remaining: ${MoneyFormatter.formatInr(target.remainingPaise)}',
                style: t.caption.copyWith(color: c.textPrimary),
              ),
              if (target.dailyNeededPaise != null &&
                  !isCompleted &&
                  !target.isPaused)
                Text(
                  'Need ${MoneyFormatter.formatInr(target.dailyNeededPaise!)}/day',
                  style: t.label.copyWith(color: c.textPrimary),
                ),
            ],
          ),
          if (expanded) ...[
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 6),
            if (target.effectiveDueDate != null ||
                target.estimatedFinishDate != null)
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (target.effectiveDueDate != null)
                    Text(
                      target.isRecurringMonthly
                          ? 'Next due: ${IstDateHelper.formatFriendlyDate(target.effectiveDueDate!)}'
                          : 'Deadline: ${IstDateHelper.formatFriendlyDate(target.effectiveDueDate!)}',
                      style: t.caption,
                    ),
                  if (target.estimatedFinishDate != null)
                    Text(
                      'Est. finish: ${IstDateHelper.formatFriendlyDate(target.estimatedFinishDate!)}',
                      style: t.caption,
                    ),
                ],
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (target.isRecurringMonthly &&
                    !isCompleted &&
                    onMarkPaid != null)
                  RkButton(
                    label: 'Mark paid',
                    icon: AppIcons.check,
                    variant: RkButtonVariant.calm,
                    compact: true,
                    fullWidth: false,
                    onPressed: onMarkPaid,
                  ),
                if (!isCompleted && onTogglePause != null)
                  RkButton(
                    label: target.isPaused ? 'Resume' : 'Pause',
                    variant: RkButtonVariant.outline,
                    compact: true,
                    fullWidth: false,
                    onPressed: onTogglePause,
                  ),
                if (canMoveUp && onMoveUp != null)
                  RkButton(
                    label: 'Move up',
                    icon: AppIcons.arrowUp,
                    variant: RkButtonVariant.ghost,
                    compact: true,
                    fullWidth: false,
                    onPressed: onMoveUp,
                  ),
                if (canMoveDown && onMoveDown != null)
                  RkButton(
                    label: 'Move down',
                    icon: AppIcons.arrowDown,
                    variant: RkButtonVariant.ghost,
                    compact: true,
                    fullWidth: false,
                    onPressed: onMoveDown,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _TargetContributionsHistory(target: target),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (onSetAside != null) ...[
                Expanded(
                  child: RkButton(
                    label: AppStrings.setAsideMoney,
                    icon: AppIcons.savings,
                    compact: true,
                    onPressed: onSetAside,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              RkButton(
                label: AppStrings.edit,
                icon: AppIcons.edit,
                variant: RkButtonVariant.outline,
                compact: true,
                fullWidth: false,
                onPressed: onEdit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TargetContributionsHistory extends ConsumerWidget {
  final TargetOut target;
  const _TargetContributionsHistory({required this.target});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rkColors;
    final t = context.rkType;

    return FutureBuilder<List<ContributionOut>>(
      future: ref.read(targetsRepositoryProvider).listContributions(target.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator(minHeight: 3);
        }
        final rows = snapshot.data ?? const <ContributionOut>[];
        if (rows.isEmpty) {
          return Text('No money set aside yet.', style: t.caption);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('History (${rows.length})', style: t.label),
            const SizedBox(height: 6),
            ...rows.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: RkListTile(
                  title: 'Set aside',
                  subtitle: IstDateHelper.formatFriendlyDate(
                    item.contributionDate,
                  ),
                  amountText: '+${MoneyFormatter.formatInr(item.amountPaise)}',
                  amountColor: c.incomeInk,
                  icon: AppIcons.savings,
                  iconColor: c.incomeInk,
                  onEdit: () => _editContribution(context, ref, item),
                  onDelete: () async {
                    final repo = ref.read(targetsRepositoryProvider);
                    await repo.deleteContribution(target.id, item.id);
                    refreshAllLedgerData(ref);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Contribution removed'),
                        action: SnackBarAction(
                          label: AppStrings.undo,
                          onPressed: () async {
                            await repo.addContribution(
                              target.id,
                              ContributionCreate(
                                amountPaise: item.amountPaise,
                                contributionDate: item.contributionDate,
                                incomeEntryId: item.incomeEntryId,
                              ),
                            );
                            refreshAllLedgerData(ref);
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editContribution(
    BuildContext context,
    WidgetRef ref,
    ContributionOut item,
  ) async {
    final ctrl = TextEditingController(
      text: (item.amountPaise ~/ 100).toString(),
    );
    final updatedPaise = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit set-aside'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Amount (${MoneyFormatter.currencySymbol})',
            prefixText: '${MoneyFormatter.currencySymbol} ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              final p = MoneyFormatter.parsePaise(ctrl.text);
              if (p > 0) Navigator.of(ctx).pop(p);
            },
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updatedPaise == null || !context.mounted) return;
    await ref
        .read(targetsRepositoryProvider)
        .updateContribution(target.id, item.id, amountPaise: updatedPaise);
    refreshAllLedgerData(ref);
  }
}

class _TargetFormSheet extends ConsumerStatefulWidget {
  final TargetOut? existing;
  final List<TargetTypeOut> targetTypes;

  const _TargetFormSheet({required this.existing, required this.targetTypes});

  @override
  ConsumerState<_TargetFormSheet> createState() => _TargetFormSheetState();
}

class _TargetFormSheetState extends ConsumerState<_TargetFormSheet> {
  final _nameCtrl = TextEditingController();
  final _totalCtrl = TextEditingController();
  late String _type;
  late String _iconKey;
  late bool _isMonthly;
  late int _recurrenceDay;
  DateTime? _deadline;
  bool _submitting = false;
  String? _errorText;
  List<ContributionOut>? _contributions;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.targetTypes.first.slug;
    _iconKey = e?.iconKey ?? 'flag';
    _isMonthly = e?.isRecurringMonthly ?? false;
    _recurrenceDay = e?.recurrenceDay ?? 5;
    if (e != null) {
      _nameCtrl.text = e.name;
      _totalCtrl.text = e.totalAmountPaise % 100 == 0
          ? '${e.totalAmountPaise ~/ 100}'
          : MoneyFormatter.paiseToApiString(e.totalAmountPaise);
      if (e.effectiveDueDate != null) {
        _deadline = DateTime.tryParse(e.effectiveDueDate!);
      }
      _loadContributions(e.id);
    }
  }

  Future<void> _loadContributions(String targetId) async {
    try {
      final list = await ref
          .read(targetsRepositoryProvider)
          .listContributions(targetId);
      if (mounted) setState(() => _contributions = list);
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _totalCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final totalPaise = MoneyFormatter.parsePaise(_totalCtrl.text);
    final minPaise =
        ref.read(authProvider).config?.limits.targetMinPaise ?? 100;
    final maxPaise =
        ref.read(authProvider).config?.limits.targetMaxPaise ?? 500000000;

    if (name.isEmpty) {
      setState(() => _errorText = 'Enter a target name');
      return;
    }
    if (totalPaise < minPaise || totalPaise > maxPaise) {
      setState(
        () => _errorText =
            'Amount must be ${MoneyFormatter.formatInr(minPaise)} to ${MoneyFormatter.formatInr(maxPaise)}',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final repo = ref.read(targetsRepositoryProvider);
    final deadlineStr = _deadline == null
        ? null
        : IstDateHelper.formatYyyyMmDd(_deadline!);
    final rec = _isMonthly ? 'monthly' : 'none';

    try {
      if (widget.existing == null) {
        await repo.createTarget(
          TargetCreate(
            name: name,
            type: _type,
            totalAmountPaise: totalPaise,
            deadline: deadlineStr,
            iconKey: _iconKey,
            recurrence: rec,
            recurrenceDay: _isMonthly ? _recurrenceDay : null,
          ),
        );
      } else {
        await repo.updateTarget(
          widget.existing!.id,
          TargetUpdate(
            name: name,
            type: _type,
            totalAmountPaise: totalPaise,
            deadline: deadlineStr,
            iconKey: _iconKey,
            recurrence: rec,
            recurrenceDay: _isMonthly ? _recurrenceDay : null,
            nextDueDate: _isMonthly ? deadlineStr : null,
          ),
        );
      }
      refreshAllLedgerData(ref);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteTarget() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete target?'),
        content: const Text(
          'This also deletes all money set aside for this target.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      await ref
          .read(targetsRepositoryProvider)
          .deleteTarget(widget.existing!.id);
      refreshAllLedgerData(ref);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorText = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final typ = context.rkType;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEditing = widget.existing != null;
    final today = IstDateHelper.nowIst();

    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, bottom: bottomInset + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEditing ? AppStrings.editTarget : AppStrings.addTarget,
                    style: typ.title,
                  ),
                ),
                if (isEditing)
                  IconButton(
                    tooltip: AppStrings.delete,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: _submitting ? null : _deleteTarget,
                    icon: Icon(AppIcons.delete, color: c.destructive),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_errorText != null) ...[
              Row(
                children: [
                  Icon(AppIcons.alert, size: 16, color: c.destructive),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _errorText!,
                      style: typ.caption.copyWith(color: c.destructive),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Target name (e.g. Bike Loan)',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.targetTypes.map((item) {
                return RkChip(
                  selected: _type == item.slug,
                  label: item.name,
                  onTap: _submitting
                      ? null
                      : () => setState(() {
                          _type = item.slug;
                          if (item.slug == 'emi') _isMonthly = true;
                        }),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Recurring Monthly EMI', style: typ.body),
              subtitle: Text(
                'Repeats every month on a fixed due date',
                style: typ.caption,
              ),
              value: _isMonthly,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _isMonthly = v),
            ),
            if (_isMonthly) ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [5, 10, 15, 20, 25].map((day) {
                  return RkChip(
                    label: '${day}th',
                    selected: _recurrenceDay == day,
                    onTap: _submitting
                        ? null
                        : () => setState(() => _recurrenceDay = day),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 8,
              children: const ['flag', 'bike', 'trophy', 'award']
                  .map((k) => (k, AppIcons.forAchievement(k)))
                  .map(
                    (pair) => RkChip(
                      label: pair.$1,
                      icon: pair.$2,
                      selected: _iconKey == pair.$1,
                      onTap: _submitting
                          ? null
                          : () => setState(() => _iconKey = pair.$1),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _totalCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              style: typ.tabularMetric.copyWith(fontSize: 18),
              decoration: InputDecoration(
                labelText: 'Target amount (${MoneyFormatter.currencySymbol})',
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
            const SizedBox(height: 12),
            RkButton(
              label: _deadline == null
                  ? 'Deadline (optional)'
                  : 'Deadline: ${IstDateHelper.formatFriendlyDate(IstDateHelper.formatYyyyMmDd(_deadline!))}',
              icon: AppIcons.calendar,
              variant: RkButtonVariant.outline,
              onPressed: _submitting
                  ? null
                  : () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _deadline ?? today,
                        firstDate: isEditing ? DateTime(2024, 1, 1) : today,
                        lastDate: DateTime(today.year + 10, 12, 31),
                      );
                      if (picked != null) setState(() => _deadline = picked);
                    },
            ),
            const SizedBox(height: 16),
            RkButton(
              label: AppStrings.save,
              loading: _submitting,
              onPressed: _submitting ? null : _save,
            ),
            if (isEditing &&
                _contributions != null &&
                _contributions!.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Contributions (${_contributions!.length})',
                style: typ.subtitle,
              ),
              const SizedBox(height: 8),
              ..._contributions!.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: RkCard(
                    raised: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                MoneyFormatter.formatInr(item.amountPaise),
                                style: typ.tabularMetric,
                              ),
                              Text(
                                IstDateHelper.formatFriendlyDate(
                                  item.contributionDate,
                                ),
                                style: typ.caption,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete contribution',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () async {
                            await ref
                                .read(targetsRepositoryProvider)
                                .deleteContribution(
                                  widget.existing!.id,
                                  item.id,
                                );
                            refreshAllLedgerData(ref);
                            await _loadContributions(widget.existing!.id);
                          },
                          icon: Icon(AppIcons.delete, color: c.destructive),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SetAsideDialog extends ConsumerStatefulWidget {
  final TargetOut target;

  const _SetAsideDialog({required this.target});

  @override
  ConsumerState<_SetAsideDialog> createState() => _SetAsideDialogState();
}

class _SetAsideDialogState extends ConsumerState<_SetAsideDialog> {
  final _ctrl = TextEditingController();
  late DateTime _selectedDate;
  late final String _actionClientId;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = IstDateHelper.nowIst();
    _actionClientId = _uuid.v4();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final paise = MoneyFormatter.parsePaise(_ctrl.text);
    final minPaise =
        ref.read(authProvider).config?.limits.targetMinPaise ?? 100;
    if (paise < minPaise) {
      setState(
        () => _error = 'Enter at least ${MoneyFormatter.formatInr(minPaise)}',
      );
      return;
    }
    if (paise > widget.target.remainingPaise) {
      setState(
        () => _error =
            'Max remaining is ${MoneyFormatter.formatInr(widget.target.remainingPaise)}',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(targetsRepositoryProvider)
          .addContribution(
            widget.target.id,
            ContributionCreate(
              amountPaise: paise,
              contributionDate: IstDateHelper.formatYyyyMmDd(_selectedDate),
              clientId: _actionClientId,
            ),
          );
      if (mounted) {
        Navigator.of(context).pop(paise >= widget.target.remainingPaise);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detail;
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final typ = context.rkType;

    return AlertDialog(
      title: Text('Set aside for ${widget.target.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Remaining: ${MoneyFormatter.formatInr(widget.target.remainingPaise)}',
            style: typ.tabularMetric.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],
            decoration: InputDecoration(
              labelText: 'Amount (${MoneyFormatter.currencySymbol})',
              prefixText: '${MoneyFormatter.currencySymbol} ',
            ),
          ),
          const SizedBox(height: 10),
          RkButton(
            label: IstDateHelper.formatFriendlyDate(
              IstDateHelper.formatYyyyMmDd(_selectedDate),
            ),
            icon: AppIcons.calendar,
            variant: RkButtonVariant.outline,
            compact: true,
            onPressed: _submitting
                ? null
                : () async {
                    final today = IstDateHelper.nowIst();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime(2024, 1, 1),
                      lastDate: today,
                    );
                    if (picked != null) setState(() => _selectedDate = picked);
                  },
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: typ.caption.copyWith(color: c.destructive)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _PaceBadge extends StatelessWidget {
  final TargetOut target;
  const _PaceBadge({required this.target});

  @override
  Widget build(BuildContext context) {
    if (target.isPaused) {
      return const RkBadge(label: 'Paused', tone: RkBadgeTone.neutral);
    }
    if (target.status == 'completed') {
      return const RkBadge(label: 'Done', tone: RkBadgeTone.income);
    }
    final days = target.dueDaysRemaining;
    if (days != null && days < 0) {
      return const RkBadge(label: 'Overdue', tone: RkBadgeTone.danger);
    }
    switch (target.paceStatus) {
      case 'ahead':
        return const RkBadge(label: 'Ahead', tone: RkBadgeTone.income);
      case 'tight':
        return RkBadge(
          label: days != null && days <= 7 ? 'Due in ${days}d' : 'Tight',
          tone: RkBadgeTone.warning,
        );
      case 'over':
        return const RkBadge(label: 'Over', tone: RkBadgeTone.danger);
      default:
        return RkBadge(
          label: days != null && days <= 7 ? 'Due in ${days}d' : 'On track',
          tone: days != null && days <= 3
              ? RkBadgeTone.warning
              : RkBadgeTone.income,
        );
    }
  }
}
