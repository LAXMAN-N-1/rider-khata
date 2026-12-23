import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/orders/ui/add_order_sheet.dart';
import 'package:rider_khata/features/orders/ui/duty_sheets.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/reports/ui/export_report_sheet.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class IncomeScreen extends ConsumerWidget {
  const IncomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;

    final viewMode = ref.watch(earningsViewModeProvider);
    final period = ref.watch(reportPeriodProvider);
    final analysisAsync = ref.watch(incomeAnalysisProvider);
    final summaryFuel = ref.watch(reportSummaryProvider).valueOrNull?.fuel;
    final range = ref.watch(incomeRangeProvider);
    final listAsync = ref.watch(incomeListProvider);
    final selectedDate = ref.watch(selectedDayDateProvider);
    final dayAsync = ref.watch(dayMetricsProvider(selectedDate));
    final recentDaysAsync = ref.watch(recentDaysProvider);
    final queueItems =
        ref.watch(syncQueueItemsProvider).valueOrNull ?? const <SyncQueueItem>[];
    final pendingIds = queueItems
        .where((q) => q.entityType == 'income' && q.serverId != null)
        .map((q) => q.serverId!)
        .toSet();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Text(
          AppStrings.navIncome,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.title,
        ),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            visualDensity: VisualDensity.compact,
            onPressed: () => showExportReportSheet(context),
            icon: Icon(AppIcons.pdf, color: c.textPrimary),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RkSegmentedBar<String>(
                options: const [
                  RkSegmentOption(value: 'day', label: 'Day'),
                  RkSegmentOption(value: 'week', label: 'Week'),
                  RkSegmentOption(value: 'month', label: 'Month'),
                ],
                selected: viewMode,
                onChanged: (next) {
                  ref.read(earningsViewModeProvider.notifier).state = next;
                  if (next == 'week' || next == 'month') {
                    ref.read(reportPeriodProvider.notifier).state = next;
                    ref.read(incomeRangeProvider.notifier).state =
                        next == 'month' ? DateFilterRange.thisMonth : DateFilterRange.last7Days;
                  }
                },
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            refreshAllLedgerData(ref);
            if (viewMode == 'day') {
              await ref.read(dayMetricsProvider(selectedDate).future);
            } else {
              await ref.read(incomeAnalysisProvider.future);
            }
          },
          child: viewMode == 'day'
              ? _DayViewBody(
                  selectedDate: selectedDate,
                  dayAsync: dayAsync,
                  recentDaysAsync: recentDaysAsync,
                  queueItems: queueItems,
                  onSelectDate: (d) => ref.read(selectedDayDateProvider.notifier).state = d,
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, s.scrollBottomClearance),
                  children: [
                    analysisAsync.when(
                      loading: () => const RkSkeletonCard(includeChart: true),
                      error: (err, _) => RkEmptyState(
                        icon: AppIcons.alert,
                        title: 'Could not load analysis',
                        message: err.toString(),
                        actionLabel: AppStrings.retry,
                        onAction: () => refreshAllLedgerData(ref),
                        isError: true,
                      ),
                      data: (analysis) => _IncomeAnalyticsSection(
                        analysis: analysis,
                        fuelSummary: summaryFuel,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Day Summaries', style: t.subtitle),
                        RkButton(
                          label: 'Add day entry',
                          icon: AppIcons.add,
                          variant: RkButtonVariant.ghost,
                          fullWidth: false,
                          compact: true,
                          onPressed: () => showAddEntrySheet(context, initialTab: 0),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: DateFilterRange.values.map((rItem) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: RkChip(
                              selected: range == rItem,
                              label: _rangeLabel(rItem),
                              onTap: () {
                                ref.read(incomeRangeProvider.notifier).state = rItem;
                                if (rItem == DateFilterRange.last7Days) {
                                  ref.read(reportPeriodProvider.notifier).state = 'week';
                                  ref.read(earningsViewModeProvider.notifier).state = 'week';
                                } else if (rItem == DateFilterRange.thisMonth) {
                                  ref.read(reportPeriodProvider.notifier).state = 'month';
                                  ref.read(earningsViewModeProvider.notifier).state = 'month';
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    listAsync.when(
                      loading: () => const Column(
                        children: [
                          RkSkeletonCard(),
                          SizedBox(height: 10),
                          RkSkeletonCard(),
                        ],
                      ),
                      error: (err, _) => RkEmptyState(
                        icon: AppIcons.alert,
                        title: 'Could not load day entries',
                        message: err.toString(),
                        actionLabel: AppStrings.retry,
                        onAction: () => refreshAllLedgerData(ref),
                        isError: true,
                      ),
                      data: (data) {
                        final items = applyOfflineIncomeOverlay(data.items, queueItems);
                        if (items.isEmpty) {
                          return RkEmptyState(
                            icon: AppIcons.earnings,
                            title: AppStrings.incomeEmptyTitle,
                            message: AppStrings.incomeEmptyBody,
                            actionLabel: 'Add day entry',
                            onAction: () => showAddEntrySheet(context, initialTab: 0),
                          );
                        }

                        final grouped = _groupByDate(items);
                        return Column(
                          children: grouped.entries.map((entry) {
                            final daySum = entry.value.fold<int>(
                              0,
                              (sum, item) => sum + item.totalPaise,
                            );
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: RkCard(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        ref.read(selectedDayDateProvider.notifier).state =
                                            entry.key;
                                        ref.read(earningsViewModeProvider.notifier).state = 'day';
                                      },
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            IstDateHelper.formatFriendlyDate(entry.key),
                                            style: t.subtitle,
                                          ),
                                          Row(
                                            children: [
                                              Text(
                                                MoneyFormatter.formatInr(
                                                  daySum,
                                                  showPlusSign: true,
                                                ),
                                                style: t.tabularMetric.copyWith(
                                                  color: c.incomeInk,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                AppIcons.chevronRight,
                                                size: 18,
                                                color: c.textMuted,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Divider(height: 18, color: c.outline),
                                    ...entry.value.map((inc) {
                                      final isPending = inc.id.startsWith('offline-') ||
                                          pendingIds.contains(inc.id);
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: RkListTile(
                                          title: IstDateHelper.formatFriendlyDate(
                                            inc.entryDate,
                                          ),
                                          subtitle: _incomeSubtitle(inc),
                                          amountText: MoneyFormatter.formatInr(
                                            inc.totalPaise,
                                            showPlusSign: true,
                                          ),
                                          amountColor: c.incomeInk,
                                          icon: AppIcons.earnings,
                                          iconColor: c.incomeInk,
                                          badge: isPending
                                              ? const RkBadge(
                                                  label: 'Pending sync',
                                                  tone: RkBadgeTone.warning,
                                                )
                                              : null,
                                          onTap: () => showAddEntrySheet(
                                            context,
                                            editingIncome: inc,
                                          ),
                                          onEdit: () => showAddEntrySheet(
                                            context,
                                            editingIncome: inc,
                                          ),
                                          onDelete: () => _deleteIncome(context, ref, inc),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    if (period.isEmpty) const SizedBox.shrink(),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _deleteIncome(
    BuildContext context,
    WidgetRef ref,
    IncomeOut inc,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(incomeRepositoryProvider);
    await repo.deleteIncome(inc.id, clientId: inc.clientId);
    refreshAllLedgerData(ref);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: const Text(AppStrings.entryDeleted),
        action: inc.id.startsWith('offline-')
            ? null
            : SnackBarAction(
                label: AppStrings.undo,
                onPressed: () async {
                  await repo.restoreIncome(inc.id);
                  refreshAllLedgerData(ref);
                },
              ),
      ),
    );
  }

  String _rangeLabel(DateFilterRange range) {
    return switch (range) {
      DateFilterRange.today => 'Today',
      DateFilterRange.last7Days => 'Last 7 days',
      DateFilterRange.thisMonth => 'This month',
      DateFilterRange.all => 'All',
    };
  }

  Map<String, List<IncomeOut>> _groupByDate(List<IncomeOut> items) {
    final map = <String, List<IncomeOut>>{};
    for (final item in items) {
      map.putIfAbsent(item.entryDate, () => []).add(item);
    }
    return map;
  }

  String _incomeSubtitle(IncomeOut inc) {
    final parts = <String>[
      'Orders ${MoneyFormatter.formatInr(inc.orderEarningsPaise)}',
    ];
    if (inc.incentivePaise > 0) {
      parts.add('Inc ${MoneyFormatter.formatInr(inc.incentivePaise)}');
    }
    if (inc.tipsPaise > 0) {
      parts.add('Tips ${MoneyFormatter.formatInr(inc.tipsPaise)}');
    }
    if (inc.ordersCount > 0) {
      parts.add('${inc.ordersCount} orders');
    }
    if ((double.tryParse(inc.hoursWorked) ?? 0) > 0) {
      parts.add('${inc.hoursWorked}h');
    }
    if (inc.note?.isNotEmpty == true) {
      parts.add(inc.note!);
    }
    return parts.join(' • ');
  }
}

class _DayViewBody extends ConsumerStatefulWidget {
  final String selectedDate;
  final AsyncValue<DayMetricsOut> dayAsync;
  final AsyncValue<DayMetricsListOut> recentDaysAsync;
  final List<SyncQueueItem> queueItems;
  final ValueChanged<String> onSelectDate;

  const _DayViewBody({
    required this.selectedDate,
    required this.dayAsync,
    required this.recentDaysAsync,
    required this.queueItems,
    required this.onSelectDate,
  });

  @override
  ConsumerState<_DayViewBody> createState() => _DayViewBodyState();
}

class _DayViewBodyState extends ConsumerState<_DayViewBody> {
  static const _uuid = Uuid();
  final _ordersSectionKey = GlobalKey();
  bool _resolvingMissing = false;
  String? _resolveDate;
  String? _resolveClientId;

  String _clientIdForDate(String date) {
    if (_resolveDate != date || _resolveClientId == null) {
      _resolveDate = date;
      _resolveClientId = _uuid.v4();
    }
    return _resolveClientId!;
  }

  Future<void> _showDuplicateReviewSheet(
    BuildContext context,
    DayMetricsOut day,
    DuplicateNoticeOut notice,
  ) async {
    final c = context.rkColors;
    final typ = context.rkType;
    final t = day.tally;
    await showRkSheet<void>(
      context: context,
      builder: (ctx) => RkSheet(
        title: 'Duplicate entries on ${IstDateHelper.formatFriendlyDate(notice.entryDate)}',
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Kept latest: ${MoneyFormatter.formatInr(day.earningsPaise ?? 0)} (${t.dayEntryOrdersCount ?? 0} orders, ${day.hoursWorked ?? '0'}h)',
                style: typ.label.copyWith(color: c.incomeInk),
              ),
              const SizedBox(height: 10),
              Text(
                'Archived older copies (tap one to switch back if needed):',
                style: typ.caption,
              ),
              const SizedBox(height: 8),
              ...(notice.items ?? const []).map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RkCard(
                    raised: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                MoneyFormatter.formatInr(item.totalPaise),
                                style: typ.tabularMetric,
                              ),
                              Text(
                                '${item.ordersCount} orders • ${item.hoursWorked}h',
                                style: typ.caption,
                              ),
                            ],
                          ),
                        ),
                        RkButton(
                          label: 'Use this',
                          variant: RkButtonVariant.outline,
                          compact: true,
                          fullWidth: false,
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            try {
                              await ref
                                  .read(ordersRepositoryProvider)
                                  .useArchivedDuplicate(notice.entryDate, item.backupId);
                              refreshAllLedgerData(ref);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Restored selected day entry')),
                                );
                              }
                            } on ApiException catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.detail)),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              RkButton(
                label: 'Keep current & dismiss',
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  try {
                    await ref.read(ordersRepositoryProvider).acknowledgeDuplicateBanner(
                          notice.entryDate,
                        );
                    refreshAllLedgerData(ref);
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteOrder(OrderOut order) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(ordersRepositoryProvider);
    await repo.deleteOrder(order.id, clientId: order.clientId);
    refreshAllLedgerData(ref);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: const Text('Order deleted'),
          action: order.id.startsWith('offline-')
              ? null
              : SnackBarAction(
                  label: AppStrings.undo,
                  onPressed: () async {
                    await repo.restoreOrder(order.id);
                    refreshAllLedgerData(ref);
                  },
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final typ = context.rkType;
    final s = context.rkSpacing;
    final event = ref.watch(effectiveStyleEventProvider);

    final selectedDate = widget.selectedDate;
    final dayAsync = widget.dayAsync;
    final recentDaysAsync = widget.recentDaysAsync;
    final queueItems = widget.queueItems;
    final onSelectDate = widget.onSelectDate;
    final todayStr = IstDateHelper.todayIstString();
    final curDt = DateTime.tryParse(selectedDate) ?? IstDateHelper.nowIst();
    final prevStr = IstDateHelper.formatYyyyMmDd(curDt.subtract(const Duration(days: 1)));
    final nextStr = IstDateHelper.formatYyyyMmDd(curDt.add(const Duration(days: 1)));
    final canGoNext = nextStr.compareTo(todayStr) <= 0;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, s.scrollBottomClearance),
      children: [
        RkCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous day',
                onPressed: () => onSelectDate(prevStr),
                icon: Icon(AppIcons.chevronLeft, color: c.textPrimary),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () async {
                    final today = IstDateHelper.nowIst();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: curDt.isAfter(today) ? today : curDt,
                      firstDate: DateTime(2024, 1, 1),
                      lastDate: today,
                    );
                    if (picked != null) {
                      onSelectDate(IstDateHelper.formatYyyyMmDd(picked));
                    }
                  },
                  child: Text(
                    IstDateHelper.formatFriendlyDate(selectedDate),
                    style: typ.subtitle.copyWith(color: c.violet),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: canGoNext ? () => onSelectDate(nextStr) : null,
                icon: Icon(
                  AppIcons.chevronRight,
                  color: canGoNext ? c.textPrimary : c.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        dayAsync.when(
          loading: () => const Column(
            children: [
              RkSkeletonCard(),
              SizedBox(height: 10),
              RkSkeletonCard(),
            ],
          ),
          error: (err, _) => RkEmptyState(
            icon: AppIcons.alert,
            title: 'Could not load day ledger',
            message: err.toString(),
            actionLabel: AppStrings.retry,
            onAction: () => refreshAllLedgerData(ref),
            isError: true,
          ),
          data: (day) {
            final orders = applyOfflineOrderOverlay(
              day.orders ?? const [],
              queueItems,
              filterDate: selectedDate,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (day.duplicateNotice != null) ...[
                  RkCard(
                    borderColor: c.warningInk,
                    padding: const EdgeInsets.all(12),
                    onTap: () =>
                        _showDuplicateReviewSheet(context, day, day.duplicateNotice!),
                    child: Row(
                      children: [
                        Icon(AppIcons.info, color: c.warningInk, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            day.duplicateNotice!.message,
                            style: typ.label,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('Review', style: typ.label.copyWith(color: c.violet)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                _DayTallyCard(
                  day: day,
                  resolvingMissing: _resolvingMissing,
                  onReviewOrders: () {
                    final ctx = _ordersSectionKey.currentContext;
                    if (ctx != null) {
                      Scrollable.ensureVisible(
                        ctx,
                        duration: const Duration(milliseconds: 240),
                      );
                    }
                  },
                  onResolveBulk: () async {
                    if (_resolvingMissing) return;
                    setState(() => _resolvingMissing = true);
                    final cid = _clientIdForDate(day.date);
                    try {
                      await ref.read(ordersRepositoryProvider).resolveMissing(
                            day.date,
                            clientId: cid,
                          );
                      _resolveClientId = null;
                      refreshAllLedgerData(ref);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Reconciled missing payout with day entry'),
                          ),
                        );
                      }
                    } on ApiException catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.detail)),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _resolvingMissing = false);
                    }
                  },
                  onEditDayTotal: () => showEndDutySheet(context, day: day),
                  onAddDayEntry: () => showAddEntrySheet(context, initialTab: 0),
                ),
                const SizedBox(height: 10),
                _DayKmCard(day: day),
                const SizedBox(height: 10),
                _DayFuelCard(day: day),
                const SizedBox(height: 14),
                Row(
                  key: _ordersSectionKey,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text('Orders (${orders.length})', style: typ.subtitle),
                    ),
                    const SizedBox(width: 8),
                    RkButton(
                      label: AppStrings.addOrderTitle,
                      icon: AppIcons.add,
                      variant: RkButtonVariant.calm,
                      compact: true,
                      fullWidth: false,
                      onPressed: () =>
                          showAddOrderSheet(context, initialDate: selectedDate),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (orders.isEmpty)
                  RkCard(
                    child: Column(
                      children: [
                        if (event != null) ...[
                          Icon(AppIcons.bike, size: 28, color: c.flame),
                          const SizedBox(height: 6),
                          Text(
                            'Holiday road awaits — log your first festive trip!',
                            textAlign: TextAlign.center,
                            style: typ.subtitle.copyWith(
                              fontFamily: event.displayFontFamily,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          'No individual orders logged for this day yet.',
                          textAlign: TextAlign.center,
                          style: typ.body.copyWith(color: c.textMuted),
                        ),
                        const SizedBox(height: 10),
                        RkButton(
                          label: 'Add Day Entry instead',
                          variant: RkButtonVariant.outline,
                          compact: true,
                          fullWidth: false,
                          onPressed: () => showAddEntrySheet(context, initialTab: 0),
                        ),
                      ],
                    ),
                  )
                else
                  ...orders.map(
                    (o) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _OrderTileRow(
                        order: o,
                        onTap: () => showAddOrderSheet(context, editingOrder: o),
                        onDelete: () => _deleteOrder(o),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (recentDaysAsync.valueOrNull != null &&
            recentDaysAsync.valueOrNull!.items.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Recent Days', style: typ.subtitle),
          const SizedBox(height: 8),
          ...recentDaysAsync.valueOrNull!.items
              .where((d) =>
                  (d.earningsPaise ?? 0) > 0 ||
                  (d.ordersCount ?? 0) > 0 ||
                  d.dayKm != null ||
                  (d.spendPaise ?? 0) > 0)
              .take(7)
              .map(
                (d) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RkListTile(
                    title: IstDateHelper.formatFriendlyDate(d.date),
                    subtitle: '${d.ordersCount} orders • ${d.tally.badgeLabel}'
                        '${d.dayKm != null ? ' • ${d.dayKm} km' : ''}',
                    amountText: MoneyFormatter.formatInr(
                      d.earningsPaise ?? 0,
                      showPlusSign: true,
                    ),
                    amountColor: c.incomeInk,
                    icon: AppIcons.calendar,
                    iconColor: c.violet,
                    onTap: () => onSelectDate(d.date),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _DayTallyCard extends StatelessWidget {
  final DayMetricsOut day;
  final bool resolvingMissing;
  final VoidCallback onResolveBulk;
  final VoidCallback onReviewOrders;
  final VoidCallback onEditDayTotal;
  final VoidCallback onAddDayEntry;

  const _DayTallyCard({
    required this.day,
    required this.resolvingMissing,
    required this.onResolveBulk,
    required this.onReviewOrders,
    required this.onEditDayTotal,
    required this.onAddDayEntry,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final typ = context.rkType;
    final t = day.tally;
    final showBadge = t.status != 'day_entry_only' && t.status != 'no_data';
    final badgeTone = switch (t.status) {
      'matched' => RkBadgeTone.income,
      'missing' => RkBadgeTone.warning,
      'check' => RkBadgeTone.danger,
      'open' => RkBadgeTone.violet,
      _ => RkBadgeTone.neutral,
    };

    return RkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.status == 'day_entry_only' ? 'Day Summary' : 'Day Tally',
                      style: typ.subtitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${MoneyFormatter.formatInr(day.earningsPaise ?? 0)} (${day.earningsSource == 'day_entry' ? 'Zomato day entry' : (day.earningsSource == 'orders' ? 'from live orders' : 'no earnings yet')})',
                      style: typ.caption,
                    ),
                  ],
                ),
              ),
              if (showBadge)
                RkBadge(
                  label: t.badgeLabel ?? 'No entries',
                  tone: badgeTone,
                ),
            ],
          ),
          if (t.tallyNote != null && t.tallyNote!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(t.tallyNote!, style: typ.caption),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (t.status == 'day_entry_only')
                Text(
                  'Day entry: ${t.dayEntryOrdersCount ?? 0} orders (${MoneyFormatter.formatInr(t.dayEntryOrderEarningsPaise ?? 0)})',
                  style: typ.label.copyWith(color: c.textPrimary),
                )
              else ...[
                Text(
                  'Orders logged: ${t.ordersCountSum ?? 0} (${MoneyFormatter.formatInr(t.ordersPayoutSumPaise ?? 0)})',
                  style: typ.caption,
                ),
                Text(
                  'Day entry: ${t.dayEntryOrdersCount ?? 0} (${MoneyFormatter.formatInr(t.dayEntryOrderEarningsPaise ?? 0)})',
                  style: typ.caption,
                ),
              ],
            ],
          ),
          if (t.status == 'open') ...[
            const SizedBox(height: 10),
            RkButton(
              label: 'Close day to compare with Zomato total',
              icon: AppIcons.stop,
              variant: RkButtonVariant.calm,
              compact: true,
              onPressed: onEditDayTotal,
            ),
          ] else if (t.status == 'day_entry_only' || t.status == 'matched') ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: RkButton(
                label: 'Edit day total',
                icon: AppIcons.edit,
                variant: RkButtonVariant.outline,
                compact: true,
                fullWidth: false,
                onPressed: onEditDayTotal,
              ),
            ),
          ] else if ((t.canResolveMissing == true) ||
              t.status == 'check' ||
              t.status == 'missing') ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (t.canResolveMissing == true && t.status == 'missing')
                  RkButton(
                    label: t.actionLabel ??
                        'Add missing (${MoneyFormatter.formatInr(t.missingPayoutPaise ?? 0)})',
                    icon: AppIcons.magic,
                    loading: resolvingMissing,
                    compact: true,
                    fullWidth: false,
                    onPressed: resolvingMissing ? null : onResolveBulk,
                  ),
                if (t.status == 'check')
                  RkButton(
                    label: 'Review orders',
                    icon: AppIcons.list,
                    variant: RkButtonVariant.outline,
                    compact: true,
                    fullWidth: false,
                    onPressed: onReviewOrders,
                  ),
                RkButton(
                  label: 'Edit day total',
                  icon: AppIcons.edit,
                  variant: RkButtonVariant.outline,
                  compact: true,
                  fullWidth: false,
                  onPressed: onEditDayTotal,
                ),
              ],
            ),
          ] else if (t.status == 'no_data') ...[
            const SizedBox(height: 10),
            RkButton(
              label: 'Add Day Entry (missed logging orders)',
              variant: RkButtonVariant.outline,
              compact: true,
              onPressed: onAddDayEntry,
            ),
          ],
        ],
      ),
    );
  }
}

class _DayKmCard extends StatelessWidget {
  final DayMetricsOut day;

  const _DayKmCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final t = context.rkType;
    final prodPct = double.tryParse(day.productiveKmPercent ?? '');
    return RkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text('Distance & Dead KM', style: t.subtitle)),
              if (prodPct != null) ...[
                const SizedBox(width: 8),
                RkBadge(
                  label: '${prodPct.toStringAsFixed(0)}% productive',
                  tone: RkBadgeTone.income,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _DayStat('Order km', '${day.orderKm} km'),
              _DayStat('Day km (odo)', day.dayKm != null ? '${day.dayKm} km' : '--'),
              _DayStat('Dead km', day.deadKm != null ? '${day.deadKm} km' : '--'),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayFuelCard extends StatelessWidget {
  final DayMetricsOut day;

  const _DayFuelCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final f = day.fuel;
    final confLabel = switch (f.confidence) {
      'verified' => 'Verified',
      'estimated' => 'Estimated',
      _ => 'Need 2 full fills',
    };
    final confTone = switch (f.confidence) {
      'verified' => RkBadgeTone.income,
      'estimated' => RkBadgeTone.warning,
      _ => RkBadgeTone.neutral,
    };

    return RkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text('Day Efficiency & Fuel Used', style: t.subtitle)),
              const SizedBox(width: 8),
              RkBadge(label: confLabel, tone: confTone),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _DayStat(
                'Earnings / km',
                day.earningsPerKmPaise != null
                    ? MoneyFormatter.formatInr(day.earningsPerKmPaise!, showDecimals: true)
                    : '--',
                accent: c.incomeInk,
              ),
              _DayStat(
                'Fuel used',
                f.fuelUsedCostPaise != null
                    ? '${MoneyFormatter.formatInr(f.fuelUsedCostPaise!)} (${f.litres ?? '0'} L)'
                    : '--',
                accent: c.spendInk,
              ),
              _DayStat(
                'Income after fuel',
                day.incomeAfterFuelPaise != null
                    ? MoneyFormatter.formatInr(day.incomeAfterFuelPaise!, showPlusSign: true)
                    : '--',
                accent: c.incomeInk,
              ),
            ],
          ),
          if (f.dayMileageKmL != null || day.payPerOrderKmPaise != null) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (f.dayMileageKmL != null) 'Day mileage: ${f.dayMileageKmL} km/l',
                if (day.payPerOrderKmPaise != null)
                  'Pay / order-km: ${MoneyFormatter.formatInr(day.payPerOrderKmPaise!, showDecimals: true)}',
              ].join('  •  '),
              style: t.caption,
            ),
          ],
        ],
      ),
    );
  }
}

class _DayStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _DayStat(this.label, this.value, {this.accent});

  @override
  Widget build(BuildContext context) {
    final t = context.rkType;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.caption),
          const SizedBox(height: 2),
          Text(
            value,
            style: t.tabularMetric.copyWith(fontSize: 13.5, color: accent),
          ),
        ],
      ),
    );
  }
}

