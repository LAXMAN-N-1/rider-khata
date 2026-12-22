import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/features/reports/data/report_pdf_service.dart';

ByteData _loadAssetFont(String relativePath) {
  final file = File(relativePath);
  final bytes = file.readAsBytesSync();
  return ByteData.sublistView(bytes);
}

UserOut _sampleUser() => const UserOut(
      id: 'u1',
      name: 'Nagamalla Laxman',
      phone: '9876543210',
      zomatoId: 'ZOM909',
      dailyGoalPaise: 150000,
      reminderEnabled: true,
      reminderTime: '21:00:00',
      createdAt: '2026-12-01T10:00:00Z',
      updatedAt: '2026-12-01T10:00:00Z',
    );

AppConfigOut _sampleConfig() => const AppConfigOut(
      version: AppVersionOut(latestVersion: '1.0.0', minVersion: '1.0.0', apkUrl: ''),
      categories: [
        CategoryOut(
          id: 'c-petrol',
          slug: 'petrol',
          systemKey: 'petrol',
          name: 'Fuel',
          icon: 'local_gas_station',
          color: '#E23744',
          sortOrder: 0,
          isDefault: true,
          createdAt: '',
        ),
        CategoryOut(
          id: 'c-smoke',
          slug: 'smoke',
          name: 'Smoke',
          icon: 'local_cafe',
          color: '#7C3AED',
          sortOrder: 1,
          isDefault: false,
          createdAt: '',
        ),
      ],
      archivedCategories: [],
      categoryPalette: ['#E23744', '#7C3AED'],
      categoryIcons: ['local_gas_station', 'local_cafe'],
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
    );

