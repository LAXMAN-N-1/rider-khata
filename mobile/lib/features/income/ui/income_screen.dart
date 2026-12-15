import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class IncomeScreen extends ConsumerWidget {
  const IncomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(incomeRangeProvider);
    final listAsync = ref.watch(incomeListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navIncome,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: DateFilterRange.values.map((r) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: range == r,
                      label: Text(_rangeLabel(r)),
                      onSelected: (_) =>
                          ref.read(incomeRangeProvider.notifier).state = r,
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  refreshAllLedgerData(ref);
                  await ref.read(incomeListProvider.future);
                },
                child: listAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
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
                  data: (data) {
                    if (data.items.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          const SizedBox(height: 48),
                          const Icon(
                            Icons.trending_up_outlined,
                            size: 56,
                            color: AppColors.successGreen,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.incomeEmptyTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            AppStrings.incomeEmptyBody,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: FilledButton.icon(
                              onPressed: () =>
                                  showAddEntrySheet(context, initialTab: 0),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Income'),
                            ),
                          ),
                        ],
                      );
                    }

                    final totalPaise = data.items.fold<int>(
                      0,
                      (sum, item) => sum + item.totalPaise,
                    );
                    final grouped = _groupByDate(data.items);

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${_rangeLabel(range)} (${data.total})',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  MoneyFormatter.formatInr(totalPaise, showPlusSign: true),
                                  style: AppTheme.tabularAmountStyle.copyWith(
                                    color: AppColors.successGreen,
                                    fontSize: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...grouped.entries.map((entry) {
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
                                          entry.key,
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
                                    ...entry.value.map(
                                      (inc) => ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          MoneyFormatter.formatInr(
                                            inc.totalPaise,
                                            showPlusSign: true,
                                          ),
                                          style: AppTheme.tabularAmountStyle.copyWith(
                                            color: AppColors.successGreen,
                                            fontSize: 16,
                                          ),
                                        ),
                                        subtitle: Text(_incomeSubtitle(inc)),
                                        trailing: const Icon(Icons.chevron_right),
                                        onTap: () => showAddEntrySheet(
                                          context,
                                          editingIncome: inc,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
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
