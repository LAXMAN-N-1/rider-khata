import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/events/christmas/festive_celebration_overlay.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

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
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _TargetFormSheet(
      existing: existing,
      targetTypes: targetTypes,
    ),
  );
}

class TargetsScreen extends ConsumerWidget {
  const TargetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetsAsync = ref.watch(targetsListProvider);
    final auth = ref.watch(authProvider);
    final config = auth.config;
    final targetTypes =
        (config != null && config.targetTypes.isNotEmpty) ? config.targetTypes : _fallbackTargetTypes;
    final dailyGoalPaise = auth.user?.dailyGoalPaise ?? 100000;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navTargets,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            refreshAllLedgerData(ref);
            await ref.read(targetsListProvider.future);
          },
          child: targetsAsync.when(
            loading: () => const ListSkeletonView(count: 3, scrollable: true),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(err.toString(), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => refreshAllLedgerData(ref),
                      child: const Text(AppStrings.retry),
                    ),
                  ],
                ),
              ),
            ),
            data: (targets) {
              if (targets.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 48),
                    const Icon(Icons.flag_outlined, size: 56, color: AppColors.primaryRed),
                    const SizedBox(height: 12),
                    Text(
                      'No targets yet',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Track a bike loan, EMI, or emergency savings and set money aside after your shifts.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: FilledButton.icon(
                        onPressed: () => _showTargetFormSheet(context, ref, null, targetTypes),
                        icon: const Icon(Icons.add),
                        label: const Text(AppStrings.addTarget),
                      ),
                    ),
                  ],
                );
              }

              final active = targets.where((t) => t.status == 'active').toList()
                ..sort((a, b) {
                  if (a.deadline == null && b.deadline == null) return 0;
                  if (a.deadline == null) return 1;
                  if (b.deadline == null) return -1;
                  return a.deadline!.compareTo(b.deadline!);
                });
              final completed = targets.where((t) => t.status == 'completed').toList();
              final totalDailyNeeded = active.fold<int>(
                0,
                (s, t) => s + (t.dailyNeededPaise ?? 0),
              );
              final showGoalWarning =
                  dailyGoalPaise > 0 && totalDailyNeeded > (dailyGoalPaise * 0.75);

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                children: [
                  if (showGoalWarning) ...[
                    Card(
                      color: Colors.amber.withValues(alpha: 0.12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Targets need ${MoneyFormatter.formatInr(totalDailyNeeded)}/day (${((totalDailyNeeded * 100) / dailyGoalPaise).round()}% of your ${MoneyFormatter.formatInr(dailyGoalPaise)} goal)',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (active.isNotEmpty) ...[
                    ...active.map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _TargetCard(
                          target: t,
                          typeLabel: _labelForType(t.type, targetTypes),
                          onSetAside: () => _showSetAsideDialog(context, ref, t),
                          onEdit: () => _showTargetFormSheet(context, ref, t, targetTypes),
                        ),
                      ),
                    ),
                  ],
                  if (completed.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.successGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.celebration_outlined, color: AppColors.successGreen),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${AppStrings.completedTargets} (${completed.length})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.successGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...completed.map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TargetCard(
                          target: t,
                          typeLabel: _labelForType(t.type, targetTypes),
                          onSetAside: null,
                          onEdit: () => _showTargetFormSheet(context, ref, t, targetTypes),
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
    return types.where((t) => t.slug == slug).firstOrNull?.name ?? slug.toUpperCase();
  }

  Future<void> _showSetAsideDialog(
    BuildContext context,
    WidgetRef ref,
    TargetOut target,
  ) async {
    final completed = await showDialog<bool>(
      context: context,
      builder: (_) => _SetAsideDialog(target: target),
    );
    if (completed != null) {
      refreshAllLedgerData(ref);
      final activeEvent = context.mounted
          ? ProviderScope.containerOf(context).read(activeEventProvider)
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
              completed ? AppStrings.targetCompletedCelebration : 'Money set aside!',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showTargetFormSheet(
    BuildContext context,
    WidgetRef ref,
    TargetOut? existing,
    List<TargetTypeOut> targetTypes,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => _TargetFormSheet(
        existing: existing,
        targetTypes: targetTypes,
      ),
    );
  }
}

class _TargetCard extends ConsumerWidget {
  final TargetOut target;
  final String typeLabel;
  final VoidCallback? onSetAside;
  final VoidCallback onEdit;

  const _TargetCard({
    required this.target,
    required this.typeLabel,
    required this.onSetAside,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pct = (double.tryParse(target.progressPercent) ?? 0).clamp(0.0, 100.0);
    final isCompleted = target.status == 'completed';
    final accent = isCompleted ? AppColors.successGreen : AppColors.primaryRed;
    final useCandyCane =
        ref.watch(activeEventProvider)?.hasEffect(EventEffect.themedComponents) == true;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    target.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (!isCompleted && target.deadline != null)
                  _DeadlineBadge(deadline: target.deadline!),
                const SizedBox(width: 6),
                Chip(
                  label: Text(typeLabel),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${MoneyFormatter.formatInr(target.paidPaise)} of ${MoneyFormatter.formatInr(target.totalAmountPaise)}',
              style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 8),
            if (useCandyCane)
              CandyCaneProgressBar(value: pct / 100.0, height: 10)
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: pct / 100.0,
                  minHeight: 10,
                  backgroundColor: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                  color: accent,
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  '${pct.toStringAsFixed(0)}% done',
                  style: TextStyle(fontWeight: FontWeight.w600, color: accent),
                ),
                Text('Remaining: ${MoneyFormatter.formatInr(target.remainingPaise)}'),
                if (target.dailyNeededPaise != null && !isCompleted)
                  Text(
                    'Need ${MoneyFormatter.formatInr(target.dailyNeededPaise!)}/day',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
              ],
            ),
            if (target.deadline != null || target.estimatedFinishDate != null) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (target.deadline != null)
                    Text('Deadline: ${IstDateHelper.formatFriendlyDate(target.deadline!)}'),
                  if (target.estimatedFinishDate != null)
                    Text('Est. finish: ${IstDateHelper.formatFriendlyDate(target.estimatedFinishDate!)}'),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (onSetAside != null)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onSetAside,
                      icon: const Icon(Icons.savings_outlined, size: 18),
                      label: const Text(AppStrings.setAsideMoney),
                    ),
                  ),
                if (onSetAside != null) const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text(AppStrings.edit),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetFormSheet extends ConsumerStatefulWidget {
  final TargetOut? existing;
  final List<TargetTypeOut> targetTypes;

  const _TargetFormSheet({
    required this.existing,
    required this.targetTypes,
  });

  @override
  ConsumerState<_TargetFormSheet> createState() => _TargetFormSheetState();
}

