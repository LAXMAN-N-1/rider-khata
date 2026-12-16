import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/custom_category_dialog.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

const _uuid = Uuid();
const List<int> _spendQuickRupees = [20, 50, 100, 250];

Future<void> showAddEntrySheet(
  BuildContext context, {
  int initialTab = 0,
  IncomeOut? editingIncome,
  SpendOut? editingSpend,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
      ),
      child: AddEntrySheet(
        initialTab: editingSpend != null ? 1 : initialTab,
        editingIncome: editingIncome,
        editingSpend: editingSpend,
      ),
    ),
  );
}

class AddEntrySheet extends ConsumerStatefulWidget {
  final int initialTab;
  final IncomeOut? editingIncome;
  final SpendOut? editingSpend;

  const AddEntrySheet({
    super.key,
    this.initialTab = 0,
    this.editingIncome,
    this.editingSpend,
  });

  @override
  ConsumerState<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<AddEntrySheet> {
  static final IndianAmountInputFormatter _indianMoneyFormatter =
      IndianAmountInputFormatter(maxDigits: 5);

  late int _segment;
  late DateTime _selectedDate;

  // Income controllers
  final _ordersAmountCtrl = TextEditingController();
  final _incentiveCtrl = TextEditingController();
  final _tipsCtrl = TextEditingController();
  final _ordersCountCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _incomeNoteCtrl = TextEditingController();
  final _setAsideAmountCtrl = TextEditingController();
  String? _selectedTargetId;

  // Spend controllers
  final _spendAmountCtrl = TextEditingController();
  final _spendNoteCtrl = TextEditingController();
  String? _selectedCategory;

  bool _submitting = false;
  String? _serverError;
  String? _incomeFieldError;
  String? _setAsideFieldError;
  String? _spendFieldError;
  String? _categoryFieldError;

  final _incomeErrKey = GlobalKey();
  final _spendErrKey = GlobalKey();

  bool get _isEditing => widget.editingIncome != null || widget.editingSpend != null;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialTab;
    _selectedDate = IstDateHelper.nowIst();

    final inc = widget.editingIncome;
    if (inc != null) {
      _segment = 0;
      _selectedDate = DateTime.tryParse(inc.entryDate) ?? _selectedDate;
      _ordersAmountCtrl.text = _wholeGroupedFromPaise(inc.orderEarningsPaise);
      _incentiveCtrl.text = _wholeGroupedFromPaise(inc.incentivePaise);
      _tipsCtrl.text = _wholeGroupedFromPaise(inc.tipsPaise);
      if (inc.ordersCount > 0) _ordersCountCtrl.text = '${inc.ordersCount}';
      final hrs = (double.tryParse(inc.hoursWorked) ?? 0).round();
      if (hrs > 0) _hoursCtrl.text = '$hrs';
      _incomeNoteCtrl.text = inc.note ?? '';
    }

    final spd = widget.editingSpend;
    if (spd != null) {
      _segment = 1;
      _selectedDate = DateTime.tryParse(spd.entryDate) ?? _selectedDate;
      _spendAmountCtrl.text = _wholeGroupedFromPaise(spd.amountPaise);
      _selectedCategory = spd.category;
      _spendNoteCtrl.text = spd.note ?? '';
    }

    _ordersAmountCtrl.addListener(_onFieldChanged);
    _incentiveCtrl.addListener(_onFieldChanged);
    _tipsCtrl.addListener(_onFieldChanged);
    _hoursCtrl.addListener(_onFieldChanged);
    _setAsideAmountCtrl.addListener(_onFieldChanged);
    _spendAmountCtrl.addListener(_onFieldChanged);
  }

  String _wholeGroupedFromPaise(int paise) {
    if (paise <= 0) return '';
    final whole = (paise + 50) ~/ 100;
    return MoneyFormatter.groupIndianDigits('$whole');
  }

  void _onFieldChanged() {
    if (mounted) {
      setState(() {
        _incomeFieldError = null;
        _setAsideFieldError = null;
        _spendFieldError = null;
        _serverError = null;
      });
    }
  }

  @override
  void dispose() {
    _ordersAmountCtrl.dispose();
    _incentiveCtrl.dispose();
    _tipsCtrl.dispose();
    _ordersCountCtrl.dispose();
    _hoursCtrl.dispose();
    _incomeNoteCtrl.dispose();
    _setAsideAmountCtrl.dispose();
    _spendAmountCtrl.dispose();
    _spendNoteCtrl.dispose();
    super.dispose();
  }