class _OrderTileRow extends StatelessWidget {
  final OrderOut order;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _OrderTileRow({
    required this.order,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final dt = DateTime.tryParse(order.orderedAt)?.toLocal();
    final timeStr = dt != null
        ? '${dt.hour % 12 == 0 ? 12 : dt.hour % 12}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}'
        : '';

    final details = <String>[
      if (order.kind != 'bulk' &&
          order.orderCount > 1 &&
          order.perOrderPaise != null)
        '${MoneyFormatter.formatInr(order.perOrderPaise!)}/order',
      if ((double.tryParse(order.orderKm) ?? 0) > 0)
        order.kmMode == 'total'
            ? '${order.orderKm} km'
            : '${order.pickupKm}+${order.dropKm}=${order.orderKm} km',
      if (order.payPerKmPaise != null)
        '${MoneyFormatter.formatInr(order.payPerKmPaise!, showDecimals: true)}/km',
      if (order.restaurant != null) order.restaurant!,
      if (order.note != null) order.note!,
    ];

    final badge = order.kind == 'bulk'
        ? RkBadge(label: '${order.orderCount} bulk')
        : order.orderCount > 1
            ? RkBadge(label: '×${order.orderCount}', tone: RkBadgeTone.violet)
            : order.isLowPay == true
                ? const RkBadge(label: 'Low pay/km', tone: RkBadgeTone.warning)
                : null;

    return RkListTile(
      title: order.restaurant?.isNotEmpty == true
          ? order.restaurant!
          : (order.kind == 'bulk'
              ? 'Bulk entry (${order.orderCount} orders)'
              : (order.orderCount > 1
                  ? '${order.orderCount}-order trip'
                  : 'Single order')),
      subtitle: details.isNotEmpty ? details.join(' • ') : 'Order logged',
      amountText: MoneyFormatter.formatInr(order.totalPaise, showPlusSign: true),
      secondaryRightText: timeStr.isNotEmpty ? timeStr : null,
      amountColor: c.incomeInk,
      icon: AppIcons.parcel,
      iconColor: order.orderCount > 1 ? c.violet : c.incomeInk,
      badge: badge,
      onTap: onTap,
      onEdit: onTap,
      onDelete: onDelete,
    );
  }
}

class _IncomeAnalyticsSection extends StatefulWidget {
  final IncomeAnalysisOut analysis;
  final ReportFuelSummary? fuelSummary;

