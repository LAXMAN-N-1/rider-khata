import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

/// Create or edit a spend category with live preview, palette colors, and icons from /app/config.
Future<String?> showCreateCustomCategoryDialog(
  BuildContext context, {
  CategoryOut? existing,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _CategoryEditorSheet(existing: existing),
  );
}

class _CategoryEditorSheet extends ConsumerStatefulWidget {
  final CategoryOut? existing;

  const _CategoryEditorSheet({this.existing});

  @override
  ConsumerState<_CategoryEditorSheet> createState() =>
      _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<_CategoryEditorSheet> {
  late final TextEditingController _nameCtrl;
  late String _selectedIcon;
  late String _selectedColor;
  bool _userPickedIcon = false;
  bool _userPickedColor = false;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final config = ref.read(authProvider).config;
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _selectedIcon = widget.existing?.icon ?? 'category';
    _selectedColor = widget.existing?.color ??
        CategoriesHelper.firstUnusedColor(config);
    _nameCtrl.addListener(_onNameTyped);
  }

  void _onNameTyped() {
    if (widget.existing == null && (!_userPickedIcon || !_userPickedColor)) {
      final config = ref.read(authProvider).config;
      final suggested = CategoriesHelper.autoSuggestForName(_nameCtrl.text, config);
      if (suggested != null) {
        if (!_userPickedIcon) _selectedIcon = suggested.icon;
        if (!_userPickedColor) _selectedColor = suggested.color;
      }
    }
    if (mounted) setState(() {});
  }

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
      final repo = ref.read(spendsRepositoryProvider);
      late final CategoryOut saved;
      if (widget.existing == null) {
        saved = await repo.createCustomCategory(
          CategoryCreate(
            name: name,
            icon: _selectedIcon,
            color: _selectedColor,
          ),
        );
      } else {
        saved = await repo.updateCategory(
          widget.existing!.id,
          CategoryUpdate(
            name: name,
            icon: _selectedIcon,
            color: _selectedColor,
          ),
        );
      }
      await ref.read(authProvider.notifier).refreshAppConfig();
      refreshAllLedgerData(ref);
      if (mounted) Navigator.of(context).pop(saved.slug);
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
    final config = ref.watch(authProvider).config;
    final icons = CategoriesHelper.effectiveIcons(config);
    final palette = CategoriesHelper.effectivePalette(config);
    final previewColor = CategoriesHelper.parseHexColor(_selectedColor);
    final previewName =
        _nameCtrl.text.trim().isEmpty ? 'Preview' : _nameCtrl.text.trim();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, bottom: bottomInset + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.existing == null ? 'New spend category' : 'Edit category',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          // Live preview chip
          Center(
            child: Chip(
              avatar: Icon(
                CategoriesHelper.iconForName(_selectedIcon),
                size: 18,
                color: Colors.white,
              ),
              label: Text(
                previewName,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              backgroundColor: previewColor,
              side: BorderSide.none,
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    autofocus: widget.existing == null,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitting ? null : _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Category name (e.g. Toll)',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
                  ],
                  const SizedBox(height: 14),
                  Text('Color', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: palette.map((hex) {
                      final c = CategoriesHelper.parseHexColor(hex);
                      final selected = _selectedColor.toUpperCase() == hex.toUpperCase();
                      final usedByOther = (config?.categories ?? const <CategoryOut>[]).any(
                        (cat) =>
                            cat.id != widget.existing?.id &&
                            cat.color.toUpperCase() == hex.toUpperCase(),
                      );
                      return InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _submitting || usedByOther
                            ? (usedByOther
                                ? () => setState(() => _error = 'Color already used by another category')
                                : null)
                            : () => setState(() {
                                  _selectedColor = hex;
                                  _userPickedColor = true;
                                  _error = null;
                                }),
                        child: Opacity(
                          opacity: usedByOther ? 0.32 : 1.0,
                          child: Container(
                            width: 34,
                            height: 34,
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
                                ? const Icon(Icons.check, size: 18, color: Colors.white)
                                : (usedByOther
                                    ? const Icon(Icons.block, size: 14, color: Colors.white)
                                    : null),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text('Icon', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: icons.map((iconName) {
                      final selected = _selectedIcon == iconName;
                      return ChoiceChip(
                        selected: selected,
                        label: Icon(
                          CategoriesHelper.iconForName(iconName),
                          size: 20,
                          color: selected ? Colors.white : previewColor,
                        ),
                        selectedColor: previewColor,
                        onSelected: _submitting
                            ? null
                            : (_) => setState(() {
                                  _selectedIcon = iconName;
                                  _userPickedIcon = true;
                                }),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: (_submitting || _nameCtrl.text.trim().isEmpty) ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : const Text(AppStrings.save),
          ),
        ],
      ),
    );
  }
}
