import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/reports/ui/export_report_sheet.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class IncomeScreen extends ConsumerWidget {
  const IncomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(reportPeriodProvider);
    final analysisAsync = ref.watch(incomeAnalysisProvider);
    final summaryFuel = ref.watch(reportSummaryProvider).valueOrNull?.fuel;
    final range = ref.watch(incomeRangeProvider);
    final listAsync = ref.watch(incomeListProvider);
    final queueItems =
        ref.watch(syncQueueItemsProvider).valueOrNull ?? const <SyncQueueItem>[];
    final pendingIds = queueItems
        .where((q) => q.entityType == 'income' && q.serverId != null)
        .map((q) => q.serverId!)
        .toSet();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navIncome,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => showExportReportSheet(context),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('Week')),
                ButtonSegment(value: 'month', label: Text('Month')),
              ],
              selected: {period},
              onSelectionChanged: (sel) {
                final next = sel.first;
                ref.read(reportPeriodProvider.notifier).state = next;
                ref.read(incomeRangeProvider.notifier).state =
                    next == 'month' ? DateFilterRange.thisMonth : DateFilterRange.last7Days;
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            refreshAllLedgerData(ref);
            await ref.read(incomeListProvider.future);
          },
          child: ListView(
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
                  earningsPerKmPaise: summaryFuel?.earningsPerKmPaise,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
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
                          } else if (r == DateFilterRange.thisMonth) {
                            ref.read(reportPeriodProvider.notifier).state = 'month';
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
                              onPressed: () =>
                                  showAddEntrySheet(context, initialTab: 0),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Income'),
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
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      IstDateHelper.formatFriendlyDate(entry.key),
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      MoneyFormatter.formatInr(daySum, showPlusSign: true),
                                      style: AppTheme.tabularAmountStyle.copyWith(
                                        color: AppColors.successGreen,
                                      ),
                                    ),
                                  ],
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

class _IncomeAnalyticsSection extends StatelessWidget {
  final IncomeAnalysisOut analysis;
  final int? earningsPerKmPaise;

  const _IncomeAnalyticsSection({
    required this.analysis,
    this.earningsPerKmPaise,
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
        if (earningsPerKmPaise != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              _EfficiencyTile(
                label: 'Earnings / km',
                value: MoneyFormatter.formatInr(
                  earningsPerKmPaise!,
                  showDecimals: true,
                ),
                sub: 'from fuel & odometer',
              ),
            ],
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
                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 16),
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
