/// Reconciled shared preview fixture matching `docs/fixtures/v2_preview_fixture.json`
/// so Widgetbook previews, mocks, and golden tests always compute identical
/// rupee, km, and target figures for `Wed 23 Dec 2026`.
class V2PreviewDay {
  final String date;
  final String shortDay;
  final String label;
  final int? earningsPaise;
  final int orders;
  final double hours;
  final double dayKm;
  final int spendPaise;
  final bool isToday;
  final bool isFuture;

  const V2PreviewDay({
    required this.date,
    required this.shortDay,
    required this.label,
    required this.earningsPaise,
    this.orders = 0,
    this.hours = 0,
    this.dayKm = 0,
    this.spendPaise = 0,
    this.isToday = false,
    this.isFuture = false,
  });
}

class V2PreviewTarget {
  final String name;
  final int paidPaise;
  final int totalPaise;
  final int remainingPaise;
  final int progressPct;
  final int daysLeft;
  final int dailyNeededPaise;
  final String status;
  final String estFinish;

  const V2PreviewTarget({
    required this.name,
    required this.paidPaise,
    required this.totalPaise,
    required this.remainingPaise,
    required this.progressPct,
    required this.daysLeft,
    required this.dailyNeededPaise,
    required this.status,
    required this.estFinish,
  });
}

class V2PreviewFixture {
  V2PreviewFixture._();

  static const String todayIso = '2026-12-23';
  static const int dailyGoalPaise = 150000;

  // Today: Wed 23 Dec
  static const int todayEarnedPaise = 142000;
  static const int todaySpendPaise = 25000;
  static const int todayNetPaise = 117000;
  static const int todayGoalPct = 95;
  static const int todayShortfallPaise = 8000;
  static const int todayOrders = 18;
  static const double todayKm = 48.5;
  static const double todayHours = 6.5;
  static const int todayPerOrderPaise = 7900;
  static const int streakDays = 3;

  // Calendar week Mon 21 - Sun 27 Dec (920 + 1140 + 1420 = 3480)
  static const String weekPeriodLabel = 'Mon 21 – Sun 27 Dec';
  static const int weekTotalPaise = 348000;
  static const int weekChangePercent = 14;
  static const int weekOrders = 46;
  static const double weekHours = 16.0;
  static const int weekPerHourPaise = 21800;
  static const double weekPerKm = 30.66;

  static const List<V2PreviewDay> weekDays = [
    V2PreviewDay(
      date: '2026-12-21',
      shortDay: 'M',
      label: 'Mon 21 Dec',
      earningsPaise: 92000,
      orders: 13,
      hours: 4.0,
      dayKm: 30.2,
      spendPaise: 12000,
    ),
    V2PreviewDay(
      date: '2026-12-22',
      shortDay: 'T',
      label: 'Tue 22 Dec',
      earningsPaise: 114000,
      orders: 15,
      hours: 5.5,
      dayKm: 34.8,
      spendPaise: 9000,
    ),
    V2PreviewDay(
      date: '2026-12-23',
      shortDay: 'W',
      label: 'Wed 23 Dec',
      earningsPaise: 142000,
      orders: 18,
      hours: 6.5,
      dayKm: 48.5,
      spendPaise: 25000,
      isToday: true,
    ),
    V2PreviewDay(
      date: '2026-12-24',
      shortDay: 'T',
      label: 'Thu 24 Dec',
      earningsPaise: null,
      isFuture: true,
    ),
    V2PreviewDay(
      date: '2026-12-25',
      shortDay: 'F',
      label: 'Fri 25 Dec',
      earningsPaise: null,
      isFuture: true,
    ),
    V2PreviewDay(
      date: '2026-12-26',
      shortDay: 'S',
      label: 'Sat 26 Dec',
      earningsPaise: null,
      isFuture: true,
    ),
    V2PreviewDay(
      date: '2026-12-27',
      shortDay: 'S',
      label: 'Sun 27 Dec',
      earningsPaise: null,
      isFuture: true,
    ),
  ];

  // Add Order preview (payout-only per order/km; tip displayed separately)
  static const int addOrderPayoutPaise = 11800;
  static const int addOrderTipPaise = 1000;
  static const int addOrderCount = 2;
  static const String addOrderPickupExpr = '2.1+1.4';
  static const double addOrderPickupKm = 3.5;
  static const double addOrderDropKm = 3.9;
  static const double addOrderTotalKm = 7.4;
  static const int addOrderPerOrderPaise = 5900;
  static const double addOrderPerKm = 15.9;

  // Targets (server-reconciled)
  static const int targetsRemainingPaise = 1550000;
  static const int targetsDailyNeededPaise = 47900;
  static const int targetsGoalSharePct = 32;
  static const String targetsStatus = 'On track';

  static const List<V2PreviewTarget> targets = [
    V2PreviewTarget(
      name: 'Bike EMI · Monthly 5th',
      paidPaise: 340000,
      totalPaise: 500000,
      remainingPaise: 160000,
      progressPct: 68,
      daysLeft: 13,
      dailyNeededPaise: 12300,
      status: 'Ahead',
      estFinish: '4 Jan',
    ),
    V2PreviewTarget(
      name: 'Emergency Fund',
      paidPaise: 710000,
      totalPaise: 2100000,
      remainingPaise: 1390000,
      progressPct: 34,
      daysLeft: 39,
      dailyNeededPaise: 35600,
      status: 'Behind',
      estFinish: '19 Feb',
    ),
  ];
}
