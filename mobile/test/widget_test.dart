import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/core/widgets/shimmer_skeleton.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/profile/ui/battery_guide_screen.dart';
import 'package:rider_khata/features/home/data/dashboard_repository.dart';
import 'package:rider_khata/features/home/providers/dashboard_provider.dart';
import 'package:rider_khata/features/income/data/income_repository.dart';
import 'package:rider_khata/features/income/providers/income_provider.dart';
import 'package:rider_khata/features/orders/data/orders_repository.dart';
import 'package:rider_khata/features/orders/providers/orders_provider.dart';
import 'package:rider_khata/features/reports/data/reports_repository.dart';
import 'package:rider_khata/features/reports/providers/reports_provider.dart';
import 'package:rider_khata/features/spends/data/spends_repository.dart';
import 'package:rider_khata/features/spends/providers/spends_provider.dart';
import 'package:rider_khata/features/targets/data/targets_repository.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';
import 'package:rider_khata/main.dart';

class _InMemoryTokenStore implements TokenStore {
  String? _token;
  _InMemoryTokenStore([this._token]);

  @override
  Future<void> clearToken() async => _token = null;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async => _token = token;
}

ApiClient _dummyClient() => ApiClient(
      readToken: () async => null,
      onUnauthorized: () async {},
    );

class _FakeAuthRepository extends AuthRepository {
  final UserOut? userToReturn;
  final bool failLogin;
  final String latestVersion;
  final String minVersion;
  final String apkUrl;

  _FakeAuthRepository({
    this.userToReturn,
    this.failLogin = false,
    this.latestVersion = '1.0.0',
    this.minVersion = '1.0.0',
    this.apkUrl = '',
  }) : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async {
    return AppConfigOut(
      version: AppVersionOut(
        latestVersion: latestVersion,
        minVersion: minVersion,
        apkUrl: apkUrl,
      ),
      categories: [],
      archivedCategories: [],
      categoryPalette: ['#E23744'],
      categoryIcons: ['local_gas_station'],
      targetTypes: [TargetTypeOut(slug: 'loan', name: 'Loan')],
      limits: AppLimitsOut(
        incomeMaxPaise: 9999900,
        spendMinPaise: 100,
        spendMaxPaise: 9999900,
        targetMinPaise: 100,
        targetMaxPaise: 500000000,
        maxQuickAdds: 8,
      ),
      timezone: 'Asia/Kolkata',
      currency: CurrencyConfigOut(code: 'INR', symbol: '₹', locale: 'en_IN'),
      serverTime: '2026-12-22T14:00:00Z',
      events: [
        AppEventOut(
          id: 'christmas_2026',
          startsAt: '2026-12-15T00:00:00+05:30',
          endsAt: '2026-12-30T23:59:59+05:30',
          enabled: false,
        ),
      ],
    );
  }

  @override
  Future<UserOut> getMe() async {
    if (userToReturn != null) return userToReturn!;
    throw const ApiException(statusCode: 401, detail: 'Unauthorized', code: 'unauthorized');
  }

  @override
  Future<AuthResponse> login({required String phone, required String password}) async {
    if (failLogin) {
      throw const ApiException(
        statusCode: 401,
        detail: 'Invalid phone number or password',
        code: 'invalid_credentials',
      );
    }
    return AuthResponse(
      accessToken: 'fake-jwt-token',
      tokenType: 'bearer',
      user: userToReturn!,
    );
  }
}

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository() : super(_dummyClient());

  @override
  Future<DashboardTodayOut> getToday({required String date}) async {
    return DashboardTodayOut(
      date: date,
      todayIncome: const TodayIncomeSummary(
        orderEarningsPaise: 0,
        incentivePaise: 0,
        tipsPaise: 0,
        totalPaise: 0,
        ordersCount: 0,
        hoursWorked: '0.00',
      ),
      todaySpendPaise: 0,
      netProfitPaise: 0,
      keepPercent: '0.00',
      dailyGoalPaise: 100000,
      goalProgressPercent: '0.00',
      goalReached: false,
      last7Days: Last7DaysSummary(
        fromDate: date,
        toDate: date,
        incomePaise: 0,
        spendPaise: 0,
        savedPaise: 0,
      ),
      topTargets: const [],
      recentSpends: const [],
    );
  }

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [];
}

