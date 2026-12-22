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
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/events/event_controller.dart';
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
        titleSpacing: 12,
        title: const Text(
          AppStrings.navIncome,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            visualDensity: VisualDensity.compact,
            onPressed: () => showExportReportSheet(context),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment(value: 'day', label: Text('Day')),
                  ButtonSegment(value: 'week', label: Text('Week')),
                  ButtonSegment(value: 'month', label: Text('Month')),
                ],
                selected: {viewMode},
                onSelectionChanged: (sel) {
                  final next = sel.first;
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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  children: [
                    analysisAsync.when(
                      loading: () => const AnalyticsCardSkeleton(chartHeight: 160),
                      error: (err, _) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Expanded(child: Text(err.toString())),
                              TextButton(
                                onPressed: () => refreshAllLedgerData(ref),
                                child: const Text(AppStrings.retry),
                              ),
                            ],
                          ),
                        ),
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
                        Text(
                          'Day Summaries',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        TextButton.icon(
                          onPressed: () => showAddEntrySheet(context, initialTab: 0),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add day entry'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: DateFilterRange.values.map((r) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: range == r,
                              label: Text(_rangeLabel(r)),
                              onSelected: (_) {
                                ref.read(incomeRangeProvider.notifier).state = r;
                                if (r == DateFilterRange.last7Days) {
                                  ref.read(reportPeriodProvider.notifier).state = 'week';
                                  ref.read(earningsViewModeProvider.notifier).state = 'week';
                                } else if (r == DateFilterRange.thisMonth) {
                                  ref.read(reportPeriodProvider.notifier).state = 'month';
                                  ref.read(earningsViewModeProvider.notifier).state = 'month';
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    listAsync.when(
                      loading: () => const ListSkeletonView(count: 3),
                      error: (err, _) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Text(err.toString(), textAlign: TextAlign.center),
                              const SizedBox(height: 8),
                              FilledButton(
                                onPressed: () => refreshAllLedgerData(ref),
                                child: const Text(AppStrings.retry),
                              ),
                            ],
                          ),
                        ),
                      ),
                      data: (data) {
                        final items = applyOfflineIncomeOverlay(data.items, queueItems);
                        if (items.isEmpty) {
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.trending_up_outlined,
                                    size: 48,
                                    color: AppColors.successGreen,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    AppStrings.incomeEmptyTitle,
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    AppStrings.incomeEmptyBody,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: () => showAddEntrySheet(context, initialTab: 0),
                                    icon: const Icon(Icons.add),
                                    label: const Text('Add day entry'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final grouped = _groupByDate(items);
                        return Column(
                          children: grouped.entries.map((entry) {
                            final daySum = entry.value.fold<int>(
                              0,
                              (s, item) => s + item.totalPaise,
                            );
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Card(
                                child: Padding(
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
                                              style: const TextStyle(fontWeight: FontWeight.w700),
                                            ),
                                            Row(
                                              children: [
                                                Text(
                                                  MoneyFormatter.formatInr(daySum, showPlusSign: true),
                                                  style: AppTheme.tabularAmountStyle.copyWith(
                                                    color: AppColors.successGreen,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(Icons.chevron_right, size: 18),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Divider(height: 16),
                                      ...entry.value.map((inc) {
                                        final isPending = inc.id.startsWith('offline-') ||
                                            pendingIds.contains(inc.id);
                                        return ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Row(
                                            children: [
                                              Text(
                                                MoneyFormatter.formatInr(
                                                  inc.totalPaise,
                                                  showPlusSign: true,
                                                ),
                                                style: AppTheme.tabularAmountStyle.copyWith(
                                                  color: AppColors.successGreen,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              if (isPending) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.amber.withValues(alpha: 0.18),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    'Pending sync',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: Colors.amber.shade900,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          subtitle: Text(_incomeSubtitle(inc)),
                                          trailing: const Icon(Icons.chevron_right),
                                          onTap: () => showAddEntrySheet(
                                            context,
                                            editingIncome: inc,
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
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
    final t = day.tally;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Duplicate entries on ${IstDateHelper.formatFriendlyDate(notice.entryDate)}',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Kept latest: ${MoneyFormatter.formatInr(day.earningsPaise ?? 0)} (${t.dayEntryOrdersCount ?? 0} orders, ${day.hoursWorked ?? '0'}h)',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.successGreen),
              ),
              const SizedBox(height: 10),
              const Text(
                'Archived older copies (tap one to switch back if needed):',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ...(notice.items ?? const []).map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    title: Text(
                      MoneyFormatter.formatInr(item.totalPaise),
                      style: AppTheme.tabularAmountStyle,
                    ),
                    subtitle: Text('${item.ordersCount} orders • ${item.hoursWorked}h'),
                    trailing: OutlinedButton(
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
                      child: const Text('Use this'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  try {
                    await ref.read(ordersRepositoryProvider).acknowledgeDuplicateBanner(
                          notice.entryDate,
                        );
                    refreshAllLedgerData(ref);
                  } catch (_) {}
                },
                child: const Text('Keep current & dismiss'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        // Date switcher
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  onPressed: () => onSelectDate(prevStr),
                  icon: const Icon(Icons.chevron_left),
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
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next day',
                  onPressed: canGoNext ? () => onSelectDate(nextStr) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        dayAsync.when(
          loading: () => const ListSkeletonView(count: 3),
          error: (err, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(child: Text(err.toString())),
                  TextButton(
                    onPressed: () => refreshAllLedgerData(ref),
                    child: const Text(AppStrings.retry),
                  ),
                ],
              ),
            ),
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
                  Card(
                    color: Colors.amber.withValues(alpha: 0.14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: Colors.amber.shade700.withValues(alpha: 0.45)),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _showDuplicateReviewSheet(context, day, day.duplicateNotice!),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.amber.shade800),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                day.duplicateNotice!.message,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text('Review', style: TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                // 1. Tally card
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
                          const SnackBar(content: Text('Reconciled missing payout with day entry')),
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
                // 2. Km card
                _DayKmCard(day: day),
                const SizedBox(height: 10),
                // 3. Fuel & Profit card
                _DayFuelCard(day: day),
                const SizedBox(height: 14),
                Row(
                  key: _ordersSectionKey,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Orders (${orders.length})',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => showAddOrderSheet(context, initialDate: selectedDate),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text(AppStrings.addOrderTitle),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (orders.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          if (ref.watch(activeEventProvider) != null) ...[
                            Icon(
                              Icons.delivery_dining_outlined,
                              size: 30,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Holiday road awaits — log your first festive trip!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: ref.watch(activeEventProvider)?.displayFontFamily,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          const Text(
                            'No individual orders logged for this day yet.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => showAddEntrySheet(context, initialTab: 0),
                            child: const Text('Add Day Entry instead'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...orders.map(
                    (o) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _OrderTileCard(
                        order: o,
                        onTap: () => showAddOrderSheet(context, editingOrder: o),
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
          Text(
            'Recent Days',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ...recentDaysAsync.valueOrNull!.items
              .where((d) =>
                  (d.earningsPaise ?? 0) > 0 ||
                  (d.ordersCount ?? 0) > 0 ||
                  d.dayKm != null ||
                  (d.spendPaise ?? 0) > 0)
              .take(7)
              .map(
                (d) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          IstDateHelper.formatFriendlyDate(d.date),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          MoneyFormatter.formatInr(d.earningsPaise ?? 0, showPlusSign: true),
                          style: AppTheme.tabularAmountStyle.copyWith(
                            color: AppColors.successGreen,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      '${d.ordersCount} orders • ${d.tally.badgeLabel}'
                      '${d.dayKm != null ? ' • ${d.dayKm} km' : ''}',
                    ),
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
    final t = day.tally;
    final showBadge = t.status != 'day_entry_only' && t.status != 'no_data';
    final badgeColor = switch (t.status) {
      'matched' => AppColors.successGreen,
      'missing' => Colors.amber.shade800,
      'check' => AppColors.negativeRed,
      'open' => AppColors.primaryRed,
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${MoneyFormatter.formatInr(day.earningsPaise ?? 0)} (${day.earningsSource == 'day_entry' ? 'Zomato day entry' : (day.earningsSource == 'orders' ? 'from live orders' : 'no earnings yet')})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (showBadge)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      t.badgeLabel ?? 'No entries',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: badgeColor),
                    ),
                  ),
              ],
            ),
            if (t.tallyNote != null && t.tallyNote!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(t.tallyNote!, style: Theme.of(context).textTheme.bodySmall),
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
                  )
                else ...[
                  Text('Orders logged: ${t.ordersCountSum ?? 0} (${MoneyFormatter.formatInr(t.ordersPayoutSumPaise ?? 0)})'),
                  Text('Day entry: ${t.dayEntryOrdersCount ?? 0} (${MoneyFormatter.formatInr(t.dayEntryOrderEarningsPaise ?? 0)})'),
                ],
              ],
            ),
            if (t.status == 'open') ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onEditDayTotal,
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('Close day to compare with Zomato total'),
              ),
            ] else if (t.status == 'day_entry_only' || t.status == 'matched') ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: onEditDayTotal,
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('Edit day total'),
                ),
              ),
            ] else if ((t.canResolveMissing == true) || t.status == 'check' || t.status == 'missing') ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (t.canResolveMissing == true && t.status == 'missing')
                    FilledButton.tonalIcon(
                      onPressed: resolvingMissing ? null : onResolveBulk,
                      icon: resolvingMissing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_fix_high_outlined, size: 17),
                      label: Text(
                        t.actionLabel ??
                            'Add missing (${MoneyFormatter.formatInr(t.missingPayoutPaise ?? 0)})',
                      ),
                    ),
                  if (t.status == 'check')
                    OutlinedButton.icon(
                      onPressed: onReviewOrders,
                      icon: const Icon(Icons.list_alt_outlined, size: 17),
                      label: const Text('Review orders'),
                    ),
                  OutlinedButton.icon(
                    onPressed: onEditDayTotal,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit day total'),
                  ),
                ],
              ),
            ] else if (t.status == 'no_data') ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: onAddDayEntry,
                child: const Text('Add Day Entry (missed logging orders)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayKmCard extends StatelessWidget {
  final DayMetricsOut day;

  const _DayKmCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final prodPct = double.tryParse(day.productiveKmPercent ?? '');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('Distance & Dead KM', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
                if (prodPct != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${prodPct.toStringAsFixed(0)}% productive',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.successGreen,
                      fontSize: 12.5,
                    ),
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
      ),
    );
  }
}

class _DayFuelCard extends StatelessWidget {
  final DayMetricsOut day;

  const _DayFuelCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final f = day.fuel;
    final confLabel = switch (f.confidence) {
      'verified' => 'Verified',
      'estimated' => 'Estimated',
      _ => 'Need 2 full fills',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('Day Efficiency & Fuel Used', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: (f.confidence == 'verified' ? AppColors.successGreen : AppColors.warmAmber)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    confLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: f.confidence == 'verified'
                          ? AppColors.successGreen
                          : AppColors.warmAmber,
                    ),
                  ),
                ),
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
                  accent: AppColors.successGreen,
                ),
                _DayStat(
                  'Fuel used',
                  f.fuelUsedCostPaise != null
                      ? '${MoneyFormatter.formatInr(f.fuelUsedCostPaise!)} (${f.litres ?? '0'} L)'
                      : '--',
                  accent: AppColors.negativeRed,
                ),
                _DayStat(
                  'Income after fuel',
                  day.incomeAfterFuelPaise != null
                      ? MoneyFormatter.formatInr(day.incomeAfterFuelPaise!, showPlusSign: true)
                      : '--',
                  accent: AppColors.successGreen,
                ),
              ],
            ),
            if (f.dayMileageKmL != null || day.payPerOrderKmPaise != null) ...[
              const SizedBox(height: 6),
              Text(
                [
                  if (f.dayMileageKmL != null) 'Day mileage: ${f.dayMileageKmL} km/l',
                  if (day.payPerOrderKmPaise != null)
                    'Pay / order-km: ${MoneyFormatter.formatInr(day.payPerOrderKmPaise!, showDecimals: true)}',
                ].join('  •  '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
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
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTheme.tabularAmountStyle.copyWith(fontSize: 13.5, color: accent),
          ),
        ],
      ),
    );
  }
}

class _OrderTileCard extends StatelessWidget {
  final OrderOut order;
  final VoidCallback onTap;

  const _OrderTileCard({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.tryParse(order.orderedAt)?.toLocal();
    final timeStr = dt != null
        ? '${dt.hour % 12 == 0 ? 12 : dt.hour % 12}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}'
        : '';
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Row(
          children: [
            Text(
              MoneyFormatter.formatInr(order.totalPaise, showPlusSign: true),
              style: AppTheme.tabularAmountStyle.copyWith(
                color: AppColors.successGreen,
                fontSize: 16,
              ),
            ),
            if (order.kind != 'bulk' && order.orderCount > 1) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '×${order.orderCount}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Text(timeStr, style: Theme.of(context).textTheme.bodySmall),
            if (order.kind == 'bulk') ...[
              const SizedBox(width: 6),
              Chip(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                label: Text('${order.orderCount} bulk', style: const TextStyle(fontSize: 11)),
              ),
            ] else if (order.isLowPay == true) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('Low pay/km', style: TextStyle(fontSize: 10.5)),
              ),
            ],
          ],
        ),
        subtitle: Text(
          [
            if (order.kind != 'bulk' &&
                order.orderCount > 1 &&
                order.perOrderPaise != null)
              '${MoneyFormatter.formatInr(order.perOrderPaise!)}/order',
            if ((double.tryParse(order.orderKm) ?? 0) > 0)
              order.kmMode == 'total'
                  ? '${order.orderKm} km total'
                  : '${order.pickupKm} + ${order.dropKm} = ${order.orderKm} km',
            if (order.payPerKmPaise != null)
              '${MoneyFormatter.formatInr(order.payPerKmPaise!, showDecimals: true)}/km',
            if (order.restaurant != null) order.restaurant!,
            if (order.note != null) order.note!,
          ].join(' • '),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _IncomeAnalyticsSection extends StatelessWidget {
  final IncomeAnalysisOut analysis;
  final ReportFuelSummary? fuelSummary;

  const _IncomeAnalyticsSection({
    required this.analysis,
    this.fuelSummary,
  });

  @override
  Widget build(BuildContext context) {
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          analysis.period == 'week'
                              ? 'This week (${IstDateHelper.formatFriendlyDate(analysis.fromDate)} – ${IstDateHelper.formatFriendlyDate(analysis.toDate)})'
                              : 'This month (${IstDateHelper.formatFriendlyDate(analysis.fromDate)} – ${IstDateHelper.formatFriendlyDate(analysis.toDate)})',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          MoneyFormatter.formatInr(analysis.totalIncomePaise),
                          style: AppTheme.tabularAmountStyle.copyWith(
                            fontSize: 24,
                            color: AppColors.successGreen,
                          ),
                        ),
                      ],
                    ),
                    if (changeNum != null)
                      Row(
                        children: [
                          Icon(
                            isUp ? Icons.arrow_upward : Icons.arrow_downward,
                            size: 18,
                            color: isUp ? AppColors.successGreen : AppColors.primaryRed,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${changeNum.abs().toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isUp ? AppColors.successGreen : AppColors.primaryRed,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 175,
                  child: BarChart(
                    BarChartData(
                      maxY: maxRupees * 1.25,
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      barTouchData: BarTouchData(
                        enabled: false,
                        touchTooltipData: BarTouchTooltipData(
                          tooltipPadding: EdgeInsets.zero,
                          tooltipMargin: 3,
                          getTooltipColor: (_) => Colors.transparent,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final pt = analysis.dailySeries[group.x];
                            return BarTooltipItem(
                              MoneyFormatter.formatInr(pt.totalPaise),
                              const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.successGreen,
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
                              final todayStr = IstDateHelper.todayIstString();
                              final isToday = pt.date == todayStr;
                              if (analysis.period == 'week') {
                                const wd = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                                return Text(
                                  wd[d.weekday - 1],
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w400,
                                    color: isToday ? AppColors.successGreen : null,
                                  ),
                                );
                              }
                              if (d.day == 1 || d.day % 5 == 0) {
                                return Text('${d.day}', style: const TextStyle(fontSize: 10));
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(analysis.dailySeries.length, (i) {
                        final pt = analysis.dailySeries[i];
                        final todayStr = IstDateHelper.todayIstString();
                        final isToday = pt.date == todayStr;
                        final isFuture = pt.date.compareTo(todayStr) > 0;
                        final barColor = isFuture
                            ? Theme.of(context).dividerColor.withValues(alpha: 0.14)
                            : pt.totalPaise > 0
                                ? (isToday
                                    ? AppColors.successGreen
                                    : AppColors.successGreen.withValues(alpha: 0.72))
                                : Theme.of(context).dividerColor.withValues(alpha: 0.28);
                        return BarChartGroupData(
                          x: i,
                          showingTooltipIndicators:
                              analysis.period == 'week' && pt.totalPaise > 0 ? const [0] : const [],
                          barRods: [
                            BarChartRodData(
                              toY: pt.totalPaise / 100.0,
                              width: analysis.period == 'week' ? 20 : 6,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                              borderSide: isToday
                                  ? const BorderSide(color: AppColors.successGreen, width: 1.5)
                                  : BorderSide.none,
                              color: barColor,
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
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Where it came from',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 10),
                _SplitBarRow(
                  label: 'Order earnings',
                  amountPaise: totalOrdersPaise,
                  percentStr: analysis.splitPercentages.orderEarnings,
                  color: AppColors.successGreen,
                ),
                const SizedBox(height: 8),
                _SplitBarRow(
                  label: 'Incentives',
                  amountPaise: totalIncPaise,
                  percentStr: analysis.splitPercentages.incentive,
                  color: Colors.blue,
                ),
                const SizedBox(height: 8),
                _SplitBarRow(
                  label: 'Tips',
                  amountPaise: totalTipsPaise,
                  percentStr: analysis.splitPercentages.tips,
                  color: Colors.amber.shade700,
                ),
              ],
            ),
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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Earnings by Time Slot',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  ...analysis.hourlySlots!.take(5).map((slot) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${slot.label} (${slot.ordersCount} orders)'),
                          Text(
                            MoneyFormatter.formatInr(slot.earningsPaise),
                            style: AppTheme.tabularAmountStyle.copyWith(
                              fontSize: 13.5,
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
          ),
        ],
        if (fuelSummary != null && fuelSummary!.incomeAfterFuelPaise != null) ...[
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text(
                'Income after fuel (est.)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Based on ${fuelSummary!.kmCoverageDays} of ${fuelSummary!.totalLoggedDays} days with odometer',
              ),
              trailing: Text(
                MoneyFormatter.formatInr(fuelSummary!.incomeAfterFuelPaise!, showPlusSign: true),
                style: AppTheme.tabularAmountStyle.copyWith(
                  color: AppColors.successGreen,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
        if ((analysis.orderMix?.isNotEmpty ?? false)) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    AppStrings.orderMixTitle,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  if (analysis.orderMixInsight != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      analysis.orderMixInsight!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.successGreen,
                      ),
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
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                              Text(
                                '${MoneyFormatter.formatInr(mix.avgPayoutPerOrderPaise)}/ord',
                                style: AppTheme.tabularAmountStyle.copyWith(
                                  fontSize: 13,
                                  color: AppColors.successGreen,
                                ),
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
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: share / 100.0,
                              minHeight: 6,
                              backgroundColor:
                                  Theme.of(context).dividerColor.withValues(alpha: 0.25),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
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
    final pct = (double.tryParse(percentStr) ?? 0).clamp(0.0, 100.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              '${MoneyFormatter.formatInr(amountPaise)} (${pct.toStringAsFixed(0)}%)',
              style: AppTheme.tabularAmountStyle.copyWith(fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct / 100.0,
            minHeight: 7,
            backgroundColor: Theme.of(context).dividerColor.withValues(alpha: 0.25),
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
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(
                value,
                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 15),
              ),
              if (sub != null)
                Text(
                  sub!,
                  style: Theme.of(context).textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