  int get _liveIncomeTotalPaise =>
      MoneyFormatter.parsePaise(_ordersAmountCtrl.text) +
      MoneyFormatter.parsePaise(_incentiveCtrl.text) +
      MoneyFormatter.parsePaise(_tipsCtrl.text);

  bool get _isIncomeValid {
    final hoursVal = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
    if (_liveIncomeTotalPaise <= 0 && hoursVal <= 0) return false;
    final maxPaise =
        ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    if (MoneyFormatter.parsePaise(_ordersAmountCtrl.text) > maxPaise ||
        MoneyFormatter.parsePaise(_incentiveCtrl.text) > maxPaise ||
        MoneyFormatter.parsePaise(_tipsCtrl.text) > maxPaise) {
      return false;
    }
    return true;
  }

  bool get _isSpendValid {
    final limits = ref.read(authProvider).config?.limits;
    final minPaise = limits?.spendMinPaise ?? 100;
    final maxPaise = limits?.spendMaxPaise ?? 9999900;
    final amountPaise = MoneyFormatter.parsePaise(_spendAmountCtrl.text);
    return amountPaise >= minPaise &&
        amountPaise <= maxPaise &&
        _selectedCategory != null &&
        _selectedCategory!.isNotEmpty;
  }

  Future<void> _pickDate() async {
    final today = IstDateHelper.nowIst();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: today,
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _scrollErrorIntoView(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 220),
        alignment: 0.2,
      );
    }
  }

  Future<void> _saveIncome() async {
    final orderPaise = MoneyFormatter.parsePaise(_ordersAmountCtrl.text);
    final incentivePaise = MoneyFormatter.parsePaise(_incentiveCtrl.text);
    final tipsPaise = MoneyFormatter.parsePaise(_tipsCtrl.text);
    final totalPaise = orderPaise + incentivePaise + tipsPaise;
    final ordersCount = int.tryParse(_ordersCountCtrl.text.trim()) ?? 0;
    final hoursInt = int.tryParse(_hoursCtrl.text.trim()) ?? 0;

    if (totalPaise <= 0 && hoursInt <= 0) {
      setState(() => _incomeFieldError = AppStrings.errIncomeZero);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_incomeErrKey));
      return;
    }

    final maxPaise =
        ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    if (orderPaise > maxPaise || incentivePaise > maxPaise || tipsPaise > maxPaise) {
      setState(
        () => _incomeFieldError =
            'Each field can be at most ${MoneyFormatter.formatInr(maxPaise)}',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_incomeErrKey));
      return;
    }

    final setAsidePaise = MoneyFormatter.parsePaise(_setAsideAmountCtrl.text);
    TargetOut? setAsideTarget;
    if (!_isEditing && _selectedTargetId != null && setAsidePaise > 0) {
      final targets = ref.read(targetsListProvider).valueOrNull ?? const <TargetOut>[];
      setAsideTarget = targets.where((t) => t.id == _selectedTargetId).firstOrNull;
      if (setAsideTarget != null && setAsidePaise > setAsideTarget.remainingPaise) {
        setState(
          () => _setAsideFieldError =
              'Exceeds remaining balance (${MoneyFormatter.formatInr(setAsideTarget!.remainingPaise)})',
        );
        return;
      }
    }

    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final repo = ref.read(incomeRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _incomeNoteCtrl.text.trim().isEmpty ? null : _incomeNoteCtrl.text.trim();
    final hoursStr = hoursInt <= 0 ? '0.00' : '$hoursInt.00';

    try {
      if (widget.editingIncome != null) {
        await repo.updateIncome(
          widget.editingIncome!.id,
          IncomeUpdate(
            entryDate: dateStr,
            orderEarningsPaise: orderPaise,
            incentivePaise: incentivePaise,
            tipsPaise: tipsPaise,
            ordersCount: ordersCount,
            hoursWorked: hoursStr,
            note: note,
          ),
          clientId: widget.editingIncome!.clientId,
        );
      } else {
        final createdIncome = await repo.createIncome(
          IncomeCreate(
            entryDate: dateStr,
            orderEarningsPaise: orderPaise,
            incentivePaise: incentivePaise,
            tipsPaise: tipsPaise,
            ordersCount: ordersCount,
            hoursWorked: hoursStr,
            note: note,
            clientId: _uuid.v4(),
          ),
        );
        if (setAsideTarget != null && setAsidePaise > 0) {
          await ref.read(targetsRepositoryProvider).addContribution(
                setAsideTarget.id,
                ContributionCreate(
                  amountPaise: setAsidePaise,
                  contributionDate: dateStr,
                  incomeEntryId: createdIncome.id,
                  clientId: _uuid.v4(),
                ),
              );
        }
      }

      refreshAllLedgerData(ref);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.editingIncome != null ? AppStrings.entryUpdated : AppStrings.entrySaved,
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveSpend() async {
    final amountPaise = MoneyFormatter.parsePaise(_spendAmountCtrl.text);
    final limits = ref.read(authProvider).config?.limits;
    final minPaise = limits?.spendMinPaise ?? 100;
    final maxPaise = limits?.spendMaxPaise ?? 9999900;

    if (amountPaise < minPaise || amountPaise > maxPaise) {
      setState(
        () => _spendFieldError =
            'Enter ${MoneyFormatter.formatInr(minPaise)} to ${MoneyFormatter.formatInr(maxPaise)}',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollErrorIntoView(_spendErrKey));
      return;
    }
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      setState(() => _categoryFieldError = AppStrings.errSelectCategory);
      return;
    }

    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final repo = ref.read(spendsRepositoryProvider);
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final note = _spendNoteCtrl.text.trim().isEmpty ? null : _spendNoteCtrl.text.trim();
    final matchedCat = CategoriesHelper.effectiveCategories(ref.read(authProvider).config)
        .where((c) => c.slug == _selectedCategory)
        .firstOrNull;

    try {
      if (widget.editingSpend != null) {
        await repo.updateSpend(
          widget.editingSpend!.id,
          SpendUpdate(
            entryDate: dateStr,
            amountPaise: amountPaise,
            category: _selectedCategory,
            categoryId: matchedCat != null && !matchedCat.id.startsWith('default-')
                ? matchedCat.id
                : null,
            note: note,
          ),
          clientId: widget.editingSpend!.clientId,
        );
      } else {
        await repo.createSpend(
          SpendCreate(
            entryDate: dateStr,
            amountPaise: amountPaise,
            category: _selectedCategory!,
            categoryId: matchedCat != null && !matchedCat.id.startsWith('default-')
                ? matchedCat.id
                : null,
            note: note,
            clientId: _uuid.v4(),
          ),
        );
      }

      refreshAllLedgerData(ref);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.editingSpend != null ? AppStrings.entryUpdated : AppStrings.entrySaved,
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmAndDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.confirmDeleteTitle),
        content: const Text(AppStrings.confirmDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    try {
      if (widget.editingIncome != null) {
        final id = widget.editingIncome!.id;
        final cid = widget.editingIncome!.clientId;
        final repo = ref.read(incomeRepositoryProvider);
        await repo.deleteIncome(id, clientId: cid);
        refreshAllLedgerData(ref);
        nav.pop();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text(AppStrings.entryDeleted),
            action: id.startsWith('offline-')
                ? null
                : SnackBarAction(
                    label: AppStrings.undo,
                    onPressed: () async {
                      await repo.restoreIncome(id);
                      refreshAllLedgerData(ref);
                    },
                  ),
          ),
        );
      } else if (widget.editingSpend != null) {
        final id = widget.editingSpend!.id;
        final cid = widget.editingSpend!.clientId;
        final repo = ref.read(spendsRepositoryProvider);
        await repo.deleteSpend(id, clientId: cid);
        refreshAllLedgerData(ref);
        nav.pop();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text(AppStrings.entryDeleted),
            action: id.startsWith('offline-')
                ? null
                : SnackBarAction(
                    label: AppStrings.undo,
                    onPressed: () async {
                      await repo.restoreSpend(id);
                      refreshAllLedgerData(ref);
                    },
                  ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _serverError = e.detail);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(authProvider).config;
    final categories = CategoriesHelper.effectiveCategories(config);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final dateStr = IstDateHelper.formatYyyyMmDd(_selectedDate);
    final canSave = _segment == 0 ? _isIncomeValid : _isSpendValid;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: compact Toggle + Date chip (no "Log Entry" heading)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                if (_isEditing)
                  Expanded(
                    child: Text(
                      widget.editingIncome != null
                          ? AppStrings.editIncomeTitle
                          : AppStrings.editSpendTitle,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  )
                else
                  Expanded(
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<int>(
                          value: 0,
                          label: Text(AppStrings.addIncomeTab),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          label: Text(AppStrings.addSpendTab),
                        ),
                      ],
                      selected: {_segment},
                      onSelectionChanged: _submitting
                          ? null
                          : (sel) => setState(() {
                                _segment = sel.first;
                                _serverError = null;
                                _incomeFieldError = null;
                                _spendFieldError = null;
                                _categoryFieldError = null;
                              }),
                    ),
                  ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 15),
                  label: Text(
                    IstDateHelper.formatFriendlyDate(dateStr),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  onPressed: _submitting ? null : _pickDate,
                ),
                if (_isEditing)
                  IconButton(
                    tooltip: AppStrings.delete,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: _submitting ? null : _confirmAndDelete,
                    icon: const Icon(Icons.delete_outline, color: AppColors.negativeRed),
                  ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_serverError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryRed.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primaryRed),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.primaryRed, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _serverError!,
                              style: const TextStyle(
                                color: AppColors.primaryRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_segment == 0) ...[
                    _MoneyField(
                      controller: _ordersAmountCtrl,
                      label: 'Order earnings (${MoneyFormatter.currencySymbol})',
                      autofocus: !_isEditing,
                      formatter: _indianMoneyFormatter,
                      action: TextInputAction.next,
                      errorText: _incomeFieldError,
                      errorKey: _incomeErrKey,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _MoneyField(
                            controller: _incentiveCtrl,
                            label: 'Incentive (${MoneyFormatter.currencySymbol})',
                            formatter: _indianMoneyFormatter,
                            action: TextInputAction.next,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MoneyField(
                            controller: _tipsCtrl,
                            label: 'Tips (${MoneyFormatter.currencySymbol})',
                            formatter: _indianMoneyFormatter,
                            action: TextInputAction.done,
                            onSubmitted: (_) {
                              if (_isIncomeValid && !_submitting) _saveIncome();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.successGreen.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total earned',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            MoneyFormatter.formatInr(_liveIncomeTotalPaise, showPlusSign: true),
                            style: AppTheme.tabularAmountStyle.copyWith(
                              color: AppColors.successGreen,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text(
                          'More details',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        subtitle: const Text(
                          'Orders, hours, note & set aside',
                          style: TextStyle(fontSize: 12),
                        ),
                        children: [
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _ordersCountCtrl,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  decoration: const InputDecoration(
                                    labelText: AppStrings.ordersCountLabel,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _hoursCtrl,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  decoration: const InputDecoration(
                                    labelText: AppStrings.hoursWorkedLabel,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _incomeNoteCtrl,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) {
                              if (_isIncomeValid && !_submitting) _saveIncome();
                            },
                            decoration: const InputDecoration(labelText: AppStrings.noteLabel),
                          ),
                          if (!_isEditing) _buildSetAsideSection(),
                        ],
                      ),
                    ),
                  ] else ...[
                    _MoneyField(
                      controller: _spendAmountCtrl,
                      label: 'Amount (${MoneyFormatter.currencySymbol})',
                      autofocus: !_isEditing,
                      formatter: _indianMoneyFormatter,
                      largeFont: true,
                      action: TextInputAction.next,
                      errorText: _spendFieldError,
                      errorKey: _spendErrKey,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _spendQuickRupees.map((amt) {
                        return ActionChip(
                          label: Text('${MoneyFormatter.currencySymbol}$amt'),
                          onPressed: _submitting
                              ? null
                              : () {
                                  _spendAmountCtrl.text =
                                      MoneyFormatter.groupIndianDigits('$amt');
                                },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppStrings.categoryLabel,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    if (_categoryFieldError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _categoryFieldError!,
                        style: const TextStyle(color: AppColors.primaryRed, fontSize: 12.5),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ...categories.map((cat) {
                          final selected = _selectedCategory == cat.slug;
                          final color = CategoriesHelper.parseHexColor(cat.color);
                          return ChoiceChip(
                            selected: selected,
                            onSelected: _submitting
                                ? null
                                : (_) => setState(() {
                                      _selectedCategory = cat.slug;
                                      _categoryFieldError = null;
                                    }),
                            avatar: Icon(
                              CategoriesHelper.iconForName(cat.icon),
                              size: 18,
                              color: selected ? Colors.white : color,
                            ),
                            label: Text(cat.name),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            selectedColor: color,
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : null,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                            ),
                          );
                        }),
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 18),
                          label: const Text('+ Custom'),
                          onPressed: _submitting ? null : _createCustomCategory,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _spendNoteCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (_isSpendValid && !_submitting) _saveSpend();
                      },
                      decoration: const InputDecoration(labelText: AppStrings.noteLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Pinned Save button outside scroll view directly above the keyboard
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            width: double.infinity,
            child: FilledButton(
              onPressed: (_submitting || !canSave)
                  ? null
                  : (_segment == 0 ? _saveIncome : _saveSpend),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Text(AppStrings.save),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createCustomCategory() async {
    final slug = await showCreateCustomCategoryDialog(context);
    if (slug != null && mounted) {
      setState(() {
        _selectedCategory = slug;
        _categoryFieldError = null;
      });
    }
  }

  Widget _buildSetAsideSection() {
    final targets = ref.watch(targetsListProvider).valueOrNull ?? const <TargetOut>[];
    final active = targets
        .where((t) => t.status == 'active' && t.remainingPaise > 0)
        .toList();
    if (active.isEmpty) return const SizedBox.shrink();

    final validSelection = active.any((t) => t.id == _selectedTargetId)
        ? _selectedTargetId
        : null;
    final setAsidePaise = MoneyFormatter.parsePaise(_setAsideAmountCtrl.text);

    final dashNet = ref.watch(dashboardTodayProvider).valueOrNull?.netProfitPaise ?? 0;
    final isToday = IstDateHelper.formatYyyyMmDd(_selectedDate) == IstDateHelper.todayIstString();
    final netEstimate = isToday ? (dashNet + _liveIncomeTotalPaise) : _liveIncomeTotalPaise;
    final exceedsNet = validSelection != null && setAsidePaise > 0 && setAsidePaise > netEstimate;

    final tenPercentWhole = ((_liveIncomeTotalPaise * 0.10) / 100).round();
    final fullNetWhole = (netEstimate / 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          'Set aside for a target (optional)',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: validSelection,
          decoration: const InputDecoration(
            labelText: 'Pick target',
            prefixIcon: Icon(Icons.savings_outlined),
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('None'),
            ),
            ...active.map(
              (t) => DropdownMenuItem<String?>(
                value: t.id,
                child: Text(
                  '${t.name} (${MoneyFormatter.formatInr(t.remainingPaise)} left)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: _submitting
              ? null
              : (val) => setState(() => _selectedTargetId = val),
        ),
        if (validSelection != null) ...[
          const SizedBox(height: 10),
          _MoneyField(
            controller: _setAsideAmountCtrl,
            label: 'Set aside amount (${MoneyFormatter.currencySymbol})',
            formatter: _indianMoneyFormatter,
            action: TextInputAction.done,
            errorText: _setAsideFieldError,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              if (tenPercentWhole > 0)
                ActionChip(
                  label: Text('10% (${MoneyFormatter.formatInr(tenPercentWhole * 100)})'),
                  onPressed: () => _setAsideAmountCtrl.text =
                      MoneyFormatter.groupIndianDigits('$tenPercentWhole'),
                ),
              if (fullNetWhole > 0)
                ActionChip(
                  label: Text('Full net (${MoneyFormatter.formatInr(fullNetWhole * 100)})'),
                  onPressed: () => _setAsideAmountCtrl.text =
                      MoneyFormatter.groupIndianDigits('$fullNetWhole'),
                ),
            ],
          ),
        ],
        if (exceedsNet) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade700),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber_outlined, color: Colors.amber, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'This is more than your net profit, but you can still save it.',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputFormatter formatter;
  final bool autofocus;
  final bool largeFont;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final Key? errorKey;

  const _MoneyField({
    required this.controller,
    required this.label,
    required this.formatter,
    this.autofocus = false,
    this.largeFont = false,
    this.action = TextInputAction.next,
    this.onSubmitted,
    this.errorText,
    this.errorKey,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: errorKey,
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: action,
      onSubmitted: onSubmitted,
      inputFormatters: [formatter],
      style: largeFont
          ? AppTheme.tabularAmountStyle.copyWith(fontSize: 22)
          : AppTheme.tabularAmountStyle.copyWith(fontSize: 17),
      decoration: InputDecoration(
        labelText: label,
        prefixText: '${MoneyFormatter.currencySymbol} ',
        errorText: errorText,
      ),
    );
  }
}
