import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

const _uuid = Uuid();

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final dashboardAsync = ref.watch(dashboardTodayProvider);
    final quickAddsAsync = ref.watch(quickAddsProvider);
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          user == null ? AppStrings.appName : 'Hi, ${user.name}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => refreshAllLedgerData(ref),
            icon: const Icon(Icons.refresh_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            refreshAllLedgerData(ref);
            await ref.read(dashboardTodayProvider.future);
          },
          child: dashboardAsync.when(
            loading: () => const _HomeSkeleton(),
            error: (err, _) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 42,
                          color: AppColors.primaryRed,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          err.toString(),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => refreshAllLedgerData(ref),
                          icon: const Icon(Icons.refresh_outlined),
                          label: const Text(AppStrings.retry),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            data: (dash) {
              final quickAdds = quickAddsAsync.valueOrNull ?? const <QuickAddOut>[];
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  _DailyGoalCard(
                    dashboard: dash,
                    onEditGoal: () => _showEditGoalDialog(context, ref, dash.dailyGoalPaise),
                  ),
                  const SizedBox(height: 12),
                  _NetProfitCard(dashboard: dash),
                  const SizedBox(height: 12),
                  _QuickAddCard(
                    quickAdds: quickAdds,
                    config: auth.config,
                    onTapQuickAdd: (qa) => _logQuickAdd(context, ref, qa),
                    onLongPressQuickAdd: (qa) =>
                        _showQuickAddManageDialog(context, ref, qa, auth.config),
                    onTapNew: () => _showQuickAddFormDialog(context, ref, null, auth.config),
                  ),
                  const SizedBox(height: 12),
                  _TodayCard(dashboard: dash),
                  const SizedBox(height: 12),
                  _Last7DaysCard(summary: dash.last7Days),
                  const SizedBox(height: 12),
                  const _TargetsPreviewCard(),
                  const SizedBox(height: 12),
                  _RecentSpendsCard(
                    spends: dash.recentSpends,
                    config: auth.config,
                    onTapSpend: (spend) => showAddEntrySheet(context, editingSpend: spend),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _logQuickAdd(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut qa,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(spendsRepositoryProvider);
    try {
      final created = await repo.createSpend(
        SpendCreate(
          entryDate: IstDateHelper.todayIstString(),
          amountPaise: qa.amountPaise,
          category: qa.category,
          note: qa.label,
          clientId: _uuid.v4(),
        ),
      );
      refreshAllLedgerData(ref);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            'Logged ${qa.label} (${MoneyFormatter.formatInr(qa.amountPaise)})',
          ),
          action: SnackBarAction(
            label: AppStrings.undo,
            onPressed: () async {
              await repo.deleteSpend(created.id);
              refreshAllLedgerData(ref);
            },
          ),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.detail)));
    }
  }

  Future<void> _showEditGoalDialog(
    BuildContext context,
    WidgetRef ref,
    int currentGoalPaise,
  ) async {
    final ctrl = TextEditingController(
      text: (currentGoalPaise ~/ 100).toString(),
    );
    final newPaise = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.editGoal),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: AppStrings.dailyGoal,
            prefixText: '₹ ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              final paise = MoneyFormatter.parsePaise(ctrl.text);
              if (paise > 0 && paise <= 9999900) {
                Navigator.of(ctx).pop(paise);
              }
            },
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (newPaise != null && context.mounted) {
      try {
        await ref.read(authProvider.notifier).updateMe(
              UpdateMeRequest(dailyGoalPaise: newPaise),
            );
        refreshAllLedgerData(ref);
      } on ApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
        }
      }
    }
  }

  Future<void> _showQuickAddManageDialog(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut qa,
    AppConfigOut? config,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text('${AppStrings.edit} "${qa.label}"'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.primaryRed),
              title: const Text(
                AppStrings.delete,
                style: TextStyle(color: AppColors.primaryRed),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );

    if (!context.mounted) return;
    if (action == 'edit') {
      await _showQuickAddFormDialog(context, ref, qa, config);
    } else if (action == 'delete') {
      try {
        await ref.read(dashboardRepositoryProvider).deleteQuickAdd(qa.id);
        refreshAllLedgerData(ref);
      } on ApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
        }
      }
    }
  }

  Future<void> _showQuickAddFormDialog(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut? existing,
    AppConfigOut? config,
  ) async {
    final categories = CategoriesHelper.effectiveCategories(config);
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final amountCtrl = TextEditingController(
      text: existing == null ? '' : (existing.amountPaise ~/ 100).toString(),
    );
    var selectedCat = existing?.category ?? categories.first.slug;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'New Quick Add' : 'Edit Quick Add'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: labelCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Label (e.g. Tea)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: categories.map((cat) {
                    final sel = selectedCat == cat.slug;
                    return ChoiceChip(
                      selected: sel,
                      label: Text(cat.name),
                      onSelected: (_) => setLocal(() => selectedCat = cat.slug),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () async {
                final label = labelCtrl.text.trim();
                final paise = MoneyFormatter.parsePaise(amountCtrl.text);
                if (label.isEmpty || paise < 100 || paise > 9999900) return;

                final repo = ref.read(dashboardRepositoryProvider);
                try {
                  if (existing == null) {
                    await repo.createQuickAdd(
                      QuickAddCreate(
                        label: label,
                        amountPaise: paise,
                        category: selectedCat,
                      ),
                    );
                  } else {
                    await repo.updateQuickAdd(
                      existing.id,
                      QuickAddUpdate(
                        label: label,
                        amountPaise: paise,
                        category: selectedCat,
                      ),
                    );
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } on ApiException catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.detail)));
                  }
                }
              },
              child: const Text(AppStrings.save),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    amountCtrl.dispose();
    if (saved == true) {
      refreshAllLedgerData(ref);
    }
  }
}

