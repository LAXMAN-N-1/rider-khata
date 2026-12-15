import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

class SpendsScreen extends ConsumerWidget {
  const SpendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(spendRangeProvider);
    final selectedCat = ref.watch(spendCategoryFilterProvider);
    final spendsAsync = ref.watch(spendsListProvider);
    final config = ref.watch(authProvider).config;
    final categories = CategoriesHelper.effectiveCategories(config);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppStrings.navSpends,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: DateFilterRange.values.map((r) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: range == r,
                      label: Text(_rangeLabel(r)),
                      onSelected: (_) =>
                          ref.read(spendRangeProvider.notifier).state = r,
                    ),
                  );
                }).toList(),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  refreshAllLedgerData(ref);
                  await ref.read(spendsListProvider.future);
                },
                child: spendsAsync.when(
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
                            Icons.receipt_long_outlined,
                            size: 56,
                            color: AppColors.primaryRed,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.spendsEmptyTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            AppStrings.spendsEmptyBody,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: FilledButton.icon(
                              onPressed: () =>
                                  showAddEntrySheet(context, initialTab: 1),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Spend'),
                            ),
                          ),
                        ],
                      );
                    }

                    final totalPaise = data.items.fold<int>(
                      0,
                      (sum, item) => sum + item.amountPaise,
                    );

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
                                  '-${MoneyFormatter.formatInr(totalPaise)}',
                                  style: AppTheme.tabularAmountStyle.copyWith(
                                    color: AppColors.primaryRed,
                                    fontSize: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...data.items.map((spend) {
                          final style = CategoriesHelper.styleFor(spend.category, config);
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
                                subtitle: Text(spend.entryDate),
                                trailing: Text(
                                  '-${MoneyFormatter.formatInr(spend.amountPaise)}',
                                  style: AppTheme.tabularAmountStyle.copyWith(
                                    color: AppColors.primaryRed,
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
}
