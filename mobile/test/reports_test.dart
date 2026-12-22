import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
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

class _MemTokenStore implements TokenStore {
  String? _token = 'valid-token';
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

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo() : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async => const AppConfigOut(
        version: AppVersionOut(latestVersion: '1.0.0', minVersion: '1.0.0', apkUrl: ''),
        categories: [],
        archivedCategories: [],
        categoryPalette: ['#E23744'],
        categoryIcons: ['local_gas_station'],
        targetTypes: [],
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

  @override
  Future<UserOut> getMe() async => const UserOut(
        id: 'u1',
        name: 'Ramesh',
        phone: '9876543210',
        zomatoId: 'ZOM1',
        dailyGoalPaise: 100000,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '',
        updatedAt: '',
      );
}

class _FakeDashRepo extends DashboardRepository {
  _FakeDashRepo() : super(_dummyClient());

  @override
  Future<DashboardTodayOut> getToday({required String date}) async => DashboardTodayOut(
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

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [];
}

class _FakeIncRepo extends IncomeRepository {
  _FakeIncRepo() : super(_dummyClient());
  @override
  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async =>
      const IncomeListOut(items: [], total: 0, limit: 100, offset: 0);
}

class _FakeSpdRepo extends SpendsRepository {
  _FakeSpdRepo() : super(_dummyClient());
  @override
  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    int limit = 100,
    int offset = 0,
  }) async =>
      const SpendListOut(items: [], total: 0, limit: 100, offset: 0);
}

class _FakeTargetsRepo extends TargetsRepository {
  _FakeTargetsRepo() : super(_dummyClient());
  @override
  Future<List<TargetOut>> listTargets() async => const [];
}

class _FakeReportsRepo extends ReportsRepository {
  _FakeReportsRepo() : super(_dummyClient());

  @override
  Future<ReportSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async {
    return ReportSummaryOut(
      period: period,
      fromDate: '2026-12-14',
      toDate: '2026-12-20',
      prevFromDate: '2026-12-07',
      prevToDate: '2026-12-13',
      income: IncomeSplitTotals(
        orderEarningsPaise: period == 'week' ? 120000 : 500000,
        incentivePaise: 20000,
        tipsPaise: 10000,
        totalPaise: period == 'week' ? 150000 : 530000,
      ),
      spendTotalPaise: 40000,
      netProfitPaise: period == 'week' ? 110000 : 490000,
      contributionsTotalPaise: 25000,
      ordersCount: 15,
      hoursWorked: '10.00',
      perOrderPaise: 10000,
      perHourPaise: 15000,
      bestDay: const BestDayOut(date: '2026-12-15', incomePaise: 150000),
      topSpendCategory: const TopSpendCategoryOut(
        category: 'petrol',
        amountPaise: 30000,
        percent: '75.00',
      ),
      changeVsPrevious: const PeriodChangeOut(
        incomePercent: '50.00',
        spendPercent: '18.00',
        netPercent: '37.50',
      ),
      insights: const [
        SmartInsightOut(
          code: 'category_trend',
          title: 'Petrol is up 18% vs last week',
          tone: 'warning',
        ),
        SmartInsightOut(
          code: 'best_weekday',
          title: 'Fridays are your best day (avg ₹1,250)',
          tone: 'positive',
        ),
      ],
    );
  }

  @override
  Future<IncomeAnalysisOut> getIncomeAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async {
    return const IncomeAnalysisOut(
      period: 'week',
      fromDate: '2026-12-14',
      toDate: '2026-12-20',
      totalIncomePaise: 150000,
      dailySeries: [
        DailyIncomePoint(
          date: '2026-12-14',
          orderEarningsPaise: 120000,
          incentivePaise: 20000,
          tipsPaise: 10000,
          totalPaise: 150000,
          ordersCount: 15,
          hoursWorked: '10.00',
        ),
      ],
      splitPercentages: IncomeSplitPercentages(
        orderEarnings: '80.00',
        incentive: '13.33',
        tips: '6.67',
      ),
      bestWeekday: BestWeekdayOut(
        weekday: 4,
        weekdayName: 'Friday',
        averageIncomePaise: 125000,
        daysLogged: 3,
      ),
      perOrderPaise: 10000,
      perHourPaise: 15000,
      previousIncomeTotalPaise: 100000,
      changePercent: '50.00',
    );
  }

