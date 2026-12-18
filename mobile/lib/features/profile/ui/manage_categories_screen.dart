import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/custom_category_dialog.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

/// Full management screen: edit, color/icon pick, drag-reorder, archive/restore, and create categories.
class ManageCategoriesScreen extends ConsumerStatefulWidget {
  const ManageCategoriesScreen({super.key});

  @override
  ConsumerState<ManageCategoriesScreen> createState() =>
      _ManageCategoriesScreenState();
}

class _ManageCategoriesScreenState extends ConsumerState<ManageCategoriesScreen> {
  bool _savingOrder = false;

  Future<void> _addSuggestedCategory(
    SuggestedCategoryOut sug,
    AppConfigOut? config,
  ) async {
    setState(() => _savingOrder = true);
    try {
      final uniqueColor = CategoriesHelper.firstUnusedColor(config, preferredHex: sug.color);
      await ref.read(spendsRepositoryProvider).createCustomCategory(
            CategoryCreate(
              name: sug.name,
              slug: sug.slug,
              icon: sug.icon,
              color: uniqueColor,
            ),
          );
      await ref.read(authProvider.notifier).refreshAppConfig();
      refreshAllLedgerData(ref);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added "${sug.name}"')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
      }
    } finally {
      if (mounted) setState(() => _savingOrder = false);
    }
  }

  Future<void> _onReorder(List<CategoryOut> active, int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final list = List<CategoryOut>.from(active);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);

    setState(() => _savingOrder = true);
    try {
      await ref
          .read(spendsRepositoryProvider)
          .reorderCategories(list.map((c) => c.id).toList());
      await ref.read(authProvider.notifier).refreshAppConfig();
      refreshAllLedgerData(ref);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
      }
    } finally {
      if (mounted) setState(() => _savingOrder = false);
    }
  }

  Future<void> _archiveOrDelete(CategoryOut cat) async {
    try {
      await ref.read(spendsRepositoryProvider).deleteCategory(cat.id);
      await ref.read(authProvider.notifier).refreshAppConfig();
      refreshAllLedgerData(ref);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated "${cat.name}"')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
      }
    }
  }

  Future<void> _restore(CategoryOut cat) async {
    try {
      await ref.read(spendsRepositoryProvider).restoreCategory(cat.id);
      await ref.read(authProvider.notifier).refreshAppConfig();
      refreshAllLedgerData(ref);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(authProvider).config;
    final active = CategoriesHelper.effectiveCategories(config);
    final archived = config?.archivedCategories ?? const <CategoryOut>[];
    final activeSlugs = active.map((c) => c.slug).toSet();
    final activeNames = active.map((c) => c.name.trim().toLowerCase()).toSet();
    final availableSuggested = CategoriesHelper.effectiveSuggestedCategories(config)
        .where(
          (s) =>
              !activeSlugs.contains(s.slug) &&
              !activeNames.contains(s.name.trim().toLowerCase()),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Spend Categories',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await showCreateCustomCategoryDialog(context);
            },
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_savingOrder) const LinearProgressIndicator(minHeight: 2),
            if (availableSuggested.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Suggested (tap to add)',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      '${availableSuggested.length} available',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: availableSuggested.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, idx) {
                    final sug = availableSuggested[idx];
                    final c = CategoriesHelper.parseHexColor(sug.color);
                    return ActionChip(
                      avatar: Icon(
                        CategoriesHelper.iconForName(sug.icon),
                        size: 17,
                        color: c,
                      ),
                      label: Text('+ ${sug.name}'),
                      onPressed: _savingOrder
                          ? null
                          : () => _addSuggestedCategory(sug, config),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                'Drag handles to reorder. Tap a category to change name, color, or icon.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: active.length,
                onReorder: (o, n) => _onReorder(active, o, n),
                itemBuilder: (ctx, i) {
                  final cat = active[i];
                  final color = CategoriesHelper.parseHexColor(cat.color);
                  final isOther = cat.systemKey == 'other' || cat.slug == 'other';
                  return Card(
                    key: ValueKey(cat.id),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      minVerticalPadding: 10,
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.16),
                        child: Icon(CategoriesHelper.iconForName(cat.icon), color: color),
                      ),
                      title: Text(
                        cat.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(cat.isDefault ? 'Default' : 'Custom'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isOther && active.length > 1)
                            IconButton(
                              tooltip: 'Archive / Delete',
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              icon: const Icon(
                                Icons.archive_outlined,
                                color: AppColors.negativeRed,
                              ),
                              onPressed: () => _archiveOrDelete(cat),
                            ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const Padding(
                              padding: EdgeInsets.all(8),
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                        ],
                      ),
                      onTap: () => showCreateCustomCategoryDialog(context, existing: cat),
                    ),
                  );
                },
              ),
            ),
            if (archived.isNotEmpty) ...[
              const Divider(height: 1),
              ExpansionTile(
                title: Text('Archived (${archived.length})'),
                children: archived.map((cat) {
                  final color = CategoriesHelper.parseHexColor(cat.color);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.12),
                      child: Icon(CategoriesHelper.iconForName(cat.icon), color: color),
                    ),
                    title: Text(cat.name),
                    trailing: TextButton(
                      onPressed: () => _restore(cat),
                      child: const Text('Restore'),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
