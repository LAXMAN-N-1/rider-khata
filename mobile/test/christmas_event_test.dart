import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/christmas/festive_celebration_overlay.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/christmas/nativity_card.dart';
import 'package:rider_khata/events/christmas/santa_scooter_banner.dart';
import 'package:rider_khata/events/christmas/snowfall_overlay.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/login_screen.dart';
import 'package:rider_khata/features/fuel/data/fuel_repository.dart';
import 'package:rider_khata/features/fuel/providers/fuel_provider.dart';
import 'package:rider_khata/features/home/data/dashboard_repository.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/home/ui/home_screen.dart';
import 'package:rider_khata/features/income/data/income_repository.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/income/ui/income_screen.dart';
import 'package:rider_khata/features/orders/data/orders_repository.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/orders/ui/add_order_sheet.dart';
import 'package:rider_khata/features/profile/ui/profile_screen.dart';
import 'package:rider_khata/features/reports/data/reports_repository.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/spends/data/spends_repository.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/data/targets_repository.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

AppConfigOut _makeConfig({
  required String serverTimeUtcIso,
  bool christmasEnabled = true,
}) =>
    AppConfigOut(
      version: const AppVersionOut(latestVersion: '1.3.0', minVersion: '1.0.0', apkUrl: ''),
      categories: const [],
      archivedCategories: const [],
      categoryPalette: const ['#E23744'],
      categoryIcons: const ['local_gas_station'],
      targetTypes: const [],
      limits: const AppLimitsOut(
        incomeMaxPaise: 9999900,
        spendMinPaise: 100,
        spendMaxPaise: 9999900,
        targetMinPaise: 100,
        targetMaxPaise: 500000000,
        maxQuickAdds: 8,
      ),
      timezone: 'Asia/Kolkata',
      currency: const CurrencyConfigOut(code: 'INR', symbol: '₹', locale: 'en_IN'),
      serverTime: serverTimeUtcIso,
      events: [
        AppEventOut(
          id: 'christmas_2026',
          startsAt: '2026-12-15T00:00:00+05:30',
          endsAt: '2026-12-30T23:59:59+05:30',
          enabled: christmasEnabled,
        ),
      ],
    );

ApiClient _dummyClient() => ApiClient(
      readToken: () async => null,
      onUnauthorized: () async {},
    );

class _MemToken implements TokenStore {
  @override
  Future<void> clearToken() async {}
  @override
  Future<String?> readToken() async => 'jwt-xmas';
  @override
  Future<void> writeToken(String token) async {}
}

class _FestiveFakeAuthRepo extends AuthRepository {
  _FestiveFakeAuthRepo() : super(_dummyClient());
  @override
  Future<AppConfigOut> fetchAppConfig() async =>
      _makeConfig(serverTimeUtcIso: '2026-12-24T14:00:00Z', christmasEnabled: true);
  @override
  Future<UserOut> getMe() async => const UserOut(
        id: 'u-xmas',
        name: 'Kiran Kumar',
        phone: '9876543210',
        zomatoId: 'ZOM777',
        dailyGoalPaise: 120000,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '',
        updatedAt: '',
      );
}

class _FestiveFakeOrdersRepo extends OrdersRepository {
  _FestiveFakeOrdersRepo() : super(_dummyClient());
  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async =>
      const HomeMoneyOut(
        period: 'today',
        metric: 'profit',
        fromDate: '2026-12-24',
        toDate: '2026-12-24',
        prevFromDate: '2026-12-23',
        prevToDate: '2026-12-23',
        headlineAmountPaise: 85000,
        earnedPaise: 110000,
        spentPaise: 25000,
        netProfitPaise: 85000,
        keepPercent: '77.27',
        previousHeadlineAmountPaise: 0,
        dailyGoalPaise: 120000,
        goalTargetForPeriodPaise: 120000,
        goalProgressPercent: '91.67',
        goalReached: false,
        daysElapsed: 1,
        totalDaysInPeriod: 1,
        ordersCount: 12,
        hoursWorked: '6.00',
        todayDutyState: 'in_progress',
        todayTallyStatus: 'open',
        todayTallyLabel: 'Close day to tally',
        todayOrdersCount: 12,
        todayHoursWorked: '6.00',
        todayOrderKm: '28.5',
        todayPerOrderPaise: 9167,
      );

