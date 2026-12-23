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
  _FakeAuthRepo() : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async => const AppConfigOut(
        version: AppVersionOut(latestVersion: '1.0.0', minVersion: '1.0.0', apkUrl: ''),
        categories: [],
        archivedCategories: [],
        categoryPalette: ['#E23744'],
        categoryIcons: ['local_gas_station'],
        targetTypes: [
          TargetTypeOut(slug: 'loan', name: 'Loan'),
          TargetTypeOut(slug: 'savings', name: 'Savings'),
        ],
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

class _FakeLedger {
  final List<TargetOut> targets = [
    const TargetOut(
      id: 't1',
      name: 'Bike Loan',
      type: 'loan',
      totalAmountPaise: 100000,
      paidPaise: 50000,
      remainingPaise: 50000,
      progressPercent: '50.00',
      dailyNeededPaise: 5000,
      estimatedFinishDate: '2026-12-25',
      deadline: '2026-12-25',
      status: 'active',
      createdAt: '',
      updatedAt: '',
    ),
  ];
  ContributionCreate? lastContrib;
}

class _FakeDashRepo extends DashboardRepository {
  final _FakeLedger state;
  _FakeDashRepo(this.state) : super(_dummyClient());

  @override
  Future<DashboardTodayOut> getToday({required String date}) async {
    final top = state.targets
        .where((t) => t.status == 'active')
        .map(
          (t) => DashboardTargetSummary(
            id: t.id,
            name: t.name,
            type: t.type,
            totalAmountPaise: t.totalAmountPaise,
            paidPaise: t.paidPaise,
            remainingPaise: t.remainingPaise,
            progressPercent: t.progressPercent,
            deadline: t.deadline,
          ),
        )
        .toList();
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
        savedPaise: state.targets.first.paidPaise,
      ),
      topTargets: top,
      recentSpends: const [],
    );
  }

  @override
  Future<List<QuickAddOut>> listQuickAdds() async => const [];
}

class _FakeIncomeRepo extends IncomeRepository {
  _FakeIncomeRepo() : super(_dummyClient());

  @override
  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async =>
      const IncomeListOut(items: [], total: 0, limit: 100, offset: 0);

  @override
  Future<IncomeOut> createIncome(IncomeCreate payload) async {
    return IncomeOut(
      id: 'inc-new-1',
      entryDate: payload.entryDate ?? '2026-12-15',
      orderEarningsPaise: payload.orderEarningsPaise ?? 0,
      incentivePaise: payload.incentivePaise ?? 0,
      tipsPaise: payload.tipsPaise ?? 0,
      totalPaise: (payload.orderEarningsPaise ?? 0) +
          (payload.incentivePaise ?? 0) +
          (payload.tipsPaise ?? 0),
      ordersCount: payload.ordersCount ?? 0,
      hoursWorked: payload.hoursWorked ?? '0.00',
      note: payload.note,
      clientId: payload.clientId,
      createdAt: '',
      updatedAt: '',
    );
  }
}

class _FakeSpendsRepo extends SpendsRepository {
  _FakeSpendsRepo() : super(_dummyClient());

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
  final _FakeLedger state;
  _FakeTargetsRepo(this.state) : super(_dummyClient());

  @override
  Future<List<TargetOut>> listTargets() async => List.of(state.targets);

  @override
  Future<ContributionOut> addContribution(
    String targetId,
    ContributionCreate payload,
  ) async {
    state.lastContrib = payload;
    final idx = state.targets.indexWhere((t) => t.id == targetId);
    final old = state.targets[idx];
    final newPaid = old.paidPaise + payload.amountPaise;
    final newRem = (old.totalAmountPaise - newPaid).clamp(0, old.totalAmountPaise);
    state.targets[idx] = TargetOut(
      id: old.id,
      name: old.name,
      type: old.type,
      totalAmountPaise: old.totalAmountPaise,
      paidPaise: newPaid,
      remainingPaise: newRem,
      progressPercent: newRem == 0 ? '100.00' : '75.00',
      dailyNeededPaise: newRem == 0 ? 0 : 2500,
      estimatedFinishDate: null,
      deadline: old.deadline,
      status: newRem == 0 ? 'completed' : 'active',
      createdAt: '',
      updatedAt: '',
    );
    return ContributionOut(
      id: 'c1',
      targetId: targetId,
      contributionDate: payload.contributionDate ?? '2026-12-15',
      amountPaise: payload.amountPaise,
      incomeEntryId: payload.incomeEntryId,
      clientId: payload.clientId,
      createdAt: '',
    );
  }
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
        fromDate: '2026-12-15',
        toDate: '2026-12-15',
        prevFromDate: '2026-12-14',
        prevToDate: '2026-12-14',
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

  @override
  Future<DayMetricsListOut> listDays({String? from, String? to}) async =>
      const DayMetricsListOut(items: [], fromDate: '2026-12-09', toDate: '2026-12-15');
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Targets tab completes target via Set Aside and post-income Set Aside links incomeId', (
    tester,
  ) async {
    final ledger = _FakeLedger();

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
          dashboardRepositoryProvider.overrideWithValue(_FakeDashRepo(ledger)),
          ordersRepositoryProvider.overrideWithValue(_FakeOrdersRepo()),
          incomeRepositoryProvider.overrideWithValue(_FakeIncomeRepo()),
          spendsRepositoryProvider.overrideWithValue(_FakeSpendsRepo()),
          targetsRepositoryProvider.overrideWithValue(_FakeTargetsRepo(ledger)),
          reportsRepositoryProvider.overrideWithValue(_FakeReportsRepo()),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Add Day Entry from Earnings Week view, enter ₹200 order earnings, set aside ₹300 (warns > net profit but allows!)
    await tester.tap(find.text(AppStrings.navIncome));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week').last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add day entry').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '200');
    final moreDetails = find.text('More details');
    await tester.ensureVisible(moreDetails);
    await tester.tap(moreDetails);
    await tester.pumpAndSettle();

    final dropdown = find.byType(DropdownButtonFormField<String?>);
    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bike Loan (₹500 left)').last);
    await tester.pumpAndSettle();

    final setAsideField = find.widgetWithText(TextField, 'Set aside amount (₹)');
    await tester.ensureVisible(setAsideField);
    await tester.enterText(setAsideField, '300');
    await tester.pumpAndSettle();

    expect(
      find.text('This is more than your net profit, but you can still save it.'),
      findsOneWidget,
    );

    final saveBtn = find.widgetWithText(FilledButton, AppStrings.save);
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(ledger.lastContrib?.amountPaise, 30000);
    expect(ledger.lastContrib?.incomeEntryId, 'inc-new-1');
    expect(ledger.targets.first.remainingPaise, 20000);

    // Switch to Targets tab and contribute remaining ₹200 to complete target
    await tester.tap(find.text(AppStrings.navTargets));
    await tester.pumpAndSettle();

    expect(find.text('Bike Loan'), findsOneWidget);
    final setAsideBtn = find.text(AppStrings.setAsideMoney);
    await tester.ensureVisible(setAsideBtn);
    await tester.pumpAndSettle();
    await tester.tap(setAsideBtn);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Amount (₹)'), '200');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.save).last);
    await tester.pumpAndSettle();

    expect(find.text('${AppStrings.completedTargets} (1)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });
}
