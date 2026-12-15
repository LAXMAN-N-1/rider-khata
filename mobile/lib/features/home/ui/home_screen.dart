import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/custom_category_dialog.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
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
              final queueItems =
                  ref.watch(syncQueueItemsProvider).valueOrNull ?? const <SyncQueueItem>[];
              final recentSpends =
                  applyOfflineSpendOverlay(dash.recentSpends, queueItems).take(5).toList();
              final insights =
                  ref.watch(reportSummaryProvider).valueOrNull?.insights ?? const <SmartInsightOut>[];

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
                  if (insights.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _HomeInsightsCard(insights: insights.take(2).toList()),
                  ],
                  const SizedBox(height: 12),
                  _Last7DaysCard(summary: dash.last7Days),
                  const SizedBox(height: 12),
                  _TargetsPreviewCard(targets: dash.topTargets),
                  const SizedBox(height: 12),
                  _RecentSpendsCard(
                    spends: recentSpends,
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
          content: Row(
            children: [
              Expanded(
                child: Text(
                  created.id.startsWith('offline-')
                      ? 'Saved offline: ${qa.label} (${MoneyFormatter.formatInr(qa.amountPaise)})'
                      : 'Logged ${qa.label} (${MoneyFormatter.formatInr(qa.amountPaise)})',
                ),
              ),
              TextButton(
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  showAddEntrySheet(context, editingSpend: created);
                },
                child: const Text(
                  AppStrings.edit,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: AppStrings.undo,
            onPressed: () async {
              await repo.deleteSpend(created.id, clientId: created.clientId);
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
    final maxPaise = ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    final newPaise = await showDialog<int>(
      context: context,
      builder: (_) => _EditGoalDialog(
        initialGoalPaise: currentGoalPaise,
        maxGoalPaise: maxPaise,
      ),
    );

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
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _QuickAddFormDialog(
        existing: existing,
        config: config,
      ),
    );
    if (saved == true) {
      refreshAllLedgerData(ref);
    }
  }
}

class _EditGoalDialog extends StatefulWidget {
  final int initialGoalPaise;
  final int maxGoalPaise;

  const _EditGoalDialog({
    required this.initialGoalPaise,
    required this.maxGoalPaise,
  });

  @override
  State<_EditGoalDialog> createState() => _EditGoalDialogState();
}

class _EditGoalDialogState extends State<_EditGoalDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: (widget.initialGoalPaise ~/ 100).toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.editGoal),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: AppStrings.dailyGoal,
              prefixText: '${MoneyFormatter.currencySymbol} ',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final paise = MoneyFormatter.parsePaise(_ctrl.text);
            if (paise < 100 || paise > widget.maxGoalPaise) {
              setState(
                () => _error =
                    'Enter ${MoneyFormatter.formatInr(100)} to ${MoneyFormatter.formatInr(widget.maxGoalPaise)}',
              );
              return;
            }
            Navigator.of(context).pop(paise);
          },
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _QuickAddFormDialog extends ConsumerStatefulWidget {
  final QuickAddOut? existing;
  final AppConfigOut? config;

  const _QuickAddFormDialog({
    required this.existing,
    required this.config,
  });

  @override
  ConsumerState<_QuickAddFormDialog> createState() => _QuickAddFormDialogState();
}

class _QuickAddFormDialogState extends ConsumerState<_QuickAddFormDialog> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _amountCtrl;
  late String _selectedCat;
  String? _error;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController(text: widget.existing?.label ?? '');
    _amountCtrl = TextEditingController(
      text: widget.existing == null ? '' : (widget.existing!.amountPaise ~/ 100).toString(),
    );
    final categories = CategoriesHelper.effectiveCategories(widget.config);
    _selectedCat = widget.existing?.category ?? categories.first.slug;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(authProvider).config ?? widget.config;
    final categories = CategoriesHelper.effectiveCategories(config);
    final minPaise = config?.limits.spendMinPaise ?? 100;
    final maxPaise = config?.limits.spendMaxPaise ?? 9999900;

    return AlertDialog(
      title: Text(widget.existing == null ? 'New Quick Add' : 'Edit Quick Add'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _labelCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Label (e.g. Tea)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...categories.map((cat) {
                  final sel = _selectedCat == cat.slug;
                  return ChoiceChip(
                    selected: sel,
                    label: Text(cat.name),
                    onSelected: (_) => setState(() => _selectedCat = cat.slug),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('+ Custom'),
                  onPressed: () async {
                    final slug = await showCreateCustomCategoryDialog(context);
                    if (slug != null && mounted) {
                      setState(() => _selectedCat = slug);
                    }
                  },
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () async {
            final label = _labelCtrl.text.trim();
            final paise = MoneyFormatter.parsePaise(_amountCtrl.text);
            if (label.isEmpty) {
              setState(() => _error = 'Enter a label');
              return;
            }
            if (paise < minPaise || paise > maxPaise) {
              setState(
                () => _error =
                    'Amount must be ${MoneyFormatter.formatInr(minPaise)} to ${MoneyFormatter.formatInr(maxPaise)}',
              );
              return;
            }

            final repo = ref.read(dashboardRepositoryProvider);
            try {
              if (widget.existing == null) {
                await repo.createQuickAdd(
                  QuickAddCreate(
                    label: label,
                    amountPaise: paise,
                    category: _selectedCat,
                  ),
                );
              } else {
                await repo.updateQuickAdd(
                  widget.existing!.id,
                  QuickAddUpdate(
                    label: label,
                    amountPaise: paise,
                    category: _selectedCat,
                  ),
                );
              }
              if (context.mounted) Navigator.of(context).pop(true);
            } on ApiException catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
              }
            }
          },
          child: const Text(AppStrings.save),
        ),
      ],
    );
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
    final maxQuickAdds = config?.limits.maxQuickAdds ?? 8;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.quickAdd,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  '${quickAdds.length}/$maxQuickAdds',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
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
                if (quickAdds.length < maxQuickAdds)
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
                  label: 'Saved',
                  value: MoneyFormatter.formatInr(summary.savedPaise),
                  color: AppColors.successGreen,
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
  final List<DashboardTargetSummary> targets;

  const _TargetsPreviewCard({required this.targets});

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
            const SizedBox(height: 10),
            if (targets.isEmpty)
              const Text(AppStrings.noTargetsYet)
            else
              ...targets.map((t) {
                final pct = (double.tryParse(t.progressPercent) ?? 0).clamp(0.0, 100.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              t.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text(
                            '${MoneyFormatter.formatInr(t.paidPaise)} / ${MoneyFormatter.formatInr(t.totalAmountPaise)}',
                            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: pct / 100.0,
                          minHeight: 8,
                          backgroundColor:
                              Theme.of(context).dividerColor.withValues(alpha: 0.25),
                          color: AppColors.successGreen,
                        ),
                      ),
                    ],
                  ),
                );
              }),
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

class _HomeInsightsCard extends StatelessWidget {
  final List<SmartInsightOut> insights;

  const _HomeInsightsCard({required this.insights});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Insights',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            ...insights.map((ins) {
              final accent = switch (ins.tone) {
                'positive' => AppColors.successGreen,
                'warning' => AppColors.primaryRed,
                _ => Colors.blue,
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, size: 17, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ins.title,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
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