  @override
  Future<DayMetricsOut> getDayMetrics(String date) async => DayMetricsOut(
        date: date,
        dutyState: 'in_progress',
        earningsPaise: 110000,
        earningsSource: 'orders',
        spendPaise: 25000,
        netProfitPaise: 85000,
        ordersCount: 12,
        hoursWorked: '6.00',
        orderKm: '28.5',
        fuel: const DayFuelMetrics(),
        tally: const DayTallySummary(status: 'open', badgeLabel: 'Close day to tally'),
        orders: const [],
      );

  @override
  Future<DayMetricsListOut> listDays({String? from, String? to}) async =>
      DayMetricsListOut(
        fromDate: from ?? '2026-12-21',
        toDate: to ?? '2026-12-27',
        items: const [],
      );
}

class _FestiveFakeDashRepo extends DashboardRepository {
  _FestiveFakeDashRepo() : super(_dummyClient());
  @override
  Future<DashboardTodayOut> getToday({required String date}) async => DashboardTodayOut(
        date: date,
        todayIncome: const TodayIncomeSummary(
          orderEarningsPaise: 110000,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 110000,
          ordersCount: 12,
          hoursWorked: '6.00',
        ),
        todaySpendPaise: 25000,
        netProfitPaise: 85000,
        keepPercent: '77.27',
        dailyGoalPaise: 120000,
        goalProgressPercent: '91.67',
        goalReached: false,
        last7Days: Last7DaysSummary(
          fromDate: date,
          toDate: date,
          incomePaise: 110000,
          spendPaise: 25000,
          savedPaise: 0,
        ),
        topTargets: const [],
        recentSpends: const [],
      );

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [
        QuickAddOut(
          id: 'qa-1',
          label: 'Petrol',
          amountPaise: 25000,
          category: 'petrol',
          sortOrder: 0,
          createdAt: '',
          updatedAt: '',
        ),
      ];
}

class _FestiveFakeFuelRepo extends FuelRepository {
  _FestiveFakeFuelRepo() : super(_dummyClient());
}

class _FestiveFakeIncRepo extends IncomeRepository {
  _FestiveFakeIncRepo() : super(_dummyClient());
}

class _FestiveFakeSpdRepo extends SpendsRepository {
  _FestiveFakeSpdRepo() : super(_dummyClient());
}

class _FestiveFakeTgtRepo extends TargetsRepository {
  _FestiveFakeTgtRepo() : super(_dummyClient());
}

class _FestiveFakeRepRepo extends ReportsRepository {
  _FestiveFakeRepRepo() : super(_dummyClient());
  @override
  Future<ReportSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const ReportSummaryOut(
        period: 'week',
        fromDate: '2026-12-21',
        toDate: '2026-12-27',
        prevFromDate: '2026-12-14',
        prevToDate: '2026-12-20',
        income: IncomeSplitTotals(
          orderEarningsPaise: 110000,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 110000,
        ),
        spendTotalPaise: 25000,
        netProfitPaise: 85000,
        contributionsTotalPaise: 0,
        ordersCount: 12,
        hoursWorked: '6.00',
        changeVsPrevious: PeriodChangeOut(),
        insights: [],
      );

  @override
  Future<IncomeAnalysisOut> getIncomeAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const IncomeAnalysisOut(
        period: 'week',
        fromDate: '2026-12-21',
        toDate: '2026-12-27',
        totalIncomePaise: 110000,
        dailySeries: [],
        splitPercentages: IncomeSplitPercentages(
          orderEarnings: '100.00',
          incentive: '0.00',
          tips: '0.00',
        ),
        bestWeekday: null,
        previousIncomeTotalPaise: 0,
      );
}

class _TestBoot extends ConsumerStatefulWidget {
  final Widget child;
  const _TestBoot({required this.child});
  @override
  ConsumerState<_TestBoot> createState() => _TestBootState();
}

