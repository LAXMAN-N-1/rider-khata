import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

const List<String> _categoryIconChoices = [
  'category',
  'local_parking',
  'local_gas_station',
  'restaurant',
  'build',
  'phone_android',
  'home',
  'account_balance',
];

const List<String> _categoryColorChoices = [
  '#E23744',
  '#F59E0B',
  '#3B82F6',
  '#8B5CF6',
  '#14B8A6',
  '#EC4899',
  '#1F9D55',
];

/// Show dialog to create a custom spend category with selectable icon and color.
Future<String?> showCreateCustomCategoryDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _CreateCustomCategoryDialog(),
  );
}

class _CreateCustomCategoryDialog extends ConsumerStatefulWidget {
  const _CreateCustomCategoryDialog();

  @override
  ConsumerState<_CreateCustomCategoryDialog> createState() =>
      _CreateCustomCategoryDialogState();
}

class _CreateCustomCategoryDialogState
    extends ConsumerState<_CreateCustomCategoryDialog> {
  final _nameCtrl = TextEditingController();
  String _selectedIcon = _categoryIconChoices.first;
  String _selectedColor = _categoryColorChoices.first;
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter category name');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await ref.read(spendsRepositoryProvider).createCustomCategory(
            CategoryCreate(
              name: name,
              icon: _selectedIcon,
              color: _selectedColor,
            ),
          );
      await ref.read(authProvider.notifier).refreshAppConfig();
      if (mounted) Navigator.of(context).pop(created.slug);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detail;
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New spend category'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Category name (e.g. Toll)'),
            ),
            const SizedBox(height: 12),
            Text('Icon', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _categoryIconChoices.map((iconName) {
                final selected = _selectedIcon == iconName;
                final color = CategoriesHelper.parseHexColor(_selectedColor);
                return ChoiceChip(
                  selected: selected,
                  label: Icon(
                    CategoriesHelper.iconForName(iconName),
                    size: 18,
                    color: selected ? Colors.white : color,
                  ),
                  selectedColor: color,
                  onSelected: _submitting
                      ? null
                      : (_) => setState(() => _selectedIcon = iconName),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Text('Color', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categoryColorChoices.map((hex) {
                final c = CategoriesHelper.parseHexColor(hex);
                final selected = _selectedColor == hex;
                return InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _submitting ? null : () => setState(() => _selectedColor = hex),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.onSurface,
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: selected
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : null,
                  ),
                );
              }).toList(),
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
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
