import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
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
  final int maxQuickAdds;
  _FakeAuthRepo({this.maxQuickAdds = 8}) : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async => AppConfigOut(
        version: const AppVersionOut(latestVersion: '1.0.0', minVersion: '1.0.0', apkUrl: ''),
        categories: const [
          CategoryOut(
            id: 'c1',
            slug: 'petrol',
            name: 'Petrol',
            icon: 'local_gas_station',
            color: '#E23744',
            sortOrder: 0,
            isDefault: true,
            createdAt: '',
          ),
          CategoryOut(
            id: 'c2',
            slug: 'food',
            name: 'Food',
            icon: 'restaurant',
            color: '#F59E0B',
            sortOrder: 1,
            isDefault: true,
            createdAt: '',
          ),
        ],
        archivedCategories: const [],
        categoryPalette: const ['#E23744', '#F59E0B'],
        categoryIcons: const ['local_gas_station', 'restaurant'],
        targetTypes: const [TargetTypeOut(slug: 'loan', name: 'Loan')],
        limits: AppLimitsOut(
          incomeMaxPaise: 9999900,
          spendMinPaise: 100,
          spendMaxPaise: 9999900,
          targetMinPaise: 100,
          targetMaxPaise: 500000000,
          maxQuickAdds: maxQuickAdds,
        ),
        timezone: 'Asia/Kolkata',
        currency: const CurrencyConfigOut(code: 'INR', symbol: '₹', locale: 'en_IN'),
        serverTime: '2026-12-22T14:00:00Z',
        events: const [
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
        name: 'Suresh',
        phone: '9876543210',
        zomatoId: 'ZOM99',
        dailyGoalPaise: 100000,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '',
        updatedAt: '',
      );
}

class _FakeStateRepo {
  int incomeTotalPaise = 65000;
  int spendTotalPaise = 0;
  final List<SpendOut> spends = [];
  final List<IncomeOut> incomes = [];
  SpendCreate? lastCreatedSpend;
  IncomeCreate? lastCreatedIncome;
}

class _FakeOrdersRepo extends OrdersRepository {
  final _FakeStateRepo state;
  _FakeOrdersRepo(this.state) : super(_dummyClient());

  @override
  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async {
    final net = state.incomeTotalPaise - state.spendTotalPaise;
    final headline = metric == 'earnings' ? state.incomeTotalPaise : net;
    final keep = state.incomeTotalPaise == 0
        ? '0.00'
        : ((net * 100) / state.incomeTotalPaise).toStringAsFixed(2);
    return HomeMoneyOut(
      period: period,
      metric: metric,
      fromDate: '2026-12-16',
      toDate: '2026-12-16',
      prevFromDate: '2026-12-15',
      prevToDate: '2026-12-15',
      headlineAmountPaise: headline,
      earnedPaise: state.incomeTotalPaise,
      spentPaise: state.spendTotalPaise,
      netProfitPaise: net,
      keepPercent: keep,
      previousHeadlineAmountPaise: 0,
      dailyGoalPaise: 100000,
      goalTargetForPeriodPaise: 100000,
      goalProgressPercent: '65.00',
      goalReached: false,
      daysElapsed: 1,
      totalDaysInPeriod: 1,
      ordersCount: 10,
      hoursWorked: '5.00',
    );
  }

  @override
  Future<DayMetricsOut> getDayMetrics(String date) async => DayMetricsOut(
        date: date,
        dutyState: 'closed',
        earningsPaise: state.incomeTotalPaise,
        earningsSource: 'day_entry',
        spendPaise: state.spendTotalPaise,
        netProfitPaise: state.incomeTotalPaise - state.spendTotalPaise,
        ordersCount: 10,
        hoursWorked: '5.00',
        orderKm: '0.0',
        fuel: const DayFuelMetrics(),
        tally: const DayTallySummary(status: 'matched', badgeLabel: 'Matched'),
        orders: const [],
      );
}

class _FakeDashRepo extends DashboardRepository {
  final _FakeStateRepo state;
  _FakeDashRepo(this.state) : super(_dummyClient());

  @override
  Future<DashboardTodayOut> getToday({required String date}) async {
    final net = state.incomeTotalPaise - state.spendTotalPaise;
    return DashboardTodayOut(
      date: date,
      todayIncome: TodayIncomeSummary(
        orderEarningsPaise: state.incomeTotalPaise,
        incentivePaise: 0,
        tipsPaise: 0,
        totalPaise: state.incomeTotalPaise,
        ordersCount: 10,
        hoursWorked: '5.00',
      ),
      todaySpendPaise: state.spendTotalPaise,
      netProfitPaise: net,
      keepPercent: state.incomeTotalPaise == 0 ? '0.00' : '61.54',
      dailyGoalPaise: 100000,
      goalProgressPercent: '65.00',
      goalReached: false,
      last7Days: Last7DaysSummary(
        fromDate: date,
        toDate: date,
        incomePaise: state.incomeTotalPaise,
        spendPaise: state.spendTotalPaise,
        savedPaise: 0,
      ),
      topTargets: const [],
      recentSpends: List.of(state.spends),
    );
  }

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [
        QuickAddOut(
          id: 'qa1',
          label: 'Petrol',
          amountPaise: 25000,
          category: 'petrol',
          sortOrder: 0,
          createdAt: '',
          updatedAt: '',
        ),
      ];
}