class _DailyGoalCard extends StatelessWidget {
  final DashboardTodayOut dashboard;
  final VoidCallback onEditGoal;

  const _DailyGoalCard({required this.dashboard, required this.onEditGoal});

  @override
  Widget build(BuildContext context) {
    final earnedPaise = dashboard.todayIncome.totalPaise;
    final goalPaise = dashboard.dailyGoalPaise;
    final remainingPaise = (goalPaise - earnedPaise).clamp(0, goalPaise);
    final pct = (double.tryParse(dashboard.goalProgressPercent) ?? 0).clamp(0.0, 100.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: pct / 100.0,
                    strokeWidth: 7,
                    backgroundColor: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                    color: dashboard.goalReached
                        ? AppColors.successGreen
                        : AppColors.primaryRed,
                  ),
                  Text(
                    '${pct.round()}%',
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.dailyGoal,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${MoneyFormatter.formatInr(earnedPaise)} of ${MoneyFormatter.formatInr(goalPaise)}',
                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        dashboard.goalReached
                            ? Icons.check_circle_outline
                            : Icons.flag_outlined,
                        size: 16,
                        color: dashboard.goalReached
                            ? AppColors.successGreen
                            : AppColors.primaryRed,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          dashboard.goalReached
                              ? AppStrings.goalDone
                              : '${MoneyFormatter.formatInr(remainingPaise)} to go',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: dashboard.goalReached
                                ? AppColors.successGreen
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: AppStrings.editGoal,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onEditGoal,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

class _NetProfitCard extends StatelessWidget {
  final DashboardTodayOut dashboard;

  const _NetProfitCard({required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final isPositive = dashboard.netProfitPaise >= 0;
    final accent = isPositive ? AppColors.successGreen : AppColors.primaryRed;

    return Card(
      color: accent.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isPositive
                          ? Icons.account_balance_wallet_outlined
                          : Icons.warning_amber_outlined,
                      color: accent,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppStrings.netProfitToday,
                      style: TextStyle(fontWeight: FontWeight.w700, color: accent),
                    ),
                  ],
                ),
                Text(
                  '${dashboard.keepPercent}% ${AppStrings.kept}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: accent),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              MoneyFormatter.formatInr(
                dashboard.netProfitPaise,
                showPlusSign: true,
              ),
              style: AppTheme.tabularAmountStyle.copyWith(
                fontSize: 28,
                color: accent,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${AppStrings.earned}: ${MoneyFormatter.formatInr(dashboard.todayIncome.totalPaise, showPlusSign: true)}',
                    style: AppTheme.tabularAmountStyle.copyWith(
                      fontSize: 13,
                      color: AppColors.successGreen,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${AppStrings.spent}: -${MoneyFormatter.formatInr(dashboard.todaySpendPaise)}',
                    textAlign: TextAlign.end,
                    style: AppTheme.tabularAmountStyle.copyWith(
                      fontSize: 13,
                      color: AppColors.primaryRed,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddCard extends StatelessWidget {
  final List<QuickAddOut> quickAdds;
  final AppConfigOut? config;
  final void Function(QuickAddOut qa) onTapQuickAdd;
  final void Function(QuickAddOut qa) onLongPressQuickAdd;
  final VoidCallback onTapNew;

  const _QuickAddCard({
    required this.quickAdds,
    required this.config,
    required this.onTapQuickAdd,
    required this.onLongPressQuickAdd,
    required this.onTapNew,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.quickAdd,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...quickAdds.map((qa) {
                  final style = CategoriesHelper.styleFor(qa.category, config);
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onTapQuickAdd(qa),
                    onLongPress: () => onLongPressQuickAdd(qa),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(style.icon, size: 18, color: style.color),
                          const SizedBox(width: 6),
                          Text(
                            '${qa.label} ${MoneyFormatter.formatInr(qa.amountPaise)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text(AppStrings.newQuickAdd),
                  onPressed: onTapNew,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final DashboardTodayOut dashboard;

  const _TodayCard({required this.dashboard});

  @override
  Widget build(BuildContext context) {
    final emptyToday =
        dashboard.todayIncome.totalPaise == 0 && dashboard.todaySpendPaise == 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.todaySummary,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            if (emptyToday)
              const Text(AppStrings.todayEmptyNudge)
            else
              Row(
                children: [
                  _MiniStat(
                    label: AppStrings.earned,
                    value: MoneyFormatter.formatInr(
                      dashboard.todayIncome.totalPaise,
                      showPlusSign: true,
                    ),
                    color: AppColors.successGreen,
                  ),
                  _MiniStat(
                    label: AppStrings.spent,
                    value: '-${MoneyFormatter.formatInr(dashboard.todaySpendPaise)}',
                    color: AppColors.primaryRed,
                  ),
                  _MiniStat(
                    label: 'Net',
                    value: MoneyFormatter.formatInr(
                      dashboard.netProfitPaise,
                      showPlusSign: true,
                    ),
                    color: dashboard.netProfitPaise >= 0
                        ? AppColors.successGreen
                        : AppColors.primaryRed,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Last7DaysCard extends StatelessWidget {
  final Last7DaysSummary summary;

  const _Last7DaysCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.last7Days,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _MiniStat(
                  label: 'Income',
                  value: MoneyFormatter.formatInr(summary.incomePaise, showPlusSign: true),
                  color: AppColors.successGreen,
                ),
                _MiniStat(
                  label: 'Spend',
                  value: '-${MoneyFormatter.formatInr(summary.spendPaise)}',
                  color: AppColors.primaryRed,
                ),
                _MiniStat(
                  label: 'Net',
                  value: MoneyFormatter.formatInr(
                    summary.incomePaise - summary.spendPaise,
                    showPlusSign: true,
                  ),
                  color: (summary.incomePaise - summary.spendPaise) >= 0
                      ? AppColors.successGreen
                      : AppColors.primaryRed,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetsPreviewCard extends StatelessWidget {
  const _TargetsPreviewCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.topTargets,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            const Text(AppStrings.targetsComingSoon),
          ],
        ),
      ),
    );
  }
}

class _RecentSpendsCard extends StatelessWidget {
  final List<SpendOut> spends;
  final AppConfigOut? config;
  final void Function(SpendOut spend) onTapSpend;

  const _RecentSpendsCard({
    required this.spends,
    required this.config,
    required this.onTapSpend,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.recentSpends,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            if (spends.isEmpty)
              const Text(AppStrings.noSpendsYet)
            else
              ...spends.map((s) {
                final style = CategoriesHelper.styleFor(s.category, config);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  minVerticalPadding: 10,
                  leading: CircleAvatar(
                    backgroundColor: style.color.withValues(alpha: 0.14),
                    child: Icon(style.icon, color: style.color, size: 20),
                  ),
                  title: Text(
                    s.note?.isNotEmpty == true ? '${style.name} • ${s.note}' : style.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(s.entryDate),
                  trailing: Text(
                    '-${MoneyFormatter.formatInr(s.amountPaise)}',
                    style: AppTheme.tabularAmountStyle.copyWith(
                      color: AppColors.primaryRed,
                      fontSize: 15,
                    ),
                  ),
                  onTap: () => onTapSpend(s),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTheme.tabularAmountStyle.copyWith(
              color: color,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, idx) => Container(
        height: idx == 1 ? 120 : 88,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}