  @override
  Future<SpendAnalysisOut> getSpendAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async {
    return const SpendAnalysisOut(
      period: 'week',
      fromDate: '2026-12-14',
      toDate: '2026-12-20',
      totalPaise: 40000,
      categories: [
        SpendCategoryBreakdownItem(category: 'petrol', amountPaise: 30000, percent: '75.00'),
        SpendCategoryBreakdownItem(category: 'food', amountPaise: 10000, percent: '25.00'),
      ],
      dailySeries: [DailySpendPoint(date: '2026-12-14', amountPaise: 40000)],
      previousSpendTotalPaise: 34000,
      changePercent: '18.00',
    );
  }
}

class _FakeOrdersRepo extends OrdersRepository {
  _FakeOrdersRepo() : super(_dummyClient());

  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async =>
      const HomeMoneyOut(
        period: 'today',
        metric: 'profit',
        fromDate: '2026-12-14',
        toDate: '2026-12-14',
        prevFromDate: '2026-12-13',
        prevToDate: '2026-12-13',
        headlineAmountPaise: 110000,
        earnedPaise: 150000,
        spentPaise: 40000,
        netProfitPaise: 110000,
        keepPercent: '73.33',
        previousHeadlineAmountPaise: 80000,
        dailyGoalPaise: 100000,
        goalTargetForPeriodPaise: 100000,
        goalProgressPercent: '100.00',
        goalReached: true,
        daysElapsed: 1,
        totalDaysInPeriod: 1,
        ordersCount: 15,
        hoursWorked: '10.00',
      );

  @override
  Future<DayMetricsOut> getDayMetrics(String date) async => DayMetricsOut(
        date: date,
        dutyState: 'closed',
        earningsPaise: 150000,
        earningsSource: 'day_entry',
        spendPaise: 40000,
        netProfitPaise: 110000,
        ordersCount: 15,
        hoursWorked: '10.00',
        orderKm: '0.0',
        fuel: const DayFuelMetrics(),
        tally: const DayTallySummary(status: 'matched', badgeLabel: 'Matched'),
        orders: const [],
      );

  @override
  Future<DayMetricsListOut> listDays({String? from, String? to}) async =>
      const DayMetricsListOut(items: [], fromDate: '2026-12-14', toDate: '2026-12-20');
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Income, Spends, and Profile tabs render fl_chart analytics and Smart Insights', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemTokenStore()),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo()),
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepo()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Earnings tab: switch from Day to Week so BarChart + split bars + stat tiles render
    await tester.tap(find.text(AppStrings.navIncome));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week').last);
    await tester.pumpAndSettle();

    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('₹1,500'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Order earnings'), findsOneWidget);
    expect(find.text('Fri'), findsOneWidget);

    // Spends tab: PieChart + category breakdown
    await tester.tap(find.text(AppStrings.navSpends));
    await tester.pumpAndSettle();

    expect(find.byType(PieChart), findsOneWidget);
    expect(find.text('-₹400'), findsOneWidget);
    expect(find.text('₹300 (75%)'), findsOneWidget);

    // Profile tab: Weekly/Monthly report + Smart Insights
    await tester.tap(find.text(AppStrings.navProfile));
    await tester.pumpAndSettle();

    expect(find.text('Petrol is up 18% vs last week'), findsOneWidget);
    expect(find.text('Fridays are your best day (avg ₹1,250)'), findsOneWidget);

    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    expect(find.text('+₹5,300'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });
}
