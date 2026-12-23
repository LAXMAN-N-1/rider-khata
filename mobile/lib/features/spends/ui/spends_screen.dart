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
import 'package:rider_khata/design/design.dart';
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
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;
    final r = context.rkRadii;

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
        title: Text(AppStrings.navSpends, style: t.title),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => showExportReportSheet(context),
            icon: Icon(AppIcons.pdf, color: c.textPrimary),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: RkSegmentedBar<String>(
              options: const [
                RkSegmentOption(value: 'week', label: 'Week'),
                RkSegmentOption(value: 'month', label: 'Month'),
              ],
              selected: period,
              onChanged: (next) {
                ref.read(reportPeriodProvider.notifier).state = next;
                ref.read(spendRangeProvider.notifier).state = next == 'month'
                    ? DateFilterRange.thisMonth
                    : DateFilterRange.last7Days;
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
            padding: EdgeInsets.fromLTRB(16, 8, 16, s.scrollBottomClearance),
            children: [
              analysisAsync.when(
                loading: () => const RkSkeletonCard(includeChart: true),
                error: (err, _) => RkEmptyState(
                  icon: AppIcons.alert,
                  title: 'Could not load breakdown',
                  message: err.toString(),
                  actionLabel: AppStrings.retry,
                  onAction: () => refreshAllLedgerData(ref),
                  isError: true,
                ),
                data: (analysis) => _SpendBreakdownCard(
                  analysis: analysis,
                  config: config,
                ),
              ),
              const SizedBox(height: 10),
              RkCard(
                onTap: () => context.push('/fuel'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.badgeBackground(c.flame),
                        borderRadius: r.smRadius,
                      ),
                      alignment: Alignment.center,
                      child: Icon(AppIcons.fuel, size: 20, color: c.flame),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.fuelAndMileageTitle,
                            style: t.subtitle,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Track bike km/l, cost per km & range',
                            style: t.caption,
                          ),
                        ],
                      ),
                    ),
                    Icon(AppIcons.chevronRight, color: c.textMuted, size: 20),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('All Spends', style: t.subtitle),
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
                          ref.read(spendRangeProvider.notifier).state = rItem;
                          if (rItem == DateFilterRange.last7Days) {
                            ref.read(reportPeriodProvider.notifier).state = 'week';
                          } else if (rItem == DateFilterRange.thisMonth) {
                            ref.read(reportPeriodProvider.notifier).state = 'month';
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: RkChip(
                        selected: selectedCat == null,
                        label: 'All',
                        onTap: () =>
                            ref.read(spendCategoryFilterProvider.notifier).state = null,
                      ),
                    ),
                    ...categories.map((cat) {
                      final catColor = CategoriesHelper.parseHexColor(cat.color);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: RkChip(
                          selected: selectedCat == cat.slug,
                          label: cat.name,
                          icon: AppIcons.forCategory(cat.icon),
                          iconColor: catColor,
                          onTap: () =>
                              ref.read(spendCategoryFilterProvider.notifier).state =
                                  selectedCat == cat.slug ? null : cat.slug,
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              spendsAsync.when(
                loading: () => const Column(
                  children: [
                    RkSkeletonCard(),
                    SizedBox(height: 10),
                    RkSkeletonCard(),
                  ],
                ),
                error: (err, _) => RkEmptyState(
                  icon: AppIcons.alert,
                  title: 'Could not load spends',
                  message: err.toString(),
                  actionLabel: AppStrings.retry,
                  onAction: () => refreshAllLedgerData(ref),
                  isError: true,
                ),
                data: (data) {
                  final items = applyOfflineSpendOverlay(data.items, queueItems);
                  if (items.isEmpty) {
                    return RkEmptyState(
                      icon: AppIcons.spends,
                      title: AppStrings.spendsEmptyTitle,
                      message: AppStrings.spendsEmptyBody,
                      actionLabel: 'Add Spend',
                      onAction: () => showAddEntrySheet(context, initialTab: 1),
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
                      final title = spend.note?.isNotEmpty == true
                          ? '${style.name} • ${spend.note}'
                          : style.name;
                      final subtitle =
                          IstDateHelper.formatFriendlyDate(spend.entryDate);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: RkListTile(
                          title: title,
                          subtitle: subtitle,
                          amountText:
                              '-${MoneyFormatter.formatInr(spend.amountPaise)}',
                          amountColor: c.spendInk,
                          icon: style.icon,
                          iconColor: style.color,
                          badge: isPending
                              ? const RkBadge(
                                  label: 'Pending sync',
                                  tone: RkBadgeTone.warning,
                                )
                              : null,
                          onTap: () => showAddEntrySheet(
                            context,
                            editingSpend: spend,
                          ),
                          onEdit: () => showAddEntrySheet(
                            context,
                            editingSpend: spend,
                          ),
                          onDelete: () => _deleteSpend(context, ref, spend),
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

  Future<void> _deleteSpend(
    BuildContext context,
    WidgetRef ref,
    SpendOut spend,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(spendsRepositoryProvider);
    await repo.deleteSpend(spend.id, clientId: spend.clientId);
    refreshAllLedgerData(ref);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: const Text(AppStrings.entryDeleted),
        action: spend.id.startsWith('offline-')
            ? null
            : SnackBarAction(
                label: AppStrings.undo,
                onPressed: () async {
                  await repo.restoreSpend(spend.id);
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
}

class _SpendBreakdownCard extends StatefulWidget {
  final SpendAnalysisOut analysis;
  final AppConfigOut? config;

  const _SpendBreakdownCard({
    required this.analysis,
    required this.config,
  });

  @override
  State<_SpendBreakdownCard> createState() => _SpendBreakdownCardState();
}

class _SpendBreakdownCardState extends State<_SpendBreakdownCard> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final analysis = widget.analysis;
    final changeNum = double.tryParse(analysis.changePercent ?? '');
    final activeIdx = (_touchedIndex >= 0 &&
            _touchedIndex < analysis.categories.length)
        ? _touchedIndex
        : -1;
    final activeCat = activeIdx >= 0 ? analysis.categories[activeIdx] : null;
    final activePct = activeCat != null
        ? (double.tryParse(activeCat.percent) ?? 0).toStringAsFixed(0)
        : null;

    return RkCard(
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
                      '-${MoneyFormatter.formatInr(analysis.totalPaise)}',
                      style: t.tabularHero.copyWith(
                        fontSize: 26,
                        color: c.spendInk,
                      ),
                    ),
                  ],
                ),
              ),
              if (changeNum != null) ...[
                const SizedBox(width: 8),
                RkBadge(
                  label:
                      '${changeNum >= 0 ? '+' : ''}${changeNum.toStringAsFixed(0)}% vs prev',
                  tone: changeNum > 0 ? RkBadgeTone.warning : RkBadgeTone.income,
                ),
              ],
            ],
          ),
          if (analysis.categories.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 122,
                  height: 122,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          centerSpaceRadius: 34,
                          sectionsSpace: 2,
                          pieTouchData: PieTouchData(
                            touchCallback: (event, response) {
                              if (!event.isInterestedForInteractions ||
                                  response == null ||
                                  response.touchedSection == null) {
                                return;
                              }
                              final idx =
                                  response.touchedSection!.touchedSectionIndex;
                              if (event is FlTapUpEvent) {
                                setState(() {
                                  _touchedIndex =
                                      (_touchedIndex == idx) ? -1 : idx;
                                });
                              }
                            },
                          ),
                          sections: analysis.categories
                              .asMap()
                              .entries
                              .map((entry) {
                            final idx = entry.key;
                            final cat = entry.value;
                            final style = CategoriesHelper.styleFor(
                              cat.category,
                              widget.config,
                              categoryId: cat.categoryId,
                              overrideName: cat.categoryName,
                              overrideColor: cat.color,
                              overrideIcon: cat.icon,
                            );
                            final isSelected = idx == activeIdx;
                            return PieChartSectionData(
                              value: cat.amountPaise / 100.0,
                              color: style.color,
                              radius: isSelected ? 28 : 22,
                              showTitle: false,
                            );
                          }).toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            activePct != null ? '$activePct%' : '100%',
                            style: t.tabularMetric.copyWith(fontSize: 15),
                          ),
                          Text(
                            activeCat != null ? 'Share' : 'Total',
                            style: t.caption.copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: analysis.categories.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final cat = entry.value;
                      final style = CategoriesHelper.styleFor(
                        cat.category,
                        widget.config,
                        categoryId: cat.categoryId,
                        overrideName: cat.categoryName,
                        overrideColor: cat.color,
                        overrideIcon: cat.icon,
                      );
                      final pct = double.tryParse(cat.percent) ?? 0;
                      final isSelected = idx == activeIdx;
                      return InkWell(
                        borderRadius: r.smRadius,
                        onTap: () => setState(() {
                          _touchedIndex = (_touchedIndex == idx) ? -1 : idx;
                        }),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: isSelected
                              ? BoxDecoration(
                                  color: c.badgeBackground(c.violet),
                                  borderRadius: r.smRadius,
                                  border: Border.all(
                                    color: c.violet.withValues(alpha: 0.4),
                                  ),
                                )
                              : null,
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
                              Icon(style.icon, size: 15, color: style.color),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  style.name,
                                  style: t.label.copyWith(
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${MoneyFormatter.formatInr(cat.amountPaise)} (${pct.toStringAsFixed(0)}%)',
                                style: t.tabularMetric.copyWith(fontSize: 12),
                              ),
                            ],
                          ),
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
    );
  }
}
