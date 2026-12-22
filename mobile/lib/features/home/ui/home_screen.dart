import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/categories_helper.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/custom_category_dialog.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/christmas/festive_celebration_overlay.dart';
import 'package:rider_khata/events/christmas/festive_feedback.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/christmas/nativity_card.dart';
import 'package:rider_khata/events/christmas/santa_scooter_banner.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/entries/ui/add_entry_sheet.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/fuel/ui/vehicle_settings_sheet.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/orders/ui/add_order_sheet.dart';
import 'package:rider_khata/features/orders/ui/duty_sheets.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';

const _uuid = Uuid();

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);

  bool _refreshing = false;
  bool _showGoalCelebration = false;
  bool _goalCheckedThisSession = false;
  String? _dismissedNativityDate;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      _scrollOffset.value = _scrollController.offset;
    });
    _loadFestiveDismissals();
  }

  Future<void> _loadFestiveDismissals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _dismissedNativityDate = prefs.getString('christmas_nativity_dismissed_date');
      });
    } catch (_) {}
  }

  Future<void> _dismissNativityForDate(String dateKey) async {
    setState(() => _dismissedNativityDate = dateKey);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('christmas_nativity_dismissed_date', dateKey);
    } catch (_) {}
  }

  Future<void> _maybeTriggerGoalCelebration(
    HomeMoneyOut home,
    EventTheme? activeEvent,
    bool festiveSoundsEnabled,
  ) async {
    if (_goalCheckedThisSession) return;
    _goalCheckedThisSession = true;
    if (!home.goalReached ||
        activeEvent == null ||
        !activeEvent.hasEffect(EventEffect.goalCelebration)) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = '${activeEvent.id}_goal_celebrated';
      if (prefs.getBool(key) == true) return;
      await prefs.setBool(key, true);
      if (!mounted) return;
      setState(() => _showGoalCelebration = true);
      await playGentleFestiveJingle(enabled: festiveSoundsEnabled);
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  String _firstName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String _timeOfDayGreeting(DateTime istNow, String firstName) {
    final hour = istNow.hour;
    final prefix = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return firstName.isEmpty ? '$prefix, rider' : '$prefix, $firstName';
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final homeAsync = ref.watch(homeMoneyProvider);
    final period = ref.watch(homePeriodProvider);
    final metric = ref.watch(homeMetricProvider);
    final quickAddsAsync = ref.watch(quickAddsProvider);
    final activeEvent = ref.watch(activeEventProvider);
    final eventState = ref.watch(eventControllerProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final user = auth.user;

    final istNow = ref
        .read(eventControllerProvider.notifier)
        .effectiveNowUtc()
        .add(const Duration(hours: 5, minutes: 30));
    final istDateKey =
        '${istNow.year}-${istNow.month.toString().padLeft(2, '0')}-${istNow.day.toString().padLeft(2, '0')}';
    final isChristmasEveOrDay = istNow.month == 12 && (istNow.day == 24 || istNow.day == 25);
    final showNativityCard =
        activeEvent?.hasEffect(EventEffect.nativityCard) == true &&
            isChristmasEveOrDay &&
            _dismissedNativityDate != istDateKey;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          user == null ? AppStrings.appName : 'Hi, ${_firstName(user.name)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (activeEvent != null && _refreshing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: 22,
                height: 22,
                child: Icon(Icons.ac_unit, color: ChristmasColors.gold, size: 22),
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => refreshAllLedgerData(ref),
            icon: const Icon(Icons.refresh_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                if (activeEvent?.hasEffect(EventEffect.stringLights) == true)
                  StringLightsBar(reduceMotion: reduceMotion),
                Expanded(
                  child: RefreshIndicator(
                    color: activeEvent
                        ?.paletteFor(Theme.of(context).brightness)
                        .accentPrimary,
                    onRefresh: () async {
                      if (mounted) setState(() => _refreshing = true);
                      try {
                        refreshAllLedgerData(ref);
                        await ref.read(homeMoneyProvider.future);
                      } finally {
                        if (mounted) setState(() => _refreshing = false);
                      }
                    },
                    child: homeAsync.when(
                      loading: () => const HomeSkeletonView(),
                      error: (err, _) => ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.cloud_off_outlined,
                                    size: 42,
                                    color: AppColors.primaryRed,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(err.toString(), textAlign: TextAlign.center),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed: () => refreshAllLedgerData(ref),
                                    icon: const Icon(Icons.refresh_outlined),
                                    label: const Text(AppStrings.retry),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      data: (home) {
                        final quickAdds = quickAddsAsync.valueOrNull ?? const <QuickAddOut>[];
                        Future.microtask(
                          () => _maybeTriggerGoalCelebration(
                            home,
                            activeEvent,
                            eventState.festiveSoundsEnabled,
                          ),
                        );
                        return ListView(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          children: [
                            if (activeEvent != null) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _timeOfDayGreeting(
                                        istNow,
                                        user == null ? '' : _firstName(user.name),
                                      ),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    Text(
                                      activeEvent.greetingTitle,
                                      style: TextStyle(
                                        fontFamily: activeEvent.displayFontFamily,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(context).colorScheme.primary,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (activeEvent.hasEffect(EventEffect.headerScene)) ...[
                                ValueListenableBuilder<double>(
                                  valueListenable: _scrollOffset,
                                  builder: (context, offset, _) =>
                                      SnowyVillageHeader(parallaxOffset: offset),
                                ),
                                const SizedBox(height: 8),
                              ],
                              if (activeEvent.hasEffect(EventEffect.santaScooter)) ...[
                                SantaScooterBanner(
                                  reduceMotion: reduceMotion,
                                  fontFamily: activeEvent.displayFontFamily,
                                  onAddOrder: () => showAddOrderSheet(context),
                                  onAddSpend: () => showAddEntrySheet(context, initialTab: 1),
                                  onOpenFuel: () => context.push('/fuel'),
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (showNativityCard) ...[
                                NativityGreetingCard(
                                  fontFamily: activeEvent.displayFontFamily,
                                  reduceMotion: reduceMotion,
                                  onDismiss: () => _dismissNativityForDate(istDateKey),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ],
                            // 1. Money card (Today | Week | Month + Profit | Earnings)
                            _HomeMoneyCard(
                              home: home,
                              period: period,
                              metric: metric,
                              useFestiveComponents:
                                  activeEvent?.hasEffect(EventEffect.themedComponents) == true,
                              onSelectPeriod: (p) =>
                                  ref.read(homePeriodProvider.notifier).select(p),
                              onSelectMetric: (m) =>
                                  ref.read(homeMetricProvider.notifier).select(m),
                              onEditGoal: () =>
                                  _showEditGoalDialog(context, ref, home.dailyGoalPaise),
                              onWhyNumber: () => _showWhyMoneyDialog(context, home),
                            ),
                            const SizedBox(height: 12),
                            // 2. Today's duty card (orders, km, hours, tally badge, Start/End duty)
                            _TodayDutyCard(
                              home: home,
                              onAddOrder: () => showAddOrderSheet(context),
                              onStartDuty: () => showStartDutySheet(
                                context,
                                date: IstDateHelper.todayIstString(),
                                lastOdometerKm: home.fuel?.lastOdometerKm,
                              ),
                              onEndDuty: () async {
                                final todayStr = IstDateHelper.todayIstString();
                                final day = await ref
                                    .read(ordersRepositoryProvider)
                                    .getDayMetrics(todayStr);
                                if (!context.mounted) return;
                                await showEndDutySheet(
                                  context,
                                  day: day,
                                  lastOdometerKm: home.fuel?.lastOdometerKm,
                                );
                              },
                              onEditDayTotal: () async {
                                final todayStr = IstDateHelper.todayIstString();
                                final day = await ref
                                    .read(ordersRepositoryProvider)
                                    .getDayMetrics(todayStr);
                                if (!context.mounted) return;
                                await showEndDutySheet(
                                  context,
                                  day: day,
                                  lastOdometerKm: home.fuel?.lastOdometerKm,
                                );
                              },
                              onTapTargetsBadge: () => DefaultTabController.maybeOf(context),
                            ),
                            const SizedBox(height: 12),
                            // 3. Quick Add card (4 chips + More, Petrol asks optional Odometer)
                            _QuickAddCard(
                              quickAdds: quickAdds,
                              config: auth.config,
                              onTapQuickAdd: (qa) => _handleQuickAddTap(context, ref, qa, home),
                              onLongPressQuickAdd: (qa) =>
                                  _showQuickAddManageDialog(context, ref, qa, auth.config),
                              onTapNew: () => _showQuickAddFormDialog(
                                context,
                                ref,
                                null,
                                auth.config,
                                quickAdds,
                              ),
                            ),
                            if (home.fuel != null) ...[
                              const SizedBox(height: 12),
                              // 4. Bike card
                              _HomeFuelCard(
                                fuel: home.fuel!,
                                onTap: () => context.push('/fuel'),
                                onUpdateOdometer: () => showUpdateOdometerDialog(context, ref),
                              ),
                            ],
                            if ((home.insights?.isNotEmpty ?? false)) ...[
                              const SizedBox(height: 12),
                              // 5. One insight at a time (swipe for more)
                              _SwipeableInsightsCard(insights: home.insights!),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (_showGoalCelebration && activeEvent != null)
              Positioned.fill(
                child: GoalCelebrationOverlay(
                  fontFamily: activeEvent.displayFontFamily,
                  reduceMotion: reduceMotion,
                  onDismiss: () => setState(() => _showGoalCelebration = false),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showWhyMoneyDialog(BuildContext context, HomeMoneyOut home) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('How this is calculated'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Period: ${IstDateHelper.formatFriendlyDate(home.fromDate)} – ${IstDateHelper.formatFriendlyDate(home.toDate)}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            _FormulaRow('Earned', MoneyFormatter.formatInr(home.earnedPaise, showPlusSign: true)),
            _FormulaRow('Spent', '-${MoneyFormatter.formatInr(home.spentPaise)}'),
            const Divider(height: 14),
            _FormulaRow('Net profit', MoneyFormatter.formatInr(home.netProfitPaise, showPlusSign: true)),
            if (home.earningsPerKmPaise != null)
              _FormulaRow(
                'Earnings / km (${home.kmCoverageDays} of ${home.totalLoggedDays} days)',
                MoneyFormatter.formatInr(home.earningsPerKmPaise!, showDecimals: true),
              ),
            const SizedBox(height: 8),
            Text(
              'Day earnings come from closed day entries, or live orders when duty is still open — never double counted.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleQuickAddTap(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut qa,
    HomeMoneyOut home,
  ) async {
    final config = ref.read(authProvider).config;
    final catMatch = CategoriesHelper.effectiveCategories(config)
        .where((c) => c.slug == qa.category)
        .firstOrNull;
    final isPetrol = qa.category == 'petrol' || catMatch?.systemKey == 'petrol';

    if (isPetrol && context.mounted) {
      final result = await _showPetrolOdoPrompt(
        context,
        qa: qa,
        lastOdometerKm: home.fuel?.lastOdometerKm,
        lastRatePaise: home.fuel?.lastRatePerLitrePaise,
      );
      if (result == null || !context.mounted) return;
      if (result.odometerKm != null && result.litres != null && result.ratePaise != null) {
        await _logPetrolQuickAddWithOdo(
          context,
          ref,
          qa: qa,
          odometerKm: result.odometerKm!,
          litres: result.litres!,
          ratePaise: result.ratePaise!,
        );
        return;
      }
    }

    if (!context.mounted) return;
    await _logQuickAddSpend(context, ref, qa);
  }

  Future<_PetrolQuickOdoResult?> _showPetrolOdoPrompt(
    BuildContext context, {
    required QuickAddOut qa,
    String? lastOdometerKm,
    int? lastRatePaise,
  }) {
    final odoCtrl = TextEditingController();
    final rateCtrl = TextEditingController(
      text: lastRatePaise != null && lastRatePaise > 0
          ? (lastRatePaise / 100.0).toStringAsFixed(2)
          : '',
    );
    return showDialog<_PetrolQuickOdoResult>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${qa.label} (${MoneyFormatter.formatInr(qa.amountPaise)})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add odometer now to track mileage, or skip to mark for later.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: odoCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d?)?')),
              ],
              decoration: InputDecoration(
                labelText: 'Odometer now? (optional)',
                suffixText: 'km',
                helperText: lastOdometerKm != null ? 'Last: $lastOdometerKm km' : null,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: rateCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d{0,2})?')),
              ],
              decoration: InputDecoration(
                labelText: 'Petrol rate (₹/L)',
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(const _PetrolQuickOdoResult.skip()),
            child: const Text('Skip odometer'),
          ),
          FilledButton(
            onPressed: () {
              final odo = double.tryParse(odoCtrl.text.trim());
              final rate = double.tryParse(rateCtrl.text.trim());
              if (odo == null || rate == null || rate < 50 || rate > 250) {
                Navigator.of(ctx).pop(const _PetrolQuickOdoResult.skip());
                return;
              }
              final litres = (qa.amountPaise / 100.0) / rate;
              Navigator.of(ctx).pop(
                _PetrolQuickOdoResult(
                  odometerKm: odo,
                  litres: litres,
                  ratePaise: (rate * 100).round(),
                ),
              );
            },
            child: const Text('Save fill'),
          ),
        ],
      ),
    );
  }

  Future<void> _logPetrolQuickAddWithOdo(
    BuildContext context,
    WidgetRef ref, {
    required QuickAddOut qa,
    required double odometerKm,
    required double litres,
    required int ratePaise,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final fuelRepo = ref.read(fuelRepositoryProvider);
    try {
      final created = await fuelRepo.createFuelLog(
        FuelLogCreate(
          logDate: IstDateHelper.todayIstString(),
          odometerKm: odometerKm.toStringAsFixed(1),
          litres: litres.toStringAsFixed(2),
          pricePerLitrePaise: ratePaise,
          amountPaise: qa.amountPaise,
          isFullTank: true,
          note: qa.label,
          clientId: _uuid.v4(),
        ),
      );
      refreshAllLedgerData(ref);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(
              created.mileageKmPerL != null
                  ? 'Fuel logged (${MoneyFormatter.formatInr(qa.amountPaise)}) • ${created.mileageKmPerL} km/l'
                  : 'Fuel logged (${MoneyFormatter.formatInr(qa.amountPaise)}) @ ${odometerKm.toStringAsFixed(1)} km',
            ),
            action: SnackBarAction(
              label: AppStrings.undo,
              onPressed: () async {
                await fuelRepo.deleteFuelLog(created.id, clientId: created.clientId);
                refreshAllLedgerData(ref);
              },
            ),
          ),
        );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.detail)));
    }
  }

  Future<void> _logQuickAddSpend(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut qa,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(spendsRepositoryProvider);
    try {
      final created = await repo.createSpend(
        SpendCreate(
          entryDate: IstDateHelper.todayIstString(),
          amountPaise: qa.amountPaise,
          category: qa.category,
          note: qa.label,
          clientId: _uuid.v4(),
        ),
      );
      refreshAllLedgerData(ref);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(
              created.id.startsWith('offline-')
                  ? 'Saved offline: ${qa.label} (${MoneyFormatter.formatInr(qa.amountPaise)})'
                  : 'Logged ${qa.label} (${MoneyFormatter.formatInr(qa.amountPaise)})',
            ),
            action: SnackBarAction(
              label: AppStrings.undo,
              onPressed: () async {
                await repo.deleteSpend(created.id, clientId: created.clientId);
                refreshAllLedgerData(ref);
              },
            ),
          ),
        );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.detail)));
    }
  }

  Future<void> _showEditGoalDialog(
    BuildContext context,
    WidgetRef ref,
    int currentGoalPaise,
  ) async {
    final maxPaise = ref.read(authProvider).config?.limits.incomeMaxPaise ?? 9999900;
    final newPaise = await showDialog<int>(
      context: context,
      builder: (_) => _EditGoalDialog(
        initialGoalPaise: currentGoalPaise,
        maxGoalPaise: maxPaise,
      ),
    );
    if (newPaise != null && context.mounted) {
      try {
        await ref.read(authProvider.notifier).updateMe(
              UpdateMeRequest(dailyGoalPaise: newPaise),
            );
        refreshAllLedgerData(ref);
      } on ApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
        }
      }
    }
  }

  Future<void> _showQuickAddManageDialog(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut qa,
    AppConfigOut? config,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text('${AppStrings.edit} "${qa.label}"'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.primaryRed),
              title: const Text(
                AppStrings.delete,
                style: TextStyle(color: AppColors.primaryRed),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );

    if (!context.mounted) return;
    if (action == 'edit') {
      final list = ref.read(quickAddsProvider).valueOrNull ?? const <QuickAddOut>[];
      await _showQuickAddFormDialog(context, ref, qa, config, list);
    } else if (action == 'delete') {
      try {
        await ref.read(dashboardRepositoryProvider).deleteQuickAdd(qa.id);
        refreshAllLedgerData(ref);
      } on ApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
        }
      }
    }
  }

  Future<void> _showQuickAddFormDialog(
    BuildContext context,
    WidgetRef ref,
    QuickAddOut? existing,
    AppConfigOut? config,
    List<QuickAddOut> currentQuickAdds,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _QuickAddFormDialog(
        existing: existing,
        config: config,
        existingItems: currentQuickAdds,
      ),
    );
    if (saved == true) {
      refreshAllLedgerData(ref);
    }
  }
}