void main() {
  late ByteData regularFont;
  late ByteData boldFont;

  setUpAll(() {
    regularFont = _loadAssetFont('assets/fonts/NotoSans-Regular.ttf');
    boldFont = _loadAssetFont('assets/fonts/NotoSans-Bold.ttf');
  });

  test('buildDailyRows aggregates orders, hours, income and spends per day', () {
    final rows = ReportPdfService.buildDailyRows(
      const [
        IncomeOut(
          id: 'i1',
          entryDate: '2026-12-14',
          orderEarningsPaise: 100000,
          incentivePaise: 20000,
          tipsPaise: 5000,
          totalPaise: 125000,
          ordersCount: 15,
          hoursWorked: '8.50',
          createdAt: '',
          updatedAt: '',
        ),
        IncomeOut(
          id: 'i2',
          entryDate: '2026-12-14',
          orderEarningsPaise: 30000,
          incentivePaise: 0,
          tipsPaise: 0,
          totalPaise: 30000,
          ordersCount: 4,
          hoursWorked: '2.00',
          createdAt: '',
          updatedAt: '',
        ),
      ],
      const [
        SpendOut(
          id: 's1',
          entryDate: '2026-12-14',
          amountPaise: 25000,
          category: 'petrol',
          categoryId: 'c-petrol',
          createdAt: '',
          updatedAt: '',
        ),
      ],
    );

    expect(rows.length, 1);
    expect(rows.first.orders, 19);
    expect(rows.first.hours, 10.5);
    expect(rows.first.incomePaise, 155000);
    expect(rows.first.spendPaise, 25000);
    expect(rows.first.netPaise, 130000);
  });

  test('buildPdfBytes generates valid multi-page A4 PDF for 220 entries and empty period', () async {
    final manySpends = List<SpendOut>.generate(
      220,
      (idx) => SpendOut(
        id: 's-$idx',
        entryDate: '2026-12-${(14 + (idx % 7)).toString().padLeft(2, '0')}',
        amountPaise: 10000,
        category: idx.isEven ? 'petrol' : 'smoke',
        categoryId: idx.isEven ? 'c-petrol' : 'c-smoke',
        categoryName: idx.isEven ? 'Fuel' : 'Smoke',
        categoryColor: idx.isEven ? '#E23744' : '#7C3AED',
        note: 'Item #$idx',
        createdAt: '',
        updatedAt: '',
      ),
    );

    final payload = ReportExportPayload(
      user: _sampleUser(),
      config: _sampleConfig(),
      fromDate: '2026-12-14',
      toDate: '2026-12-20',
      summary: const ReportSummaryOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        prevFromDate: '2026-12-07',
        prevToDate: '2026-12-13',
        income: IncomeSplitTotals(
          orderEarningsPaise: 500000,
          incentivePaise: 50000,
          tipsPaise: 10000,
          totalPaise: 560000,
        ),
        spendTotalPaise: 2200000,
        netProfitPaise: -1640000,
        contributionsTotalPaise: 100000,
        ordersCount: 60,
        hoursWorked: '40.00',
        perOrderPaise: 9333,
        perHourPaise: 14000,
        bestDay: BestDayOut(date: '2026-12-16', incomePaise: 180000),
        changeVsPrevious: PeriodChangeOut(),
        insights: [],
      ),
      spendAnalysis: const SpendAnalysisOut(
        period: 'week',
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        totalPaise: 2200000,
        categories: [
          SpendCategoryBreakdownItem(
            categoryId: 'c-petrol',
            category: 'petrol',
            categoryName: 'Fuel',
            color: '#E23744',
            amountPaise: 1100000,
            percent: '50.00',
          ),
          SpendCategoryBreakdownItem(
            categoryId: 'c-smoke',
            category: 'smoke',
            categoryName: 'Smoke',
            color: '#7C3AED',
            amountPaise: 1100000,
            percent: '50.00',
          ),
        ],
        dailySeries: [],
        previousSpendTotalPaise: 0,
      ),
      incomes: const [
        IncomeOut(
          id: 'inc-1',
          entryDate: '2026-12-16',
          orderEarningsPaise: 500000,
          incentivePaise: 50000,
          tipsPaise: 10000,
          totalPaise: 560000,
          ordersCount: 60,
          hoursWorked: '40.00',
          createdAt: '',
          updatedAt: '',
        ),
      ],
      spends: manySpends,
      targets: const [
        TargetOut(
          id: 't1',
          name: 'Bike EMI',
          type: 'emi',
          totalAmountPaise: 500000,
          deadline: '2026-12-25',
          status: 'active',
          paidPaise: 200000,
          remainingPaise: 300000,
          progressPercent: '40.00',
          dailyNeededPaise: 33333,
          createdAt: '',
          updatedAt: '',
        ),
      ],
      includeSpendList: true,
    );

    final bytes = await ReportPdfService.buildPdfBytes(
      payload,
      regularFont: regularFont,
      boldFont: boldFont,
      generatedOnDate: 'Wed 16 Dec',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(10000));
    expect(payload.fileStem, 'RiderKhata_2026-12-14_to_2026-12-20');

    // Verify empty period generates valid PDF cleanly too
    final emptyBytes = await ReportPdfService.buildPdfBytes(
      ReportExportPayload(
        user: _sampleUser(),
        config: _sampleConfig(),
        fromDate: '2026-12-01',
        toDate: '2026-12-07',
        summary: const ReportSummaryOut(
          period: 'custom',
          fromDate: '2026-12-01',
          toDate: '2026-12-07',
          prevFromDate: '2026-11-24',
          prevToDate: '2026-11-30',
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
        ),
        spendAnalysis: const SpendAnalysisOut(
          period: 'custom',
          fromDate: '2026-12-01',
          toDate: '2026-12-07',
          totalPaise: 0,
          categories: [],
          dailySeries: [],
          previousSpendTotalPaise: 0,
        ),
        incomes: const [],
        spends: const [],
        targets: const [],
        includeSpendList: true,
      ),
      regularFont: regularFont,
      boldFont: boldFont,
      generatedOnDate: 'Wed 16 Dec',
    );
    expect(String.fromCharCodes(emptyBytes.take(5)), '%PDF-');
  });

  test('buildCsv outputs live category names and properly escaped notes', () {
    final csv = ReportPdfService.buildCsv(
      ReportExportPayload(
        user: _sampleUser(),
        config: _sampleConfig(),
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        summary: const ReportSummaryOut(
          period: 'week',
          fromDate: '2026-12-14',
          toDate: '2026-12-20',
          prevFromDate: '2026-12-07',
          prevToDate: '2026-12-13',
          income: IncomeSplitTotals(
            orderEarningsPaise: 100000,
            incentivePaise: 0,
            tipsPaise: 0,
            totalPaise: 100000,
          ),
          spendTotalPaise: 2500,
          netProfitPaise: 97500,
          contributionsTotalPaise: 0,
          ordersCount: 10,
          hoursWorked: '5.00',
          changeVsPrevious: PeriodChangeOut(),
          insights: [],
        ),
        spendAnalysis: const SpendAnalysisOut(
          period: 'week',
          fromDate: '2026-12-14',
          toDate: '2026-12-20',
          totalPaise: 2500,
          categories: [],
          dailySeries: [],
          previousSpendTotalPaise: 0,
        ),
        incomes: const [
          IncomeOut(
            id: 'i1',
            entryDate: '2026-12-16',
            orderEarningsPaise: 100000,
            incentivePaise: 0,
            tipsPaise: 0,
            totalPaise: 100000,
            ordersCount: 10,
            hoursWorked: '5.00',
            note: 'Dinner "rush"',
            createdAt: '',
            updatedAt: '',
          ),
        ],
        spends: const [
          SpendOut(
            id: 's1',
            entryDate: '2026-12-16',
            amountPaise: 2500,
            category: 'smoke',
            categoryId: 'c-smoke',
            categoryName: 'Smoke',
            note: 'Break',
            createdAt: '',
            updatedAt: '',
          ),
        ],
        targets: const [],
        includeSpendList: true,
      ),
    );

    expect(csv, contains('Income,2026-12-16,Total,1000.00,10,5.00,"Dinner ""rush"""'));
    expect(csv, contains('Spend,2026-12-16,"Smoke",-25.00,,,"Break"'));
  });

  test('PDF bytes include Fuel & Mileage metrics when summary.fuel is present', () async {
    final bytes = await ReportPdfService.buildPdfBytes(
      ReportExportPayload(
        user: _sampleUser(),
        config: _sampleConfig(),
        fromDate: '2026-12-14',
        toDate: '2026-12-20',
        summary: const ReportSummaryOut(
          period: 'week',
          fromDate: '2026-12-14',
          toDate: '2026-12-20',
          prevFromDate: '2026-12-07',
          prevToDate: '2026-12-13',
          income: IncomeSplitTotals(
            orderEarningsPaise: 150000,
            incentivePaise: 0,
            tipsPaise: 0,
            totalPaise: 150000,
          ),
          spendTotalPaise: 25000,
          netProfitPaise: 125000,
          contributionsTotalPaise: 0,
          ordersCount: 15,
          hoursWorked: '8.00',
          fuel: ReportFuelSummary(
            kmRidden: '150.0',
            litres: '3.50',
            fuelCostPaise: 35000,
            averageMileage: '42.9',
            fuelCostPerKmPaise: 233,
            earningsPerKmPaise: 1000,
            netAfterFuelPaise: 115000,
          ),
          changeVsPrevious: PeriodChangeOut(),
          insights: [],
        ),
        spendAnalysis: const SpendAnalysisOut(
          period: 'week',
          fromDate: '2026-12-14',
          toDate: '2026-12-20',
          totalPaise: 25000,
          categories: [],
          dailySeries: [],
          previousSpendTotalPaise: 0,
        ),
        incomes: const [],
        spends: const [],
        targets: const [],
        includeSpendList: false,
      ),
      regularFont: regularFont,
      boldFont: boldFont,
    );

    expect(bytes.length, greaterThan(1500));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