class _FakeIncRepo extends IncomeRepository {
  final _FakeStateRepo state;
  _FakeIncRepo(this.state) : super(_dummyClient());

  @override
  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async {
    return IncomeListOut(items: state.incomes, total: state.incomes.length, limit: 100, offset: 0);
  }

  @override
  Future<IncomeOut> createIncome(IncomeCreate payload) async {
    state.lastCreatedIncome = payload;
    final total = (payload.orderEarningsPaise ?? 0) +
        (payload.incentivePaise ?? 0) +
        (payload.tipsPaise ?? 0);
    state.incomeTotalPaise += total;
    final out = IncomeOut(
      id: 'inc-${state.incomes.length + 1}',
      entryDate: payload.entryDate ?? '2026-12-15',
      orderEarningsPaise: payload.orderEarningsPaise ?? 0,
      incentivePaise: payload.incentivePaise ?? 0,
      tipsPaise: payload.tipsPaise ?? 0,
      totalPaise: total,
      ordersCount: payload.ordersCount ?? 0,
      hoursWorked: payload.hoursWorked ?? '0.00',
      note: payload.note,
      clientId: payload.clientId,
      createdAt: '',
      updatedAt: '',
    );
    state.incomes.insert(0, out);
    return out;
  }
}

class _FakeSpdRepo extends SpendsRepository {
  final _FakeStateRepo state;
  _FakeSpdRepo(this.state) : super(_dummyClient());

  @override
  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    int limit = 100,
    int offset = 0,
  }) async {
    return SpendListOut(items: state.spends, total: state.spends.length, limit: 100, offset: 0);
  }

  @override
  Future<SpendOut> createSpend(SpendCreate payload) async {
    state.lastCreatedSpend = payload;
    state.spendTotalPaise += payload.amountPaise;
    final out = SpendOut(
      id: 'spd-${state.spends.length + 1}',
      entryDate: payload.entryDate ?? '2026-12-15',
      amountPaise: payload.amountPaise,
      category: payload.category,
      note: payload.note,
      clientId: payload.clientId,
      createdAt: '',
      updatedAt: '',
    );
    state.spends.insert(0, out);
    return out;
  }

  @override
  Future<void> deleteSpend(String id, {String? clientId}) async {
    final idx = state.spends.indexWhere((s) => s.id == id);
    if (idx != -1) {
      state.spendTotalPaise -= state.spends[idx].amountPaise;
      state.spends.removeAt(idx);
    }
  }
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

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Home displays live data, Quick Add logs spend with Undo, and Add Sheet saves spend', (
    tester,
  ) async {
    final fakeState = _FakeStateRepo();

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
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo(fakeState)),
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo(fakeState)),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo(fakeState)),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo(fakeState)),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepo()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Net Profit Today'), findsOneWidget);
    expect(find.text('+₹650'), findsOneWidget);
    expect(find.text('Goal ₹1,000'), findsOneWidget);

    // One-tap Quick Add Petrol opens optional odometer prompt; skip saves spend with Undo snackbar
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Petrol ₹250'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip odometer'));
    await tester.pumpAndSettle();

    expect(fakeState.lastCreatedSpend?.amountPaise, 25000);
    expect(fakeState.lastCreatedSpend?.clientId, isNotNull);
    expect(find.text('Logged Petrol (₹250)'), findsOneWidget);
    expect(find.text('+₹400'), findsWidgets);

    // Dismiss snackbar before opening Add Sheet
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    // Tap global + FAB -> Add Spend quick action menu button, enter ₹120 Food, and Save
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.text('Add Spend'), findsOneWidget);
    await tester.tap(find.text('Add Spend'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '120');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Food'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
    await tester.pumpAndSettle();

    expect(fakeState.lastCreatedSpend?.amountPaise, 12000);
    expect(fakeState.lastCreatedSpend?.category, 'food');
    expect(fakeState.spendTotalPaise, 37000);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });

  testWidgets('Home respects dynamic maxQuickAdds limit from AppConfig', (tester) async {
    final fakeState = _FakeStateRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemTokenStore()),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo(maxQuickAdds: 1)),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo(fakeState)),
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo(fakeState)),
          incomeRepositoryProvider.overrideWithValue(_FakeIncRepo(fakeState)),
          spendsRepositoryProvider.overrideWithValue(_FakeSpdRepo(fakeState)),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepo()),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepo()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1/1'), findsOneWidget);
    expect(find.text(AppStrings.newQuickAdd), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });
}