class _FakeIncomeRepository extends IncomeRepository {
  _FakeIncomeRepository() : super(_dummyClient());

  @override
  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async {
    return const IncomeListOut(items: [], total: 0, limit: 100, offset: 0);
  }
}

class _FakeSpendsRepository extends SpendsRepository {
  _FakeSpendsRepository() : super(_dummyClient());

  @override
  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    int limit = 100,
    int offset = 0,
  }) async {
    return const SpendListOut(items: [], total: 0, limit: 100, offset: 0);
  }
}

class _FakeTargetsRepository extends TargetsRepository {
  _FakeTargetsRepository() : super(_dummyClient());

  @override
  Future<List<TargetOut>> listTargets() async => const [];
}

class _FakeReportsRepository extends ReportsRepository {
  _FakeReportsRepository() : super(_dummyClient());

  @override
  Future<ReportSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const ReportSummaryOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        prevFromDate: '2026-12-07',
        prevToDate: '2026-12-13',
        income: IncomeSplitTotals(
          orderEarningsPaise: 0,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 0,
        ),
        spendTotalPaise: 0,
        netProfitPaise: 0,
        contributionsTotalPaise: 0,
        ordersCount: 0,
        hoursWorked: '0.00',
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
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        totalIncomePaise: 0,
        dailySeries: [],
        splitPercentages: IncomeSplitPercentages(
          orderEarnings: '0.00',
          incentive: '0.00',
          tips: '0.00',
        ),
        previousIncomeTotalPaise: 0,
      );

  @override
  Future<SpendAnalysisOut> getSpendAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async =>
      const SpendAnalysisOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        totalPaise: 0,
        categories: [],
        dailySeries: [],
        previousSpendTotalPaise: 0,
      );
}

class _FakeOrdersRepository extends OrdersRepository {
  _FakeOrdersRepository() : super(_dummyClient());

  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async =>
      const HomeMoneyOut(
        period: 'today',
        metric: 'profit',
        fromDate: '2026-12-16',
        toDate: '2026-12-16',
        prevFromDate: '2026-12-15',
        prevToDate: '2026-12-15',
        headlineAmountPaise: 0,
        earnedPaise: 0,
        spentPaise: 0,
        netProfitPaise: 0,
        keepPercent: '0.00',
        previousHeadlineAmountPaise: 0,
        dailyGoalPaise: 100000,
        goalTargetForPeriodPaise: 100000,
        goalProgressPercent: '0.00',
        goalReached: false,
        daysElapsed: 1,
        totalDaysInPeriod: 1,
        ordersCount: 0,
        hoursWorked: '0.00',
      );

  @override
  Future<DayMetricsOut> getDayMetrics(String date) async => DayMetricsOut(
        date: date,
        dutyState: 'not_started',
        earningsPaise: 0,
        earningsSource: 'none',
        spendPaise: 0,
        netProfitPaise: 0,
        ordersCount: 0,
        hoursWorked: '0.00',
        orderKm: '0.0',
        fuel: const DayFuelMetrics(),
        tally: const DayTallySummary(status: 'no_data', badgeLabel: 'No entries'),
        orders: const [],
      );
}