class _TestBootState extends ConsumerState<_TestBoot> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  group('EventController date window, clock safety, kill switch & persistence', () {
    test('inactive before start, active through 30 Dec 23:59:59 IST, inactive at 31 Dec 00:00 IST', () {
      // 2026-12-14 23:59:59 IST == 2026-12-14T18:29:59Z
      final beforeStart = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 14, 18, 29, 59),
        persistPrefs: false,
      );
      expect(beforeStart.state.activeEvent, isNull);
      beforeStart.dispose();

      // 2026-12-15 00:00:00 IST == 2026-12-14T18:30:00Z
      final atStart = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 14, 18, 30, 0),
        persistPrefs: false,
      );
      expect(atStart.state.activeEvent?.id, 'christmas_2026');
      atStart.dispose();

      // 2026-12-30 23:59:59 IST == 2026-12-30T18:29:59Z -> STILL ACTIVE
      final lastSecond = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 30, 18, 29, 59),
        persistPrefs: false,
      );
      expect(lastSecond.state.activeEvent?.id, 'christmas_2026');
      lastSecond.dispose();

      // 2026-12-31 00:00:00 IST == 2026-12-30T18:30:00Z -> AUTOMATICALLY OFF
      final atMidnightExpiry = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 30, 18, 30, 0),
        persistPrefs: false,
      );
      expect(atMidnightExpiry.state.activeEvent, isNull);
      expect(atMidnightExpiry.state.scheduledEvent, isNull);
      atMidnightExpiry.dispose();
    });

    test('manipulated phone clock rolled back cannot keep event alive when server_time is past expiry', () async {
      // User rolled device date back to Dec 24, but live server says it is 31 Dec 00:05 IST
      final ctrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 24, 12, 0, 0),
        persistPrefs: false,
      );
      expect(ctrl.state.activeEvent?.id, 'christmas_2026');

      await ctrl.applyAppConfig(
        _makeConfig(serverTimeUtcIso: '2026-12-30T18:35:00Z', christmasEnabled: true),
        fromLiveServer: true,
      );
      expect(ctrl.state.activeEvent, isNull);
      ctrl.dispose();
    });

    test('offline monotonic high-water server timestamp blocks rolled-back device clock across restarts', () async {
      SharedPreferences.setMockInitialValues({});
      // Step 1: Online session on Dec 31 01:00 IST saves high-water server UTC ms
      final onlineCtrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 30, 19, 30, 0),
        persistPrefs: true,
      );
      await onlineCtrl.applyAppConfig(
        _makeConfig(serverTimeUtcIso: '2026-12-30T19:30:00Z', christmasEnabled: true),
        fromLiveServer: true,
      );
      expect(onlineCtrl.state.activeEvent, isNull);
      onlineCtrl.dispose();

      // Step 2: App restarts offline with phone date set back to Dec 25!
      final offlineCtrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 25, 10, 0, 0),
        persistPrefs: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(offlineCtrl.state.activeEvent, isNull);
      offlineCtrl.dispose();
    });

    test('/app/config server kill switch turns Christmas theme off immediately', () async {
      final ctrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 24, 12, 0, 0),
        persistPrefs: false,
      );
      expect(ctrl.state.activeEvent?.id, 'christmas_2026');

      await ctrl.applyAppConfig(
        _makeConfig(serverTimeUtcIso: '2026-12-24T12:00:00Z', christmasEnabled: false),
        fromLiveServer: true,
      );
      expect(ctrl.state.scheduledEvent, isNull);
      expect(ctrl.state.activeEvent, isNull);
      ctrl.dispose();
    });

    test('user Festive theme & Festive sounds toggles persist across restarts', () async {
      SharedPreferences.setMockInitialValues({});
      final first = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 23, 10, 0, 0),
        persistPrefs: true,
      );
      expect(first.state.festiveThemeEnabled, isTrue);
      expect(first.state.festiveSoundsEnabled, isFalse);

      await first.setFestiveThemeEnabled(false);
      await first.setFestiveSoundsEnabled(true);
      expect(first.state.activeEvent, isNull);
      expect(first.state.scheduledEvent?.id, 'christmas_2026');
      first.dispose();

      final restarted = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 23, 10, 0, 0),
        persistPrefs: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(restarted.state.festiveThemeEnabled, isFalse);
      expect(restarted.state.festiveSoundsEnabled, isTrue);
      expect(restarted.state.activeEvent, isNull);
      restarted.dispose();
    });

    test('AdaptiveSnowQuality steps down 60 -> 30 -> 15 -> 0 after sustained >16ms frames', () {
      final quality = AdaptiveSnowQuality();
      expect(quality.particleCount, 60);

      final t0 = DateTime.utc(2026, 12, 24, 10, 0, 0);
      expect(quality.recordFrameMicros([18000, 19000], now: t0), isFalse);
      expect(
        quality.recordFrameMicros([18000], now: t0.add(const Duration(seconds: 2))),
        isTrue,
      );
      expect(quality.particleCount, 30);

      final t1 = t0.add(const Duration(seconds: 3));
      quality.recordFrameMicros([20000], now: t1);
      expect(
        quality.recordFrameMicros([20000], now: t1.add(const Duration(seconds: 2))),
        isTrue,
      );
      expect(quality.particleCount, 15);

      final t2 = t1.add(const Duration(seconds: 3));
      quality.recordFrameMicros([22000], now: t2);
      expect(
        quality.recordFrameMicros([22000], now: t2.add(const Duration(seconds: 2))),
        isTrue,
      );
      expect(quality.particleCount, 0);
    });

    test('WCAG contrast ratio >= 4.5:1 for light & dark Christmas text and accents', () {
      for (final b in [Brightness.light, Brightness.dark]) {
        final p = christmas2026Event.paletteFor(b);
        expect(_contrastRatio(p.text, p.background), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(p.text, p.card), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(p.muted, p.background), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(p.muted, p.card), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(p.accentPrimary, p.card), greaterThanOrEqualTo(4.5));
      }
    });
  });

  group('Christmas UI components, Nativity Dec 24-25 gate, Reduce Motion, Matrix & Perf', () {
    testWidgets('Reduce motion shows static festive Home on Dec 24, Nativity card, and Santa gift modal', (
      tester,
    ) async {
      final eventCtrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 24, 14, 0, 0),
        persistPrefs: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStoreProvider.overrideWithValue(_MemToken()),
            authRepositoryProvider.overrideWithValue(_FestiveFakeAuthRepo()),
            eventControllerProvider.overrideWith((_) => eventCtrl),
            appDatabaseProvider.overrideWith((ref) {
              final db = AppDatabase(NativeDatabase.memory());
              ref.onDispose(db.close);
              return db;
            }),
            ordersRepositoryProvider.overrideWithValue(_FestiveFakeOrdersRepo()),
            dashboardRepositoryProvider.overrideWithValue(_FestiveFakeDashRepo()),
            fuelRepositoryProvider.overrideWithValue(_FestiveFakeFuelRepo()),
            incomeRepositoryProvider.overrideWithValue(_FestiveFakeIncRepo()),
            spendsRepositoryProvider.overrideWithValue(_FestiveFakeSpdRepo()),
            targetsRepositoryProvider.overrideWithValue(_FestiveFakeTgtRepo()),
            reportsRepositoryProvider.overrideWithValue(_FestiveFakeRepRepo()),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: AppTheme.light(event: christmas2026Event),
              home: const _TestBoot(child: HomeScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Merry Christmas'), findsOneWidget);
      expect(find.byType(SnowyVillageHeader), findsOneWidget);
      expect(find.byType(StringLightsBar), findsOneWidget);
      expect(find.byType(WreathGoalRing), findsOneWidget);
      expect(find.byType(SantaScooterBanner), findsOneWidget);
      expect(find.byType(NativityGreetingCard), findsOneWidget);
      expect(find.text('Wishing you a blessed Christmas'), findsOneWidget);

      // Tap Santa gift -> opens holiday message dialog
      await tester.tap(find.byType(SantaScooterBanner));
      await tester.pumpAndSettle();
      expect(find.text('Holiday Delivery Gift'), findsOneWidget);
      await tester.tap(find.text('Thanks, Santa!'));
      await tester.pumpAndSettle();

      // Dismiss Nativity card
      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.byType(NativityGreetingCard), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
    });

    testWidgets('Nativity card does NOT appear on 22 Dec before Christmas Eve', (tester) async {
      final eventCtrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 22, 10, 0, 0),
        persistPrefs: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStoreProvider.overrideWithValue(_MemToken()),
            authRepositoryProvider.overrideWithValue(_FestiveFakeAuthRepo()),
            eventControllerProvider.overrideWith((_) => eventCtrl),
            appDatabaseProvider.overrideWith((ref) {
              final db = AppDatabase(NativeDatabase.memory());
              ref.onDispose(db.close);
              return db;
            }),
            ordersRepositoryProvider.overrideWithValue(_FestiveFakeOrdersRepo()),
            dashboardRepositoryProvider.overrideWithValue(_FestiveFakeDashRepo()),
            fuelRepositoryProvider.overrideWithValue(_FestiveFakeFuelRepo()),
            incomeRepositoryProvider.overrideWithValue(_FestiveFakeIncRepo()),
            spendsRepositoryProvider.overrideWithValue(_FestiveFakeSpdRepo()),
            targetsRepositoryProvider.overrideWithValue(_FestiveFakeTgtRepo()),
            reportsRepositoryProvider.overrideWithValue(_FestiveFakeRepRepo()),
          ],
          child: MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(
              theme: AppTheme.light(event: christmas2026Event),
              home: const _TestBoot(child: HomeScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NativityGreetingCard), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('Render & visual integrity matrix: Home, Earnings, Add order, Login (Light/Dark x On/Off)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final festiveOn in [true, false]) {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          final event = festiveOn ? christmas2026Event : null;
          final theme = brightness == Brightness.dark
              ? AppTheme.dark(event: event)
              : AppTheme.light(event: event);
          final screens = <(String, Widget)>[
            ('Home', const HomeScreen()),
            ('Earnings', const IncomeScreen()),
            ('AddOrder', const Scaffold(body: AddOrderSheet())),
            ('Login', const LoginScreen()),
            ('Profile', const ProfileScreen()),
          ];

          for (final entry in screens) {
            final boundaryKey = GlobalKey();
            final ctrl = EventController(
              deviceNowUtc: () => DateTime.utc(2026, 12, festiveOn ? 24 : 1, 14, 0, 0),
              persistPrefs: false,
            );

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  tokenStoreProvider.overrideWithValue(_MemToken()),
                  authRepositoryProvider.overrideWithValue(_FestiveFakeAuthRepo()),
                  eventControllerProvider.overrideWith((_) => ctrl),
                  appDatabaseProvider.overrideWith((ref) {
                    final db = AppDatabase(NativeDatabase.memory());
                    ref.onDispose(db.close);
                    return db;
                  }),
                  ordersRepositoryProvider.overrideWithValue(_FestiveFakeOrdersRepo()),
                  dashboardRepositoryProvider.overrideWithValue(_FestiveFakeDashRepo()),
                  fuelRepositoryProvider.overrideWithValue(_FestiveFakeFuelRepo()),
                  incomeRepositoryProvider.overrideWithValue(_FestiveFakeIncRepo()),
                  spendsRepositoryProvider.overrideWithValue(_FestiveFakeSpdRepo()),
                  targetsRepositoryProvider.overrideWithValue(_FestiveFakeTgtRepo()),
                  reportsRepositoryProvider.overrideWithValue(_FestiveFakeRepRepo()),
                ],
                child: MediaQuery(
                  data: const MediaQueryData(
                    size: Size(390, 844),
                    disableAnimations: true,
                    textScaler: TextScaler.linear(1.3),
                  ),
                  child: RepaintBoundary(
                    key: boundaryKey,
                    child: MaterialApp(
                      theme: theme,
                      home: _TestBoot(child: entry.$2),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '${entry.$1} $brightness festive=$festiveOn');

            final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final ui.Image img = await boundary.toImage(pixelRatio: 1.0);
            expect(img.width, 390);
            expect(img.height, 844);
            img.dispose();

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(milliseconds: 20));
          }
        }
      }
    });

    testWidgets('Home frame-timing performance check with all animated Christmas effects enabled', (
      tester,
    ) async {
      final eventCtrl = EventController(
        deviceNowUtc: () => DateTime.utc(2026, 12, 24, 14, 0, 0),
        persistPrefs: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStoreProvider.overrideWithValue(_MemToken()),
            authRepositoryProvider.overrideWithValue(_FestiveFakeAuthRepo()),
            eventControllerProvider.overrideWith((_) => eventCtrl),
            appDatabaseProvider.overrideWith((ref) {
              final db = AppDatabase(NativeDatabase.memory());
              ref.onDispose(db.close);
              return db;
            }),
            ordersRepositoryProvider.overrideWithValue(_FestiveFakeOrdersRepo()),
            dashboardRepositoryProvider.overrideWithValue(_FestiveFakeDashRepo()),
            fuelRepositoryProvider.overrideWithValue(_FestiveFakeFuelRepo()),
            incomeRepositoryProvider.overrideWithValue(_FestiveFakeIncRepo()),
            spendsRepositoryProvider.overrideWithValue(_FestiveFakeSpdRepo()),
            targetsRepositoryProvider.overrideWithValue(_FestiveFakeTgtRepo()),
            reportsRepositoryProvider.overrideWithValue(_FestiveFakeRepRepo()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(event: christmas2026Event),
            home: SnowfallOverlay(
              enabled: true,
              reduceMotion: false,
              child: const _TestBoot(child: HomeScreen()),
            ),
          ),
        ),
      );

      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      sw.stop();

      expect(tester.takeException(), isNull);
      expect(find.byType(SnowfallOverlay), findsOneWidget);
      expect(find.byType(GiftBoxFab), findsNothing); // FAB lives on AppShell
      expect(find.byType(CandyCaneProgressBar), findsNothing); // Today shows WreathGoalRing
      expect(find.byType(WreathGoalRing), findsOneWidget);
      // Sanity check total simulated 20-frame pump remains responsive on host
      expect(sw.elapsedMilliseconds, lessThan(5000));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('GoalCelebrationOverlay and GiftBoxFab respond cleanly to user taps', (tester) async {
      var fabTapped = false;
      var dismissed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            floatingActionButton: GiftBoxFab(
              onPressed: () => fabTapped = true,
            ),
            body: GoalCelebrationOverlay(
              fontFamily: christmas2026Event.displayFontFamily,
              reduceMotion: true,
              onDismiss: () => dismissed = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Ho ho ho! Goal done!'), findsOneWidget);

      await tester.tap(find.text('Awesome!'));
      expect(dismissed, isTrue);

      await tester.tap(find.byType(GiftBoxFab));
      expect(fabTapped, isTrue);
    });

    testWidgets('SantaScooterBanner cycles tricks, shows next joke, and triggers functional quick shortcuts', (
      tester,
    ) async {
      var orderTapped = false;
      var fuelTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: SantaScooterBanner(
                reduceMotion: true,
                fontFamily: christmas2026Event.displayFontFamily,
                onAddOrder: () => orderTapped = true,
                onOpenFuel: () => fuelTapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Switch Santa to another funny trick via Next Santa trick button
      await tester.tap(find.byTooltip('Next Santa trick'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Open Santa's helper dialog -> verify mood badge, Next joke, and Add Order shortcut
      await tester.tap(find.byType(SantaScooterBanner));
      await tester.pumpAndSettle();
      expect(find.text('Holiday Delivery Gift'), findsOneWidget);
      expect(find.textContaining('Mood:'), findsOneWidget);
      expect(find.text('Next joke'), findsOneWidget);

      await tester.tap(find.text('Next joke'));
      await tester.pump();

      await tester.tap(find.text('Add Order'));
      await tester.pumpAndSettle();
      expect(orderTapped, isTrue);
      expect(fuelTapped, isFalse);
    });
  });
}
