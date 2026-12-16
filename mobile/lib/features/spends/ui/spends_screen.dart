import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/reports/ui/export_report_sheet.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class SpendsScreen extends ConsumerWidget {
  const SpendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(reportPeriodProvider);
    final analysisAsync = ref.watch(spendAnalysisProvider);
    final range = ref.watch(spendRangeProvider);
    final selectedCat = ref.watch(spendCategoryFilterProvider);
    final spendsAsync = ref.watch(spendsListProvider);
    final queueItems =
        ref.watch(syncQueueItemsProvider).valueOrNull ?? const <SyncQueueItem>[];
    final pendingIds = queueItems
        .where((q) => q.entityType == 'spend' && q.serverId != null)
        .map((q) => q.serverId!)
        .toSet();
    final config = ref.watch(authProvider).config;
    final categories = CategoriesHelper.effectiveCategories(config);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navSpends,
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
                ref.read(spendRangeProvider.notifier).state =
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
            await ref.read(spendsListProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              analysisAsync.when(
                loading: () => const AnalyticsCardSkeleton(chartHeight: 148),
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
                data: (analysis) => _SpendBreakdownCard(
                  analysis: analysis,
                  config: config,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.local_gas_station_outlined,
                    color: AppColors.primaryRed,
                  ),
                  title: const Text(
                    AppStrings.fuelAndMileageTitle,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Track bike km/l, cost per km & range'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/fuel'),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'All Spends',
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
                          ref.read(spendRangeProvider.notifier).state = r;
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
              const SizedBox(height: 4),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        selected: selectedCat == null,
                        label: const Text('All'),
                        onSelected: (_) =>
                            ref.read(spendCategoryFilterProvider.notifier).state = null,
                      ),
                    ),
                    ...categories.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: selectedCat == cat.slug,
                          label: Text(cat.name),
                          onSelected: (_) =>
                              ref.read(spendCategoryFilterProvider.notifier).state =
                                  selectedCat == cat.slug ? null : cat.slug,
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              spendsAsync.when(
                loading: () => const ListSkeletonView(count: 4),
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
                  final items = applyOfflineSpendOverlay(data.items, queueItems);
                  if (items.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              size: 48,
                              color: AppColors.primaryRed,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              AppStrings.spendsEmptyTitle,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              AppStrings.spendsEmptyBody,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () =>
                                  showAddEntrySheet(context, initialTab: 1),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Spend'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: items.map((spend) {
                      final style = CategoriesHelper.styleFor(
                        spend.category,
                        config,
                        categoryId: spend.categoryId,
                        overrideName: spend.categoryName,
                        overrideColor: spend.categoryColor,
                        overrideIcon: spend.categoryIcon,
                      );
                      final isPending = spend.id.startsWith('offline-') ||
                          pendingIds.contains(spend.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            minVerticalPadding: 12,
                            leading: CircleAvatar(
                              backgroundColor: style.color.withValues(alpha: 0.14),
                              child: Icon(style.icon, color: style.color, size: 20),
                            ),
                            title: Text(
                              spend.note?.isNotEmpty == true
                                  ? '${style.name} • ${spend.note}'
                                  : style.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Row(
                              children: [
                                Text(IstDateHelper.formatFriendlyDate(spend.entryDate)),
                                if (isPending) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '• Pending sync',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            trailing: Text(
                              '-${MoneyFormatter.formatInr(spend.amountPaise)}',
                              style: AppTheme.tabularAmountStyle.copyWith(
                                color: AppColors.negativeRed,
                                fontSize: 16,
                              ),
                            ),
                            onTap: () => showAddEntrySheet(
                              context,
                              editingSpend: spend,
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
}

class _SpendBreakdownCard extends StatelessWidget {
  final SpendAnalysisOut analysis;
  final AppConfigOut? config;

  const _SpendBreakdownCard({
    required this.analysis,
    required this.config,
  });

  @override
  Widget build(BuildContext context) {
    final changeNum = double.tryParse(analysis.changePercent ?? '');

    return Card(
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
                      '-${MoneyFormatter.formatInr(analysis.totalPaise)}',
                      style: AppTheme.tabularAmountStyle.copyWith(
                        fontSize: 24,
                        color: AppColors.negativeRed,
                      ),
                    ),
                  ],
                ),
                if (changeNum != null)
                  Text(
                    '${changeNum >= 0 ? '+' : ''}${changeNum.toStringAsFixed(0)}% vs prev',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: changeNum > 0 ? AppColors.negativeRed : AppColors.successGreen,
                    ),
                  ),
              ],
            ),
            if (analysis.categories.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  SizedBox(
                    width: 110,
                    height: 110,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 28,
                        sectionsSpace: 2,
                        sections: analysis.categories.map((cat) {
                          final style = CategoriesHelper.styleFor(
                            cat.category,
                            config,
                            categoryId: cat.categoryId,
                            overrideName: cat.categoryName,
                            overrideColor: cat.color,
                            overrideIcon: cat.icon,
                          );
                          return PieChartSectionData(
                            value: cat.amountPaise / 100.0,
                            color: style.color,
                            radius: 24,
                            showTitle: false,
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      children: analysis.categories.map((cat) {
                        final style = CategoriesHelper.styleFor(
                          cat.category,
                          config,
                          categoryId: cat.categoryId,
                          overrideName: cat.categoryName,
                          overrideColor: cat.color,
                          overrideIcon: cat.icon,
                        );
                        final pct = double.tryParse(cat.percent) ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: style.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(style.icon, size: 16, color: style.color),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  style.name,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${MoneyFormatter.formatInr(cat.amountPaise)} (${pct.toStringAsFixed(0)}%)',
                                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 12.5),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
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