class _TargetFormSheetState extends ConsumerState<_TargetFormSheet> {
  final _nameCtrl = TextEditingController();
  final _totalCtrl = TextEditingController();
  late String _type;
  DateTime? _deadline;
  bool _submitting = false;
  String? _errorText;
  List<ContributionOut>? _contributions;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.targetTypes.first.slug;
    if (e != null) {
      _nameCtrl.text = e.name;
      _totalCtrl.text = e.totalAmountPaise % 100 == 0
          ? '${e.totalAmountPaise ~/ 100}'
          : MoneyFormatter.paiseToApiString(e.totalAmountPaise);
      if (e.deadline != null) {
        _deadline = DateTime.tryParse(e.deadline!);
      }
      _loadContributions(e.id);
    }
  }

  Future<void> _loadContributions(String targetId) async {
    try {
      final list = await ref.read(targetsRepositoryProvider).listContributions(targetId);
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
    final minPaise = ref.read(authProvider).config?.limits.targetMinPaise ?? 100;
    final maxPaise = ref.read(authProvider).config?.limits.targetMaxPaise ?? 500000000;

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
    final deadlineStr = _deadline == null ? null : IstDateHelper.formatYyyyMmDd(_deadline!);
    try {
      if (widget.existing == null) {
        await repo.createTarget(
          TargetCreate(
            name: name,
            type: _type,
            totalAmountPaise: totalPaise,
            deadline: deadlineStr,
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
        content: const Text('This also deletes all money set aside for this target.'),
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
      await ref.read(targetsRepositoryProvider).deleteTarget(widget.existing!.id);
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
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (isEditing)
                  IconButton(
                    tooltip: AppStrings.delete,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: _submitting ? null : _deleteTarget,
                    icon: const Icon(Icons.delete_outline, color: AppColors.primaryRed),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_errorText != null) ...[
              Text(_errorText!, style: const TextStyle(color: AppColors.primaryRed)),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Target name (e.g. Bike Loan)'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.targetTypes.map((t) {
                return ChoiceChip(
                  selected: _type == t.slug,
                  label: Text(t.name),
                  onSelected: _submitting ? null : (_) => setState(() => _type = t.slug),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _totalCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              style: AppTheme.tabularAmountStyle.copyWith(fontSize: 18),
              decoration: InputDecoration(
                labelText: 'Target amount (${MoneyFormatter.currencySymbol})',
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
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
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _deadline == null
                    ? 'Deadline (optional)'
                    : 'Deadline: ${IstDateHelper.formatYyyyMmDd(_deadline!)}',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submitting ? null : _save,
              child: const Text(AppStrings.save),
            ),
            if (isEditing && _contributions != null && _contributions!.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Contributions (${_contributions!.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              ..._contributions!.map(
                (c) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    MoneyFormatter.formatInr(c.amountPaise),
                    style: AppTheme.tabularAmountStyle,
                  ),
                  subtitle: Text(IstDateHelper.formatFriendlyDate(c.contributionDate)),
                  trailing: IconButton(
                    tooltip: 'Delete contribution',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () async {
                      await ref
                          .read(targetsRepositoryProvider)
                          .deleteContribution(widget.existing!.id, c.id);
                      refreshAllLedgerData(ref);
                      await _loadContributions(widget.existing!.id);
                    },
                    icon: const Icon(Icons.delete_outline, color: AppColors.primaryRed),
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
    final minPaise = ref.read(authProvider).config?.limits.targetMinPaise ?? 100;
    if (paise < minPaise) {
      setState(() => _error = 'Enter at least ${MoneyFormatter.formatInr(minPaise)}');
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
      await ref.read(targetsRepositoryProvider).addContribution(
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
    return AlertDialog(
      title: Text('Set aside for ${widget.target.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Remaining: ${MoneyFormatter.formatInr(widget.target.remainingPaise)}',
            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 15),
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
          OutlinedButton.icon(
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
            icon: const Icon(Icons.calendar_today_outlined, size: 16),
            label: Text(IstDateHelper.formatFriendlyDate(IstDateHelper.formatYyyyMmDd(_selectedDate))),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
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

class _DeadlineBadge extends StatelessWidget {
  final String deadline;

  const _DeadlineBadge({required this.deadline});

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(deadline);
    if (parsed == null) return const SizedBox.shrink();
    final now = IstDateHelper.nowIst();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(parsed.year, parsed.month, parsed.day).difference(today).inDays;

    late final String label;
    late final Color color;
    if (diff < 0) {
      label = 'Overdue';
      color = AppColors.negativeRed;
    } else if (diff == 0) {
      label = 'Due today';
      color = Colors.amber.shade800;
    } else if (diff <= 7) {
      label = 'Due in $diff ${diff == 1 ? 'day' : 'days'}';
      color = Colors.amber.shade800;
    } else {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}