UserOut _sampleUser() => const UserOut(
      id: '00000000-0000-0000-0000-000000000001',
      name: 'Ramesh',
      phone: '9876543210',
      zomatoId: 'ZOM123',
      dailyGoalPaise: 100000,
      reminderEnabled: true,
      reminderTime: '22:00:00',
      createdAt: '2026-12-15T10:00:00Z',
      updatedAt: '2026-12-15T10:00:00Z',
    );

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('unauthenticated user lands on Login and validates phone', (tester) async {
    final store = _InMemoryTokenStore();
    final repo = _FakeAuthRepository(userToReturn: _sampleUser());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.loginTitle), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '5123456789');
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.loginButton));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.errPhoneInvalid), findsOneWidget);
  });

  testWidgets('stored token restores authenticated 5-tab Home shell automatically', (tester) async {
    final store = _InMemoryTokenStore('saved-jwt');
    final repo = _FakeAuthRepository(userToReturn: _sampleUser());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashboardRepository()),
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepository()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncomeRepository()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpendsRepository()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepository()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepository()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hi, Ramesh'), findsOneWidget);
    expect(find.text('Net Profit Today'), findsOneWidget);
    expect(find.text('Goal ₹1,000'), findsOneWidget);
    expect(find.byType(RkNavBar), findsOneWidget);
    expect(find.text("Today's Duty"), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  testWidgets('wrong credentials displays server error banner on Login', (tester) async {
    final store = _InMemoryTokenStore();
    final repo = _FakeAuthRepository(userToReturn: _sampleUser(), failLogin: true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.enterText(find.byType(TextFormField).last, 'wrongpass');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.loginButton));
    await tester.pumpAndSettle();

    expect(find.text('Invalid phone number or password'), findsOneWidget);
  });

  testWidgets('shows Download Update action banner when server latestVersion is newer', (
    tester,
  ) async {
    final store = _InMemoryTokenStore('saved-jwt');
    final repo = _FakeAuthRepository(
      userToReturn: _sampleUser(),
      latestVersion: '1.9.0',
      minVersion: '1.0.0',
      apkUrl: 'https://github.com/LAXMAN-N-1/rider-khata/releases/latest/download/app-arm64-v8a-release.apk',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashboardRepository()),
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepository()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncomeRepository()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpendsRepository()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepository()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepository()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Update available: v1.9.0'), findsOneWidget);
    expect(find.text(AppStrings.downloadUpdate), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  testWidgets('shows blocking Update Required screen with Download Update button below minVersion', (
    tester,
  ) async {
    final store = _InMemoryTokenStore('saved-jwt');
    final repo = _FakeAuthRepository(
      userToReturn: _sampleUser(),
      latestVersion: '2.0.0',
      minVersion: '2.0.0',
      apkUrl: 'https://github.com/LAXMAN-N-1/rider-khata/releases/latest/download/app-arm64-v8a-release.apk',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashboardRepository()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncomeRepository()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpendsRepository()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepository()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepository()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.updateRequiredTitle), findsOneWidget);
    expect(find.text(AppStrings.downloadUpdate), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  testWidgets('HomeSkeletonView and BatteryGuideScreen render cleanly', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: HomeSkeletonView()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(HomeSkeletonView), findsOneWidget);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: BatteryGuideScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fix Missing Reminders'), findsOneWidget);
    expect(find.text('Test 5s Duty Chime'), findsOneWidget);
  });

  testWidgets('on iOS, update banner ignores apkUrl when iosUrl is empty', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final store = _InMemoryTokenStore('saved-jwt');
      final repo = _FakeAuthRepository(
        userToReturn: _sampleUser(),
        latestVersion: '1.9.0',
        minVersion: '1.0.0',
        apkUrl: 'https://github.com/LAXMAN-N-1/rider-khata/releases/latest/download/app-arm64-v8a-release.apk',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStoreProvider.overrideWithValue(store),
            authRepositoryProvider.overrideWithValue(repo),
            appDatabaseProvider.overrideWith((ref) {
              final db = AppDatabase(NativeDatabase.memory());
              ref.onDispose(db.close);
              return db;
            }),
            dashboardRepositoryProvider.overrideWithValue(_FakeDashboardRepository()),
            ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepository()),
            incomeRepositoryProvider.overrideWithValue(_FakeIncomeRepository()),
            spendsRepositoryProvider.overrideWithValue(_FakeSpendsRepository()),
            targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepository()),
            reportsRepositoryProvider.overrideWithValue(_FakeReportsRepository()),
          ],
          child: const RiderKhataApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Update available: v1.9.0'), findsOneWidget);
      expect(find.text(AppStrings.downloadUpdate), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