  const _IncomeAnalyticsSection({
    required this.analysis,
    this.fuelSummary,
  });

  @override
  State<_IncomeAnalyticsSection> createState() => _IncomeAnalyticsSectionState();
}

class _IncomeAnalyticsSectionState extends State<_IncomeAnalyticsSection> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final analysis = widget.analysis;
    final fuelSummary = widget.fuelSummary;
    final changeNum = double.tryParse(analysis.changePercent ?? '');
    final isUp = (changeNum ?? 0) >= 0;

    final totalOrdersPaise = analysis.dailySeries.fold<int>(
      0,
      (s, p) => s + p.orderEarningsPaise,
    );
    final totalIncPaise = analysis.dailySeries.fold<int>(
      0,
      (s, p) => s + p.incentivePaise,
    );
    final totalTipsPaise = analysis.dailySeries.fold<int>(
      0,
      (s, p) => s + p.tipsPaise,
    );

    final maxRupees = analysis.dailySeries.fold<double>(
      100,
      (m, p) => (p.totalPaise / 100.0) > m ? (p.totalPaise / 100.0) : m,
    );
    final todayStr = IstDateHelper.todayIstString();
    final touchedPt = (_touchedIndex >= 0 &&
            _touchedIndex < analysis.dailySeries.length)
        ? analysis.dailySeries[_touchedIndex]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          analysis.period == 'week'
                              ? 'This week (${IstDateHelper.formatFriendlyDate(analysis.fromDate)} – ${IstDateHelper.formatFriendlyDate(analysis.toDate)})'
                              : 'This month (${IstDateHelper.formatFriendlyDate(analysis.fromDate)} – ${IstDateHelper.formatFriendlyDate(analysis.toDate)})',
                          style: t.caption,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          MoneyFormatter.formatInr(analysis.totalIncomePaise),
                          style: t.tabularHero.copyWith(
                            fontSize: 26,
                            color: c.incomeInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (changeNum != null)
                    RkBadge(
                      label: '${changeNum.abs().toStringAsFixed(0)}%',
                      icon: isUp ? AppIcons.arrowUp : AppIcons.arrowDown,
                      tone: isUp ? RkBadgeTone.income : RkBadgeTone.danger,
                    ),
                ],
              ),
              if (touchedPt != null) ...[
                const SizedBox(height: 8),
                RkBadge(
                  label:
                      '${IstDateHelper.formatFriendlyDate(touchedPt.date)} • ${MoneyFormatter.formatInr(touchedPt.totalPaise)}',
                  tone: RkBadgeTone.violet,
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 180,
                child: BarChart(
                  BarChartData(
                    maxY: maxRupees * 1.25,
                    borderData: RkChartTheme.border(),
                    gridData: RkChartTheme.grid(c),
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchCallback: (event, response) {
                        if (event is FlTapUpEvent && response?.spot != null) {
                          final idx = response!.spot!.touchedBarGroupIndex;
                          setState(() {
                            _touchedIndex = _touchedIndex == idx ? -1 : idx;
                          });
                        }
                      },
                      touchTooltipData: BarTouchTooltipData(
                        tooltipPadding: EdgeInsets.zero,
                        tooltipMargin: 4,
                        getTooltipColor: (_) => Colors.transparent,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final pt = analysis.dailySeries[group.x];
                          final isToday = pt.date == todayStr;
                          return BarTooltipItem(
                            MoneyFormatter.formatInr(pt.totalPaise),
                            t.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isToday ? c.violet : c.textPrimary,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (val, _) {
                            final idx = val.toInt();
                            if (idx < 0 || idx >= analysis.dailySeries.length) {
                              return const SizedBox.shrink();
                            }
                            final pt = analysis.dailySeries[idx];
                            final d = DateTime.tryParse(pt.date);
                            if (d == null) return const SizedBox.shrink();
                            final isToday = pt.date == todayStr;
                            final isFuture = pt.date.compareTo(todayStr) > 0;
                            if (analysis.period == 'week') {
                              const wd = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                              return Text(
                                wd[d.weekday - 1],
                                style: t.caption.copyWith(
                                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                                  color: isToday
                                      ? c.violet
                                      : (isFuture
                                          ? c.textMuted.withValues(alpha: 0.5)
                                          : c.textMuted),
                                ),
                              );
                            }
                            if (d.day == 1 || d.day % 5 == 0) {
                              return Text(
                                '${d.day}',
                                style: t.caption.copyWith(
                                  color: isToday ? c.violet : c.textMuted,
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(analysis.dailySeries.length, (i) {
                      final pt = analysis.dailySeries[i];
                      final isToday = pt.date == todayStr;
                      final isFuture = pt.date.compareTo(todayStr) > 0;
                      final showTooltip = (analysis.period == 'week' && pt.totalPaise > 0) ||
                          _touchedIndex == i;
                      return BarChartGroupData(
                        x: i,
                        showingTooltipIndicators: showTooltip ? const [0] : const [],
                        barRods: [
                          RkChartTheme.dayBarRod(
                            c: c,
                            y: pt.totalPaise / 100.0,
                            isToday: isToday || _touchedIndex == i,
                            isFuture: isFuture,
                            width: analysis.period == 'week' ? 22 : 6,
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Where it came from', style: t.subtitle),
              const SizedBox(height: 10),
              _SplitBarRow(
                label: 'Order earnings',
                amountPaise: totalOrdersPaise,
                percentStr: analysis.splitPercentages.orderEarnings,
                color: c.incomeInk,
              ),
              const SizedBox(height: 8),
              _SplitBarRow(
                label: 'Incentives',
                amountPaise: totalIncPaise,
                percentStr: analysis.splitPercentages.incentive,
                color: c.violet,
              ),
              const SizedBox(height: 8),
              _SplitBarRow(
                label: 'Tips',
                amountPaise: totalTipsPaise,
                percentStr: analysis.splitPercentages.tips,
                color: c.goldInk,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _EfficiencyTile(
              label: 'Per order',
              value: analysis.perOrderPaise == null
                  ? '—'
                  : MoneyFormatter.formatInr(analysis.perOrderPaise!),
            ),
            const SizedBox(width: 8),
            _EfficiencyTile(
              label: 'Per hour',
              value: analysis.perHourPaise == null
                  ? '—'
                  : MoneyFormatter.formatInr(analysis.perHourPaise!),
            ),
            const SizedBox(width: 8),
            _EfficiencyTile(
              label: 'Best weekday',
              value: analysis.bestWeekday == null
                  ? '—'
                  : analysis.bestWeekday!.weekdayName.substring(0, 3),
              sub: analysis.bestWeekday == null
                  ? null
                  : 'avg ${MoneyFormatter.formatInr(analysis.bestWeekday!.averageIncomePaise)}',
            ),
          ],
        ),
        if (analysis.earningsPerKmPaise != null ||
            analysis.payPerOrderKmPaise != null ||
            analysis.bestTimeSlot != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              if (analysis.earningsPerKmPaise != null) ...[
                _EfficiencyTile(
                  label: 'Earnings / km',
                  value: MoneyFormatter.formatInr(
                    analysis.earningsPerKmPaise!,
                    showDecimals: true,
                  ),
                  sub: 'Based on ${analysis.kmCoverageDays} of ${analysis.totalLoggedDays} days',
                ),
                const SizedBox(width: 8),
              ],
              if (analysis.payPerOrderKmPaise != null) ...[
                _EfficiencyTile(
                  label: 'Pay / order-km',
                  value: MoneyFormatter.formatInr(
                    analysis.payPerOrderKmPaise!,
                    showDecimals: true,
                  ),
                  sub: analysis.productiveKmPercent != null
                      ? '${analysis.productiveKmPercent}% productive'
                      : null,
                ),
                const SizedBox(width: 8),
              ],
              if (analysis.bestTimeSlot != null)
                _EfficiencyTile(
                  label: 'Best slot',
                  value: analysis.bestTimeSlot!.label,
                  sub:
                      '${MoneyFormatter.formatInr(analysis.bestTimeSlot!.earningsPaise)} (${analysis.bestTimeSlot!.ordersCount} ord)',
                ),
            ],
          ),
        ],
        if ((analysis.hourlySlots?.isNotEmpty ?? false)) ...[
          const SizedBox(height: 12),
          RkCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Earnings by Time Slot', style: t.subtitle),
                const SizedBox(height: 8),
                ...analysis.hourlySlots!.take(5).map((slot) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${slot.label} (${slot.ordersCount} orders)', style: t.body),
                        Text(
                          MoneyFormatter.formatInr(slot.earningsPaise),
                          style: t.tabularMetric.copyWith(color: c.incomeInk),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        if (fuelSummary != null && fuelSummary.incomeAfterFuelPaise != null) ...[
          const SizedBox(height: 8),
          RkListTile(
            title: 'Income after fuel (est.)',
            subtitle:
                'Based on ${fuelSummary.kmCoverageDays} of ${fuelSummary.totalLoggedDays} days with odometer',
            amountText: MoneyFormatter.formatInr(
              fuelSummary.incomeAfterFuelPaise!,
              showPlusSign: true,
            ),
            amountColor: c.incomeInk,
            icon: AppIcons.fuel,
            iconColor: c.incomeInk,
          ),
        ],
        if ((analysis.orderMix?.isNotEmpty ?? false)) ...[
          const SizedBox(height: 12),
          RkCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.orderMixTitle, style: t.subtitle),
                const SizedBox(height: 2),
                Text('Share of trips in this period', style: t.caption),
                if (analysis.orderMixInsight != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    analysis.orderMixInsight!,
                    style: t.label.copyWith(color: c.incomeInk),
                  ),
                ],
                const SizedBox(height: 10),
                ...analysis.orderMix!.map((mix) {
                  final share = (double.tryParse(mix.sharePercent) ?? 0).clamp(0.0, 100.0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${mix.label} (×${mix.orderCount}) • ${mix.tripsCount} trips (${share.toStringAsFixed(0)}%)',
                              style: t.label,
                            ),
                            Text(
                              '${MoneyFormatter.formatInr(mix.avgPayoutPerOrderPaise)}/ord',
                              style: t.tabularMetric.copyWith(color: c.incomeInk),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            '${MoneyFormatter.formatInr(mix.avgPayoutPerTripPaise)}/trip',
                            if (mix.avgPayPerKmPaise != null)
                              '${MoneyFormatter.formatInr(mix.avgPayPerKmPaise!, showDecimals: true)}/km',
                            '${mix.ordersCount} orders total',
                          ].join(' • '),
                          style: t.caption,
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: context.rkRadii.pillRadius,
                          child: LinearProgressIndicator(
                            value: share / 100.0,
                            minHeight: 7,
                            backgroundColor: c.surfaceRaised,
                            color: c.violet,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SplitBarRow extends StatelessWidget {
  final String label;
  final int amountPaise;
  final String percentStr;
  final Color color;

  const _SplitBarRow({
    required this.label,
    required this.amountPaise,
    required this.percentStr,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final pct = (double.tryParse(percentStr) ?? 0).clamp(0.0, 100.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: t.label),
            Text(
              '${MoneyFormatter.formatInr(amountPaise)} (${pct.toStringAsFixed(0)}%)',
              style: t.tabularMetric.copyWith(fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: context.rkRadii.pillRadius,
          child: LinearProgressIndicator(
            value: pct / 100.0,
            minHeight: 7,
            backgroundColor: c.surfaceRaised,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _EfficiencyTile extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;

  const _EfficiencyTile({
    required this.label,
    required this.value,
    this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.rkType;
    return Expanded(
      child: RkCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.caption),
            const SizedBox(height: 4),
            Text(value, style: t.tabularMetric.copyWith(fontSize: 15)),
            if (sub != null)
              Text(
                sub!,
                style: t.caption,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}
