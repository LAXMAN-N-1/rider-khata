import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/fuel/data/fuel_repository.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/fuel/ui/vehicle_settings_sheet.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class FuelScreen extends ConsumerWidget {
  const FuelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(fuelPeriodProvider);
    final summaryAsync = ref.watch(fuelSummaryProvider);
    final seriesAsync = ref.watch(fuelMileageSeriesProvider);
    final estimateAsync = ref.watch(fuelEstimateProvider);
    final logsAsync = ref.watch(fuelLogsListProvider);
    final unlinkedAsync = ref.watch(unlinkedPetrolProvider);
    final queueItems =
        ref.watch(syncQueueItemsProvider).valueOrNull ?? const <SyncQueueItem>[];
    final deletedSpendIds = queueItems
        .where((q) => q.entityType == 'spend' && q.operation == 'delete' && q.serverId != null)
        .map((q) => q.serverId!)
        .toSet();
    final linkedOfflineSpendIds = queueItems
        .where((q) => q.entityType == 'fuel_log' && q.operation == 'create')
        .map((q) {
          try {
            final map = jsonDecode(q.payloadJson) as Map<String, dynamic>;
            return map['spend_entry_id']?.toString();
          } catch (_) {
            return null;
          }
        })
        .whereType<String>()
        .toSet();
    final rawUnlinked = unlinkedAsync.valueOrNull;
    final visibleUnlinkedItems = (rawUnlinked?.items ?? const <UnlinkedPetrolSpendOut>[])
        .where(
          (sp) => !deletedSpendIds.contains(sp.id) && !linkedOfflineSpendIds.contains(sp.id),
        )
        .toList();
    final visibleUnlinked = UnlinkedPetrolSpendListOut(
      items: visibleUnlinkedItems,
      total: visibleUnlinkedItems.length,
      totalAmountPaise: visibleUnlinkedItems.fold<int>(0, (sum, sp) => sum + sp.amountPaise),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.fuelAndMileageTitle,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Export Fuel CSV',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => _exportFuelCsv(context, logsAsync.valueOrNull?.items ?? const []),
            icon: const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: AppStrings.vehicleSettingsTitle,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => showVehicleSettingsSheet(context, ref),
            icon: const Icon(Icons.two_wheeler_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddEntrySheet(context, initialTab: 2),
        backgroundColor: AppColors.primaryRed,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.local_gas_station_outlined),
        label: const Text('Add Fuel'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            refreshAllLedgerData(ref);
            await ref.read(fuelSummaryProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              summaryAsync.when(
                loading: () => const AnalyticsCardSkeleton(chartHeight: 110),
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
                data: (summary) => _HeroFuelCard(
                  summary: summary,
                  onUpdateOdometer: () => showUpdateOdometerDialog(context, ref),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppStrings.fuelMethodExplanation,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (visibleUnlinked.items.isNotEmpty) ...[
                const SizedBox(height: 12),
                _UnlinkedPetrolBanner(
                  unlinked: visibleUnlinked,
                  onFixSpend: (sp) => showAddEntrySheet(context, linkingUnlinkedSpend: sp),
                  onDismissSpend: (sp) async {
                    try {
                      await ref.read(fuelRepositoryProvider).dismissUnlinkedPetrolSpend(sp.id);
                      refreshAllLedgerData(ref);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Dismissed odometer prompt (spend kept)')),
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
                  onDeleteSpend: (sp) async {
                    try {
                      await ref.read(spendsRepositoryProvider).deleteSpend(sp.id);
                      refreshAllLedgerData(ref);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Deleted petrol spend')),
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
              const SizedBox(height: 12),
              if (estimateAsync.valueOrNull != null)
                _FuelEstimateCard(
                  estimate: estimateAsync.valueOrNull!,
                  onConfigureTank: () => showVehicleSettingsSheet(context, ref),
                  onUpdateOdometer: () => showUpdateOdometerDialog(context, ref),
                ),
              if (estimateAsync.valueOrNull != null) const SizedBox(height: 12),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'week', label: Text('Week')),
                  ButtonSegment(value: 'month', label: Text('Month')),
                  ButtonSegment(value: 'all', label: Text('All')),
                ],
                selected: {period},
                onSelectionChanged: (sel) =>
                    ref.read(fuelPeriodProvider.notifier).state = sel.first,
              ),
              const SizedBox(height: 12),
              if (summaryAsync.valueOrNull != null) ...[
                _PeriodFuelTotalsCard(summary: summaryAsync.valueOrNull!),
                const SizedBox(height: 12),
              ],
              seriesAsync.when(
                loading: () => const AnalyticsCardSkeleton(chartHeight: 140),
                error: (_, _) => const SizedBox.shrink(),
                data: (series) => _MileageLineChartCard(series: series),
              ),
              if ((summaryAsync.valueOrNull?.insights ?? const []).isNotEmpty) ...[
                const SizedBox(height: 12),
                _FuelInsightsCard(insights: summaryAsync.valueOrNull!.insights!),
              ],
              const SizedBox(height: 16),
              Text(
                'Fill History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              logsAsync.when(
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
                data: (list) {
                  final items = applyOfflineFuelOverlay(list.items, queueItems);
                  if (items.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.local_gas_station_outlined,
                              size: 42,
                              color: AppColors.primaryRed,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No fuel fills logged yet',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              AppStrings.fuelEmptyMessage,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () => showAddEntrySheet(context, initialTab: 2),
                              child: const Text('Log First Fill'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final avgMileage = double.tryParse(
                    summaryAsync.valueOrNull?.lifetimeAvgMileage ??
                        summaryAsync.valueOrNull?.averageMileage ??
                        '',
                  );
                  return Column(
                    children: items.map((log) {
                      final isPending = queueItems.any(
                        (q) =>
                            q.entityType == 'fuel_log' &&
                            (q.clientId == log.clientId || q.serverId == log.id),
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _FuelLogTile(
                          log: log,
                          avgMileage: avgMileage,
                          isPending: isPending,
                          onTap: () => showAddEntrySheet(context, editingFuelLog: log),
                          onConfirmSuspicious: () async {
                            try {
                              await ref.read(fuelRepositoryProvider).confirmFuelLog(log.id);
                              refreshAllLedgerData(ref);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Mileage confirmed & included in average')),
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

  Future<void> _exportFuelCsv(BuildContext context, List<FuelLogOut> logs) async {
    if (logs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No fuel logs to export yet')),
      );
      return;
    }
    final csv = FuelRepository.buildFuelCsv(logs);
    final bytes = Uint8List.fromList(utf8.encode(csv));
    await FilePicker.saveFile(
      dialogTitle: 'Save Fuel Logs CSV',
      fileName: 'RiderKhata_FuelLogs_${IstDateHelper.todayIstString()}.csv',
      bytes: bytes,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fuel CSV exported')),
      );
    }
  }
}

class _HeroFuelCard extends StatelessWidget {
  final FuelSummaryOut summary;
  final VoidCallback onUpdateOdometer;

  const _HeroFuelCard({
    required this.summary,
    required this.onUpdateOdometer,
  });

  @override
  Widget build(BuildContext context) {
    final calibrated = summary.calibrationStatus == 'ready';
    final avgText = calibrated ? (summary.lifetimeAvgMileage ?? summary.averageMileage) : null;
    final delta = double.tryParse(summary.lastFillVsAvgDelta ?? '');
    final fullDone = (summary.fullFillsCount ?? 0).clamp(0, 2);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                        '${summary.vehicle.name} • Avg Mileage',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        avgText != null ? '$avgText km/l' : '-- km/l',
                        style: AppTheme.tabularAmountStyle.copyWith(
                          fontSize: 30,
                          color: AppColors.successGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onUpdateOdometer,
                  icon: const Icon(Icons.speed_outlined, size: 18),
                  label: const Text('Odometer'),
                ),
              ],
            ),
            if (!calibrated) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warmAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Need 2 full fills ($fullDone of 2 done) to show real mileage & cost/km.',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ] else if (summary.needsCalibrationNudge == true) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warmAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'No full fill in 14+ days — fill to full once to calibrate your mileage.',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    label: 'Last fill',
                    value: summary.lastFillMileage != null
                        ? '${summary.lastFillMileage} km/l'
                        : 'Pending',
                    accent: delta == null
                        ? null
                        : (delta >= 0 ? AppColors.successGreen : AppColors.negativeRed),
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Cost / km',
                    value: summary.fuelCostPerKmPaise != null
                        ? MoneyFormatter.formatInr(
                            summary.fuelCostPerKmPaise!,
                            showDecimals: true,
                          )
                        : '--',
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Since last fill',
                    value: summary.kmSinceLastFill != null
                        ? '${summary.kmSinceLastFill} km'
                        : '--',
                  ),
                ),
              ],
            ),
            if (summary.last5AvgMileage != null || summary.bestMileage != null) ...[
              const SizedBox(height: 10),
              Text(
                [
                  if (summary.last5AvgMileage != null)
                    'Last 5 avg: ${summary.last5AvgMileage} km/l',
                  if (summary.bestMileage != null) 'Best: ${summary.bestMileage} km/l',
                  if (summary.worstMileage != null) 'Worst: ${summary.worstMileage} km/l',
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

class _FuelEstimateCard extends StatelessWidget {
  final FuelEstimateOut estimate;
  final VoidCallback onConfigureTank;
  final VoidCallback onUpdateOdometer;

  const _FuelEstimateCard({
    required this.estimate,
    required this.onConfigureTank,
    required this.onUpdateOdometer,
  });

  @override
  Widget build(BuildContext context) {
    final warn = estimate.lowRangeWarning == true;
    final hasRange =
        estimate.estimatedFuelLeftL != null && estimate.estimatedRangeKm != null;
    final accent = warn ? AppColors.negativeRed : AppColors.warmAmber;

    return Card(
      color: accent.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  warn ? Icons.local_gas_station : Icons.explore_outlined,
                  color: accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasRange
                        ? 'Estimated Fuel & Range'
                        : 'Range Estimate Setup',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    warn ? 'Low Fuel' : 'Estimate',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (hasRange) ...[
              Text(
                'Fuel left about ${estimate.estimatedFuelLeftL} L  •  Range about ${estimate.estimatedRangeKm} km'
                '${estimate.nextFillDate != null ? '  •  Next fill around ${IstDateHelper.formatFriendlyDate(estimate.nextFillDate!)}' : ''}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (warn) ...[
                const SizedBox(height: 4),
                Text(
                  'Range is under 40 km — plan a gentle fuel stop soon.',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
              ],
            ] else ...[
              Text(
                estimate.statusNote ??
                    'Set tank capacity & log 2 full fills to estimate range.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (estimate.tankCapacityL == null)
                    OutlinedButton(
                      onPressed: onConfigureTank,
                      child: const Text('Set Tank Capacity'),
                    ),
                  OutlinedButton(
                    onPressed: onUpdateOdometer,
                    child: const Text('Update Odometer'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodFuelTotalsCard extends StatelessWidget {
  final FuelSummaryOut summary;

  const _PeriodFuelTotalsCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final label = switch (summary.period) {
      'week' => 'This Week Totals',
      'all' => 'All-Time Totals',
      _ => 'This Month Totals',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(label: 'KM Ridden', value: '${summary.kmRidden} km'),
                ),
                Expanded(
                  child: _MiniStat(label: 'Litres', value: '${summary.litres} L'),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Petrol Bought',
                    value: MoneyFormatter.formatInr(summary.petrolBoughtPaise ?? 0),
                    accent: AppColors.negativeRed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    label: 'Fuel Used (est.)',
                    value: summary.fuelUsedCostPaise != null
                        ? MoneyFormatter.formatInr(summary.fuelUsedCostPaise!)
                        : '--',
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Fuel % Earnings',
                    value: summary.fuelPercentOfIncome != null
                        ? '${summary.fuelPercentOfIncome}%'
                        : '--',
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Earnings / km',
                    value: summary.earningsPerKmPaise != null
                        ? MoneyFormatter.formatInr(
                            summary.earningsPerKmPaise!,
                            showDecimals: true,
                          )
                        : '--',
                    accent: AppColors.successGreen,
                  ),
                ),
              ],
            ),
            if ((summary.totalLoggedDays ?? 0) > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Based on ${summary.kmCoverageDays} of ${summary.totalLoggedDays} days with odometer readings.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MileageLineChartCard extends StatelessWidget {
  final FuelMileageSeriesOut series;

  const _MileageLineChartCard({required this.series});

  @override
  Widget build(BuildContext context) {
    final pts = series.points;
    if (pts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.show_chart_outlined, color: AppColors.primaryRed),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  AppStrings.fuelEmptyMessage,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final spots = <FlSpot>[];
    var minY = 999.0;
    var maxY = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final y = double.tryParse(pts[i].mileageKmPerL) ?? 0.0;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      spots.add(FlSpot(i.toDouble(), y));
    }
    final avg = double.tryParse(series.averageMileage ?? series.lifetimeAvgMileage ?? '');
    if (avg != null) {
      if (avg < minY) minY = avg;
      if (avg > maxY) maxY = avg;
    }
    minY = (minY - 5).clamp(0, 200);
    maxY = maxY + 6;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mileage Trend (km/l)',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 170,
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY,
                  gridData: const FlGridData(show: true, drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (avg != null)
                        HorizontalLine(
                          y: avg,
                          color: AppColors.successGreen,
                          strokeWidth: 1.8,
                          dashArray: [6, 4],
                          label: HorizontalLineLabel(
                            show: true,
                            alignment: Alignment.topRight,
                            labelResolver: (_) => 'Avg ${avg.toStringAsFixed(1)}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.successGreen,
                            ),
                          ),
                        ),
                    ],
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        getTitlesWidget: (v, _) => Text(
                          v.toStringAsFixed(0),
                          style: const TextStyle(fontSize: 10.5),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (v, _) {
                          final idx = v.round();
                          if (idx < 0 || idx >= pts.length) return const SizedBox.shrink();
                          final d = pts[idx].date;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              d.length >= 10 ? d.substring(5) : d,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: AppColors.primaryRed,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.primaryRed.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FuelInsightsCard extends StatelessWidget {
  final List<FuelInsightOut> insights;

  const _FuelInsightsCard({required this.insights});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Smart Fuel Insights',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...insights.map((item) {
              final color = switch (item.tone) {
                'positive' => AppColors.successGreen,
                'warning' => AppColors.warmAmber,
                _ => AppColors.primaryRed,
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, size: 17, color: color),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item.title, style: const TextStyle(fontSize: 13))),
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

class _FuelLogTile extends StatelessWidget {
  final FuelLogOut log;
  final double? avgMileage;
  final bool isPending;
  final VoidCallback onTap;
  final VoidCallback onConfirmSuspicious;

  const _FuelLogTile({
    required this.log,
    required this.avgMileage,
    required this.isPending,
    required this.onTap,
    required this.onConfirmSuspicious,
  });

  @override
  Widget build(BuildContext context) {
    final mileageVal = double.tryParse(log.mileageKmPerL ?? '');
    Color badgeColor = AppColors.successGreen;
    if (mileageVal != null && avgMileage != null && avgMileage! > 0) {
      if (mileageVal >= avgMileage!) {
        badgeColor = AppColors.successGreen;
      } else if (mileageVal >= avgMileage! * 0.85) {
        badgeColor = AppColors.warmAmber;
      } else {
        badgeColor = AppColors.negativeRed;
      }
    }

    final isSuspicious = log.isSuspicious == true;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              IstDateHelper.formatFriendlyDate(log.logDate),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (isPending) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Pending sync',
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${log.odometerKm} km • ${log.litres} L @ ${MoneyFormatter.formatInr(log.pricePerLitrePaise)}/L'
                          '${log.isFullTank ? ' • Full' : ' • Partial'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        MoneyFormatter.formatInr(log.amountPaise),
                        style: AppTheme.tabularAmountStyle.copyWith(
                          color: AppColors.negativeRed,
                          fontSize: 15,
                        ),
                      ),
                      if (log.mileageKmPerL != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${log.mileageKmPerL} km/l',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: badgeColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if ((log.warnings ?? const []).isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (isSuspicious ? AppColors.warmAmber : AppColors.primaryRed)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        log.warnings!.join(' '),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      if (isSuspicious) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            OutlinedButton(
                              onPressed: onConfirmSuspicious,
                              child: const Text('Confirm'),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: onTap,
                              child: const Text('Fix'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _UnlinkedPetrolBanner extends StatelessWidget {
  final UnlinkedPetrolSpendListOut unlinked;
  final void Function(UnlinkedPetrolSpendOut spend) onFixSpend;
  final void Function(UnlinkedPetrolSpendOut spend) onDismissSpend;
  final void Function(UnlinkedPetrolSpendOut spend) onDeleteSpend;

  const _UnlinkedPetrolBanner({
    required this.unlinked,
    required this.onFixSpend,
    required this.onDismissSpend,
    required this.onDeleteSpend,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.primaryRed.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.primaryRed.withValues(alpha: 0.30)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_outlined, color: AppColors.primaryRed, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Add odometer to ${unlinked.total} petrol ${unlinked.total == 1 ? 'spend' : 'spends'} (${MoneyFormatter.formatInr(unlinked.totalAmountPaise ?? 0)})',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Tap to add odometer & litres, or tap × to dismiss if you don\'t want to log mileage for it.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: unlinked.items.take(5).map((sp) {
                return InputChip(
                  avatar: const Icon(Icons.add_road_outlined, size: 16),
                  label: Text(
                    '${IstDateHelper.formatFriendlyDate(sp.entryDate)} • ${MoneyFormatter.formatInr(sp.amountPaise)}',
                  ),
                  onPressed: () => onFixSpend(sp),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  deleteButtonTooltipMessage: 'Dismiss or delete',
                  onDeleted: () async {
                    final action = await showModalBottomSheet<String>(
                      context: context,
                      showDragHandle: true,
                      builder: (ctx) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.visibility_off_outlined),
                              title: const Text('Dismiss prompt (keep petrol spend)'),
                              onTap: () => Navigator.of(ctx).pop('dismiss'),
                            ),
                            ListTile(
                              leading: const Icon(Icons.delete_outline, color: AppColors.negativeRed),
                              title: const Text(
                                'Delete petrol spend',
                                style: TextStyle(color: AppColors.negativeRed),
                              ),
                              onTap: () => Navigator.of(ctx).pop('delete'),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (action == 'dismiss') {
                      onDismissSpend(sp);
                    } else if (action == 'delete') {
                      onDeleteSpend(sp);
                    }
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _MiniStat({
    required this.label,
    required this.value,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTheme.tabularAmountStyle.copyWith(
            fontSize: 15,
            color: accent,
          ),
        ),
      ],
    );
  }
}