class _PetrolQuickOdoResult {
  final double? odometerKm;
  final double? litres;
  final int? ratePaise;

  const _PetrolQuickOdoResult({
    this.odometerKm,
    this.litres,
    this.ratePaise,
  });

  const _PetrolQuickOdoResult.skip()
      : odometerKm = null,
        litres = null,
        ratePaise = null;
}

class _FormulaRow extends StatelessWidget {
  final String label;
  final String value;

  const _FormulaRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label)),
          Text(value, style: AppTheme.tabularAmountStyle.copyWith(fontSize: 13.5)),
        ],
      ),
    );
  }
}

class _HomeMoneyCard extends StatelessWidget {
  final HomeMoneyOut home;
  final String period;
  final String metric;
  final bool useFestiveComponents;
  final ValueChanged<String> onSelectPeriod;
  final ValueChanged<String> onSelectMetric;
  final VoidCallback onEditGoal;
  final VoidCallback onWhyNumber;

  const _HomeMoneyCard({
    required this.home,
    required this.period,
    required this.metric,
    this.useFestiveComponents = false,
    required this.onSelectPeriod,
    required this.onSelectMetric,
    required this.onEditGoal,
    required this.onWhyNumber,
  });

  @override
  Widget build(BuildContext context) {
    final isProfit = metric == 'profit';
    final isPositive = home.headlineAmountPaise >= 0;
    final accent = isPositive ? AppColors.successGreen : AppColors.negativeRed;
    final pct = (double.tryParse(home.goalProgressPercent) ?? 0).clamp(0.0, 100.0);
    final changeNum = double.tryParse(home.changePercent ?? '');

    return Card(
      color: accent.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.28)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onWhyNumber,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Period & Metric toggles
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      segments: const [
                        ButtonSegment(value: 'today', label: Text('Today')),
                        ButtonSegment(value: 'week', label: Text('Week')),
                        ButtonSegment(value: 'month', label: Text('Month')),
                      ],
                      selected: {period},
                      onSelectionChanged: (sel) => onSelectPeriod(sel.first),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    segments: const [
                      ButtonSegment(value: 'profit', label: Text('Profit')),
                      ButtonSegment(value: 'earnings', label: Text('Earned')),
                    ],
                    selected: {metric},
                    onSelectionChanged: (sel) => onSelectMetric(sel.first),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isProfit
                              ? (period == 'today'
                                  ? 'Net Profit Today'
                                  : (period == 'week' ? 'Net Profit (Week)' : 'Net Profit (Month)'))
                              : (period == 'today'
                                  ? 'Earnings Today'
                                  : (period == 'week' ? 'Earnings (Week)' : 'Earnings (Month)')),
                          style: TextStyle(fontWeight: FontWeight.w700, color: accent),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          MoneyFormatter.formatInr(
                            home.headlineAmountPaise,
                            showPlusSign: isProfit,
                          ),
                          style: AppTheme.tabularAmountStyle.copyWith(
                            fontSize: 30,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                            Text(
                              '${home.keepPercent}% kept',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: accent),
                            ),
                            if (changeNum != null)
                              Text(
                                '${changeNum >= 0 ? '▲' : '▼'} ${changeNum.abs().toStringAsFixed(0)}% vs prev',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  color: changeNum >= 0
                                      ? AppColors.successGreen
                                      : AppColors.negativeRed,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (period == 'today') ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: onEditGoal,
                      child: Column(
                        children: [
                          if (useFestiveComponents)
                            WreathGoalRing(
                              progress: pct / 100.0,
                              goalReached: home.goalReached,
                              size: 76,
                              centerChild: Text(
                                '${pct.round()}%',
                                style: AppTheme.tabularAmountStyle.copyWith(fontSize: 12),
                              ),
                            )
                          else
                            SizedBox(
                              width: 72,
                              height: 72,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircularProgressIndicator(
                                    value: pct / 100.0,
                                    strokeWidth: 7,
                                    backgroundColor:
                                        Theme.of(context).dividerColor.withValues(alpha: 0.25),
                                    color: home.goalReached
                                        ? AppColors.successGreen
                                        : AppColors.primaryRed,
                                  ),
                                  Text(
                                    '${pct.round()}%',
                                    style: AppTheme.tabularAmountStyle.copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            home.goalReached
                                ? AppStrings.goalDone
                                : 'Goal ${MoneyFormatter.formatInr(home.dailyGoalPaise)}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              if (period != 'today') ...[
                const SizedBox(height: 10),
                if (useFestiveComponents)
                  CandyCaneProgressBar(value: pct / 100.0, height: 8)
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: pct / 100.0,
                      minHeight: 7,
                      backgroundColor: Theme.of(context).dividerColor.withValues(alpha: 0.22),
                      color: home.goalReached ? AppColors.successGreen : AppColors.primaryRed,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Pace: ${MoneyFormatter.formatInr(home.earnedPaise)} of ${MoneyFormatter.formatInr(home.goalTargetForPeriodPaise)} goal (${home.daysElapsed} of ${home.totalDaysInPeriod} days)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${AppStrings.earned}: ${MoneyFormatter.formatInr(home.earnedPaise, showPlusSign: true)}',
                      style: AppTheme.tabularAmountStyle.copyWith(
                        fontSize: 13,
                        color: AppColors.successGreen,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${AppStrings.spent}: -${MoneyFormatter.formatInr(home.spentPaise)}',
                      textAlign: TextAlign.end,
                      style: AppTheme.tabularAmountStyle.copyWith(
                        fontSize: 13,
                        color: AppColors.negativeRed,
                      ),
                    ),
                  ),
                ],
              ),
              if (home.mondayRecap != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.successGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    home.mondayRecap!,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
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

class _TodayDutyCard extends StatelessWidget {
  final HomeMoneyOut home;
  final VoidCallback onAddOrder;
  final VoidCallback onStartDuty;
  final VoidCallback onEndDuty;
  final VoidCallback onEditDayTotal;
  final VoidCallback onTapTargetsBadge;

  const _TodayDutyCard({
    required this.home,
    required this.onAddOrder,
    required this.onStartDuty,
    required this.onEndDuty,
    required this.onEditDayTotal,
    required this.onTapTargetsBadge,
  });

  @override
  Widget build(BuildContext context) {
    final dutyOpen = home.todayDutyState == 'in_progress';
    final dutyClosed = home.todayDutyState == 'closed';
    final tallyStatus = home.todayTallyStatus ?? 'no_data';
    final showTallyBadge = tallyStatus == 'matched' ||
        tallyStatus == 'missing' ||
        tallyStatus == 'check' ||
        tallyStatus == 'open';
    final tallyColor = switch (tallyStatus) {
      'matched' => AppColors.successGreen,
      'missing' => Colors.amber.shade800,
      'check' => AppColors.negativeRed,
      'open' => AppColors.primaryRed,
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };

    final hoursVal = double.tryParse(home.todayHoursWorked ?? '0') ?? 0;
    final todayOrderKmStr = home.todayOrderKm ?? '0.0';
    final kmText = home.todayDayKm != null
        ? '${home.todayDayKm} km'
        : ((double.tryParse(todayOrderKmStr) ?? 0) > 0 ? '$todayOrderKmStr km' : '--');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Today\'s Duty',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                  ),
                ),
                if ((home.dueSoonTargetsCount ?? 0) > 0)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${home.dueSoonTargetsCount} target due',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                if (showTallyBadge)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: tallyColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      home.todayTallyLabel ?? 'No entries',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: tallyColor,
                      ),
                    ),
                  )
                else if (dutyClosed)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: onEditDayTotal,
                    child: const Text('Edit day total', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            if (home.todayTallyNote != null &&
                home.todayTallyNote!.isNotEmpty &&
                tallyStatus == 'day_entry_only') ...[
              const SizedBox(height: 4),
              Text(
                home.todayTallyNote!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                _MiniStat(label: 'Orders', value: '${home.todayOrdersCount ?? 0}', color: Theme.of(context).colorScheme.onSurface),
                _MiniStat(label: 'Km', value: kmText, color: Theme.of(context).colorScheme.onSurface),
                _MiniStat(
                  label: 'Hours',
                  value: hoursVal > 0 ? '${hoursVal.toStringAsFixed(hoursVal % 1 == 0 ? 0 : 1)}h' : '--',
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                _MiniStat(
                  label: 'Per order',
                  value: home.todayPerOrderPaise != null
                      ? MoneyFormatter.formatInr(home.todayPerOrderPaise!)
                      : '--',
                  color: AppColors.successGreen,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onAddOrder,
                    icon: const Icon(Icons.delivery_dining_outlined, size: 18),
                    label: const Text(AppStrings.addOrderTitle),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: dutyOpen ? onEndDuty : onStartDuty,
                    icon: Icon(
                      dutyOpen ? Icons.stop_circle_outlined : Icons.play_circle_outline,
                      size: 18,
                    ),
                    label: Text(
                      dutyOpen ? AppStrings.endDutyTitle : AppStrings.startDutyTitle,
                    ),
                  ),
                ),
              ],
            ),
            if (dutyClosed && showTallyBadge) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onEditDayTotal,
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit day total', style: TextStyle(fontSize: 12.5)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickAddCard extends StatefulWidget {
  final List<QuickAddOut> quickAdds;
  final AppConfigOut? config;
  final void Function(QuickAddOut qa) onTapQuickAdd;
  final void Function(QuickAddOut qa) onLongPressQuickAdd;
  final VoidCallback onTapNew;

  const _QuickAddCard({
    required this.quickAdds,
    required this.config,
    required this.onTapQuickAdd,
    required this.onLongPressQuickAdd,
    required this.onTapNew,
  });

  @override
  State<_QuickAddCard> createState() => _QuickAddCardState();
}

class _QuickAddCardState extends State<_QuickAddCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final maxQuickAdds = widget.config?.limits.maxQuickAdds ?? 8;
    final visible = _expanded ? widget.quickAdds : widget.quickAdds.take(4).toList();
    final hasMore = widget.quickAdds.length > 4;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.quickAdd,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  '${widget.quickAdds.length}/$maxQuickAdds',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...visible.map((qa) {
                  final style = CategoriesHelper.styleFor(qa.category, widget.config);
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => widget.onTapQuickAdd(qa),
                    onLongPress: () => widget.onLongPressQuickAdd(qa),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(style.icon, size: 18, color: style.color),
                          const SizedBox(width: 6),
                          Text(
                            '${qa.label} ${MoneyFormatter.formatInr(qa.amountPaise)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                if (hasMore)
                  ActionChip(
                    label: Text(_expanded ? 'Less' : 'More (+${widget.quickAdds.length - 4})'),
                    onPressed: () => setState(() => _expanded = !_expanded),
                  ),
                if (widget.quickAdds.length < maxQuickAdds)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text(AppStrings.newQuickAdd),
                    onPressed: widget.onTapNew,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeFuelCard extends StatelessWidget {
  final DashboardFuelSummary fuel;
  final VoidCallback onTap;
  final VoidCallback onUpdateOdometer;

  const _HomeFuelCard({
    required this.fuel,
    required this.onTap,
    required this.onUpdateOdometer,
  });

  @override
  Widget build(BuildContext context) {
    final lastM = double.tryParse(fuel.lastMileage ?? '');
    final avgM = double.tryParse(fuel.averageMileage ?? '');
    final delta = (lastM != null && avgM != null) ? lastM - avgM : null;
    final calibrated = fuel.calibrationStatus == 'ready' && avgM != null;
    final fillsProgress = (fuel.fullFillsCount ?? 0).clamp(0, 2);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_gas_station_outlined, color: AppColors.primaryRed),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      AppStrings.fuelAndMileageTitle,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: onUpdateOdometer,
                    child: const Text('Update odo'),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              if (!calibrated) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.warmAmber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 18, color: AppColors.warmAmber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Need 2 full fills ($fillsProgress of 2 done) to show real km/l mileage.',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Last fill', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              lastM != null ? '${lastM.toStringAsFixed(1)} km/l' : '--',
                              style: AppTheme.tabularAmountStyle.copyWith(fontSize: 16),
                            ),
                            if (delta != null) ...[
                              const SizedBox(width: 4),
                              Icon(
                                delta >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                                size: 14,
                                color: delta >= 0
                                    ? AppColors.successGreen
                                    : AppColors.negativeRed,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Avg mileage', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(
                          avgM != null ? '${avgM.toStringAsFixed(1)} km/l' : '--',
                          style: AppTheme.tabularAmountStyle.copyWith(
                            fontSize: 16,
                            color: AppColors.successGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Petrol (7d)', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(
                          MoneyFormatter.formatInr(fuel.fuelCostThisWeekPaise ?? 0),
                          style: AppTheme.tabularAmountStyle.copyWith(
                            fontSize: 16,
                            color: AppColors.negativeRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (fuel.kmSinceLastFill != null)
                    Text(
                      'Since last fill: ${fuel.kmSinceLastFill} km',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (fuel.estimatedRangeKm != null)
                    Text(
                      'Est. range: ~${fuel.estimatedRangeKm} km',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: fuel.lowRangeWarning == true ? AppColors.negativeRed : null,
                            fontWeight: fuel.lowRangeWarning == true ? FontWeight.w700 : null,
                          ),
                    ),
                  if ((fuel.unlinkedPetrolCount ?? 0) > 0)
                    Text(
                      '${fuel.unlinkedPetrolCount} petrol spend needs odo →',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.primaryRed,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwipeableInsightsCard extends StatefulWidget {
  final List<SmartInsightOut> insights;

  const _SwipeableInsightsCard({required this.insights});

  @override
  State<_SwipeableInsightsCard> createState() => _SwipeableInsightsCardState();
}

class _SwipeableInsightsCardState extends State<_SwipeableInsightsCard> {
  final _ctrl = PageController();
  int _index = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Insight',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (widget.insights.length > 1)
                  Text(
                    '${_index + 1}/${widget.insights.length}  •  Swipe',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 44,
              child: PageView.builder(
                controller: _ctrl,
                itemCount: widget.insights.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, idx) {
                  final ins = widget.insights[idx];
                  final accent = switch (ins.tone) {
                    'positive' => AppColors.successGreen,
                    'warning' => AppColors.primaryRed,
                    _ => Colors.blue,
                  };
                  return Row(
                    children: [
                      Icon(Icons.lightbulb_outline, size: 18, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ins.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                      ),
                    ],
                  );
                },
              ),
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
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTheme.tabularAmountStyle.copyWith(color: color, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

class _EditGoalDialog extends StatefulWidget {
  final int initialGoalPaise;
  final int maxGoalPaise;

  const _EditGoalDialog({
    required this.initialGoalPaise,
    required this.maxGoalPaise,
  });

  @override
  State<_EditGoalDialog> createState() => _EditGoalDialogState();
}

class _EditGoalDialogState extends State<_EditGoalDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: (widget.initialGoalPaise ~/ 100).toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.editGoal),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: AppStrings.dailyGoal,
              prefixText: '${MoneyFormatter.currencySymbol} ',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.primaryRed)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final paise = MoneyFormatter.parsePaise(_ctrl.text);
            if (paise < 100 || paise > widget.maxGoalPaise) {
              setState(
                () => _error =
                    'Enter ${MoneyFormatter.formatInr(100)} to ${MoneyFormatter.formatInr(widget.maxGoalPaise)}',
              );
              return;
            }
            Navigator.of(context).pop(paise);
          },
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _QuickAddFormDialog extends ConsumerStatefulWidget {
  final QuickAddOut? existing;
  final AppConfigOut? config;
  final List<QuickAddOut> existingItems;

  const _QuickAddFormDialog({
    required this.existing,
    required this.config,
    required this.existingItems,
  });

  @override
  ConsumerState<_QuickAddFormDialog> createState() => _QuickAddFormDialogState();
}

class _QuickAddFormDialogState extends ConsumerState<_QuickAddFormDialog> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _amountCtrl;
  late String _selectedCat;
  String? _error;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController(text: widget.existing?.label ?? '');
    _amountCtrl = TextEditingController(
      text: widget.existing == null ? '' : (widget.existing!.amountPaise ~/ 100).toString(),
    );
    final categories = CategoriesHelper.effectiveCategories(widget.config);
    _selectedCat = widget.existing?.category ?? categories.first.slug;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(authProvider).config ?? widget.config;
    final categories = CategoriesHelper.effectiveCategories(config);
    final minPaise = config?.limits.spendMinPaise ?? 100;
    final maxPaise = config?.limits.spendMaxPaise ?? 9999900;

    return AlertDialog(
      title: Text(widget.existing == null ? 'New Quick Add' : 'Edit Quick Add'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _labelCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Clear label (e.g. Tea, Fuel, Lunch)',
                helperText: 'Use a clear name riders recognize at a glance',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '${MoneyFormatter.currencySymbol} ',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...categories.map((cat) {
                  final sel = _selectedCat == cat.slug;
                  return ChoiceChip(
                    selected: sel,
                    label: Text(cat.name),
                    onSelected: (_) => setState(() => _selectedCat = cat.slug),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('+ Custom'),
                  onPressed: () async {
                    final slug = await showCreateCustomCategoryDialog(context);
                    if (slug != null && mounted) {
                      setState(() => _selectedCat = slug);
                    }
                  },
                ),
              ],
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
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () async {
            final label = _labelCtrl.text.trim();
            final paise = MoneyFormatter.parsePaise(_amountCtrl.text);
            if (label.isEmpty) {
              setState(() => _error = 'Enter a label');
              return;
            }
            if (paise < minPaise || paise > maxPaise) {
              setState(
                () => _error =
                    'Amount must be ${MoneyFormatter.formatInr(minPaise)} to ${MoneyFormatter.formatInr(maxPaise)}',
              );
              return;
            }
            final duplicate = widget.existingItems.any(
              (other) =>
                  other.id != widget.existing?.id &&
                  other.label.trim().toLowerCase() == label.toLowerCase() &&
                  other.amountPaise == paise &&
                  other.category == _selectedCat,
            );
            if (duplicate) {
              setState(() => _error = 'This quick add already exists');
              return;
            }
            final repo = ref.read(dashboardRepositoryProvider);
            try {
              if (widget.existing == null) {
                await repo.createQuickAdd(
                  QuickAddCreate(
                    label: label,
                    amountPaise: paise,
                    category: _selectedCat,
                    sortOrder: widget.existingItems.length,
                  ),
                );
              } else {
                await repo.updateQuickAdd(
                  widget.existing!.id,
                  QuickAddUpdate(
                    label: label,
                    amountPaise: paise,
                    category: _selectedCat,
                  ),
                );
              }
              if (context.mounted) Navigator.of(context).pop(true);
            } on ApiException catch (e) {
              setState(() => _error = e.detail);
            }
          },
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
