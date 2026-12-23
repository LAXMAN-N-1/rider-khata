// GENERATED FILE — DO NOT EDIT BY HAND.
// Run: cd backend && .venv/bin/python scripts/generate_dart_client.py

import 'package:rider_khata/core/formatters.dart';

class ApiPaths {
  ApiPaths._();

  static const String health = '/health';
  static const String healthDb = '/health/db';
  static const String authRegister = '/api/v1/auth/register';
  static const String authLogin = '/api/v1/auth/login';
  static const String authLogoutAll = '/api/v1/auth/logout-all';
  static const String me = '/api/v1/me';
  static const String mePassword = '/api/v1/me/password';
  static const String income = '/api/v1/income';
  static const String orders = '/api/v1/orders';
  static const String dutyStart = '/api/v1/duty/start';
  static const String dutyEnd = '/api/v1/duty/end';
  static const String days = '/api/v1/days';
  static const String home = '/api/v1/home';
  static const String spends = '/api/v1/spends';
  static const String quickAdds = '/api/v1/quick-adds';
  static const String categories = '/api/v1/categories';
  static const String targets = '/api/v1/targets';
  static const String achievements = '/api/v1/achievements';
  static const String reportsSummary = '/api/v1/reports/summary';
  static const String reportsIncomeAnalysis = '/api/v1/reports/income-analysis';
  static const String reportsSpendAnalysis = '/api/v1/reports/spend-analysis';
  static const String dashboardToday = '/api/v1/dashboard/today';
  static const String vehicle = '/api/v1/vehicle';
  static const String fuelLogs = '/api/v1/fuel-logs';
  static const String fuelUnlinked = '/api/v1/fuel/unlinked';
  static const String fuelSummary = '/api/v1/fuel/summary';
  static const String fuelMileage = '/api/v1/fuel/mileage';
  static const String fuelEstimate = '/api/v1/fuel/estimate';
  static const String odometerReadings = '/api/v1/odometer-readings';
  static const String appVersion = '/api/v1/app/version';
  static const String appConfig = '/api/v1/app/config';
}

class AppConfigOut {
  final AppVersionOut version;
  final List<CategoryOut> categories;
  final List<CategoryOut> archivedCategories;
  final List<SuggestedCategoryOut>? suggestedCategories;
  final List<String> categoryPalette;
  final List<String> categoryIcons;
  final List<TargetTypeOut> targetTypes;
  final AppLimitsOut limits;
  final String timezone;
  final CurrencyConfigOut currency;
  final String serverTime;
  final List<AppEventOut>? events;

  const AppConfigOut({
    required this.version,
    required this.categories,
    required this.archivedCategories,
    this.suggestedCategories,
    required this.categoryPalette,
    required this.categoryIcons,
    required this.targetTypes,
    required this.limits,
    required this.timezone,
    required this.currency,
    required this.serverTime,
    this.events,
  });

  factory AppConfigOut.fromJson(Map<String, dynamic> json) {
    return AppConfigOut(
      version: AppVersionOut.fromJson(json['version'] as Map<String, dynamic>),
      categories: json['categories'] == null ? const [] : (json['categories'] as List<dynamic>).map((e) => CategoryOut.fromJson(e as Map<String, dynamic>)).toList(),
      archivedCategories: json['archived_categories'] == null ? const [] : (json['archived_categories'] as List<dynamic>).map((e) => CategoryOut.fromJson(e as Map<String, dynamic>)).toList(),
      suggestedCategories: json['suggested_categories'] == null ? null : (json['suggested_categories'] as List<dynamic>).map((e) => SuggestedCategoryOut.fromJson(e as Map<String, dynamic>)).toList(),
      categoryPalette: json['category_palette'] == null ? const [] : (json['category_palette'] as List<dynamic>).map((e) => e.toString()).toList(),
      categoryIcons: json['category_icons'] == null ? const [] : (json['category_icons'] as List<dynamic>).map((e) => e.toString()).toList(),
      targetTypes: json['target_types'] == null ? const [] : (json['target_types'] as List<dynamic>).map((e) => TargetTypeOut.fromJson(e as Map<String, dynamic>)).toList(),
      limits: AppLimitsOut.fromJson(json['limits'] as Map<String, dynamic>),
      timezone: (json['timezone'] ?? '').toString(),
      currency: CurrencyConfigOut.fromJson(json['currency'] as Map<String, dynamic>),
      serverTime: (json['server_time'] ?? '').toString(),
      events: json['events'] == null ? null : (json['events'] as List<dynamic>).map((e) => AppEventOut.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': version.toJson(),
      'categories': categories.map((e) => e.toJson()).toList(),
      'archived_categories': archivedCategories.map((e) => e.toJson()).toList(),
      if (suggestedCategories != null) 'suggested_categories': suggestedCategories!.map((e) => e.toJson()).toList(),
      'category_palette': categoryPalette,
      'category_icons': categoryIcons,
      'target_types': targetTypes.map((e) => e.toJson()).toList(),
      'limits': limits.toJson(),
      'timezone': timezone,
      'currency': currency.toJson(),
      'server_time': serverTime,
      if (events != null) 'events': events!.map((e) => e.toJson()).toList(),
    };
  }
}

class AppEventOut {
  final String id;
  final String startsAt;
  final String endsAt;
  final bool? enabled;

  const AppEventOut({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    this.enabled,
  });

  factory AppEventOut.fromJson(Map<String, dynamic> json) {
    return AppEventOut(
      id: (json['id'] ?? '').toString(),
      startsAt: (json['starts_at'] ?? '').toString(),
      endsAt: (json['ends_at'] ?? '').toString(),
      enabled: json['enabled'] as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'starts_at': startsAt,
      'ends_at': endsAt,
      if (enabled != null) 'enabled': enabled,
    };
  }
}

class AppLimitsOut {
  final int incomeMaxPaise;
  final int spendMinPaise;
  final int spendMaxPaise;
  final int targetMinPaise;
  final int targetMaxPaise;
  final int maxQuickAdds;

  const AppLimitsOut({
    required this.incomeMaxPaise,
    required this.spendMinPaise,
    required this.spendMaxPaise,
    required this.targetMinPaise,
    required this.targetMaxPaise,
    required this.maxQuickAdds,
  });

  factory AppLimitsOut.fromJson(Map<String, dynamic> json) {
    return AppLimitsOut(
      incomeMaxPaise: MoneyFormatter.parsePaise(json['income_max']),
      spendMinPaise: MoneyFormatter.parsePaise(json['spend_min']),
      spendMaxPaise: MoneyFormatter.parsePaise(json['spend_max']),
      targetMinPaise: MoneyFormatter.parsePaise(json['target_min']),
      targetMaxPaise: MoneyFormatter.parsePaise(json['target_max']),
      maxQuickAdds: (json['max_quick_adds'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'income_max': MoneyFormatter.paiseToApiString(incomeMaxPaise),
      'spend_min': MoneyFormatter.paiseToApiString(spendMinPaise),
      'spend_max': MoneyFormatter.paiseToApiString(spendMaxPaise),
      'target_min': MoneyFormatter.paiseToApiString(targetMinPaise),
      'target_max': MoneyFormatter.paiseToApiString(targetMaxPaise),
      'max_quick_adds': maxQuickAdds,
    };
  }
}

class AppVersionOut {
  final String latestVersion;
  final String minVersion;
  final String apkUrl;
  final String? iosUrl;

  const AppVersionOut({
    required this.latestVersion,
    required this.minVersion,
    required this.apkUrl,
    this.iosUrl,
  });

  factory AppVersionOut.fromJson(Map<String, dynamic> json) {
    return AppVersionOut(
      latestVersion: (json['latest_version'] ?? '').toString(),
      minVersion: (json['min_version'] ?? '').toString(),
      apkUrl: (json['apk_url'] ?? '').toString(),
      iosUrl: json['ios_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'latest_version': latestVersion,
      'min_version': minVersion,
      'apk_url': apkUrl,
      if (iosUrl != null) 'ios_url': iosUrl,
    };
  }
}

class AuthResponse {
  final String accessToken;
  final String? tokenType;
  final UserOut user;

  const AuthResponse({
    required this.accessToken,
    this.tokenType,
    required this.user,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      accessToken: (json['access_token'] ?? '').toString(),
      tokenType: json['token_type']?.toString(),
      user: UserOut.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'access_token': accessToken,
      if (tokenType != null) 'token_type': tokenType,
      'user': user.toJson(),
    };
  }
}

class BestDayOut {
  final String date;
  final int incomePaise;

  const BestDayOut({
    required this.date,
    required this.incomePaise,
  });

  factory BestDayOut.fromJson(Map<String, dynamic> json) {
    return BestDayOut(
      date: (json['date'] ?? '').toString(),
      incomePaise: MoneyFormatter.parsePaise(json['income']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'income': MoneyFormatter.paiseToApiString(incomePaise),
    };
  }
}

class BestWeekdayOut {
  final int weekday;
  final String weekdayName;
  final int averageIncomePaise;
  final int daysLogged;

  const BestWeekdayOut({
    required this.weekday,
    required this.weekdayName,
    required this.averageIncomePaise,
    required this.daysLogged,
  });

  factory BestWeekdayOut.fromJson(Map<String, dynamic> json) {
    return BestWeekdayOut(
      weekday: (json['weekday'] as num).toInt(),
      weekdayName: (json['weekday_name'] ?? '').toString(),
      averageIncomePaise: MoneyFormatter.parsePaise(json['average_income']),
      daysLogged: (json['days_logged'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'weekday': weekday,
      'weekday_name': weekdayName,
      'average_income': MoneyFormatter.paiseToApiString(averageIncomePaise),
      'days_logged': daysLogged,
    };
  }
}

class BulkMissingRequest {
  final String? clientId;

  const BulkMissingRequest({
    this.clientId,
  });

  factory BulkMissingRequest.fromJson(Map<String, dynamic> json) {
    return BulkMissingRequest(
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class CategoryCreate {
  final String name;
  final String? slug;
  final String? icon;
  final String? color;
  final int? sortOrder;

  const CategoryCreate({
    required this.name,
    this.slug,
    this.icon,
    this.color,
    this.sortOrder,
  });

  factory CategoryCreate.fromJson(Map<String, dynamic> json) {
    return CategoryCreate(
      name: (json['name'] ?? '').toString(),
      slug: json['slug']?.toString(),
      icon: json['icon']?.toString(),
      color: json['color']?.toString(),
      sortOrder: json['sort_order'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      if (slug != null) 'slug': slug,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (sortOrder != null) 'sort_order': sortOrder,
    };
  }
}

class CategoryOrderUpdate {
  final List<String> orderedIds;

  const CategoryOrderUpdate({
    required this.orderedIds,
  });

  factory CategoryOrderUpdate.fromJson(Map<String, dynamic> json) {
    return CategoryOrderUpdate(
      orderedIds: json['ordered_ids'] == null ? const [] : (json['ordered_ids'] as List<dynamic>).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'ordered_ids': orderedIds,
    };
  }
}

class CategoryOut {
  final String id;
  final String slug;
  final String? systemKey;
  final String name;
  final String icon;
  final String? iconKey;
  final String color;
  final int sortOrder;
  final bool isDefault;
  final String? archivedAt;
  final String createdAt;

  const CategoryOut({
    required this.id,
    required this.slug,
    this.systemKey,
    required this.name,
    required this.icon,
    this.iconKey,
    required this.color,
    required this.sortOrder,
    required this.isDefault,
    this.archivedAt,
    required this.createdAt,
  });

  factory CategoryOut.fromJson(Map<String, dynamic> json) {
    return CategoryOut(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      systemKey: json['system_key']?.toString(),
      name: (json['name'] ?? '').toString(),
      icon: (json['icon'] ?? '').toString(),
      iconKey: json['icon_key']?.toString(),
      color: (json['color'] ?? '').toString(),
      sortOrder: (json['sort_order'] as num).toInt(),
      isDefault: json['is_default'] as bool,
      archivedAt: json['archived_at']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'slug': slug,
      if (systemKey != null) 'system_key': systemKey,
      'name': name,
      'icon': icon,
      if (iconKey != null) 'icon_key': iconKey,
      'color': color,
      'sort_order': sortOrder,
      'is_default': isDefault,
      if (archivedAt != null) 'archived_at': archivedAt,
      'created_at': createdAt,
    };
  }
}

class CategoryUpdate {
  final String? name;
  final String? icon;
  final String? color;
  final int? sortOrder;

  const CategoryUpdate({
    this.name,
    this.icon,
    this.color,
    this.sortOrder,
  });

  factory CategoryUpdate.fromJson(Map<String, dynamic> json) {
    return CategoryUpdate(
      name: json['name']?.toString(),
      icon: json['icon']?.toString(),
      color: json['color']?.toString(),
      sortOrder: json['sort_order'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (sortOrder != null) 'sort_order': sortOrder,
    };
  }
}

class ChangePasswordRequest {
  final String oldPassword;
  final String newPassword;

  const ChangePasswordRequest({
    required this.oldPassword,
    required this.newPassword,
  });

  factory ChangePasswordRequest.fromJson(Map<String, dynamic> json) {
    return ChangePasswordRequest(
      oldPassword: (json['old_password'] ?? '').toString(),
      newPassword: (json['new_password'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'old_password': oldPassword,
      'new_password': newPassword,
    };
  }
}

class ContributionCreate {
  final int amountPaise;
  final String? contributionDate;
  final String? incomeEntryId;
  final String? clientId;

  const ContributionCreate({
    required this.amountPaise,
    this.contributionDate,
    this.incomeEntryId,
    this.clientId,
  });

  factory ContributionCreate.fromJson(Map<String, dynamic> json) {
    return ContributionCreate(
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      contributionDate: json['contribution_date']?.toString(),
      incomeEntryId: json['income_entry_id']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      if (contributionDate != null) 'contribution_date': contributionDate,
      if (incomeEntryId != null) 'income_entry_id': incomeEntryId,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class ContributionOut {
  final String id;
  final String targetId;
  final String contributionDate;
  final int amountPaise;
  final String? incomeEntryId;
  final String? clientId;
  final String createdAt;

  const ContributionOut({
    required this.id,
    required this.targetId,
    required this.contributionDate,
    required this.amountPaise,
    this.incomeEntryId,
    this.clientId,
    required this.createdAt,
  });

  factory ContributionOut.fromJson(Map<String, dynamic> json) {
    return ContributionOut(
      id: (json['id'] ?? '').toString(),
      targetId: (json['target_id'] ?? '').toString(),
      contributionDate: (json['contribution_date'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      incomeEntryId: json['income_entry_id']?.toString(),
      clientId: json['client_id']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'target_id': targetId,
      'contribution_date': contributionDate,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      if (incomeEntryId != null) 'income_entry_id': incomeEntryId,
      if (clientId != null) 'client_id': clientId,
      'created_at': createdAt,
    };
  }
}

class CurrencyConfigOut {
  final String code;
  final String symbol;
  final String locale;

  const CurrencyConfigOut({
    required this.code,
    required this.symbol,
    required this.locale,
  });

  factory CurrencyConfigOut.fromJson(Map<String, dynamic> json) {
    return CurrencyConfigOut(
      code: (json['code'] ?? '').toString(),
      symbol: (json['symbol'] ?? '').toString(),
      locale: (json['locale'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'symbol': symbol,
      'locale': locale,
    };
  }
}

class DailyIncomePoint {
  final String date;
  final int orderEarningsPaise;
  final int incentivePaise;
  final int tipsPaise;
  final int totalPaise;
  final int ordersCount;
  final String hoursWorked;

  const DailyIncomePoint({
    required this.date,
    required this.orderEarningsPaise,
    required this.incentivePaise,
    required this.tipsPaise,
    required this.totalPaise,
    required this.ordersCount,
    required this.hoursWorked,
  });

  factory DailyIncomePoint.fromJson(Map<String, dynamic> json) {
    return DailyIncomePoint(
      date: (json['date'] ?? '').toString(),
      orderEarningsPaise: MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: MoneyFormatter.parsePaise(json['tips']),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursWorked: (json['hours_worked'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise),
      'incentive': MoneyFormatter.paiseToApiString(incentivePaise),
      'tips': MoneyFormatter.paiseToApiString(tipsPaise),
      'total': MoneyFormatter.paiseToApiString(totalPaise),
      'orders_count': ordersCount,
      'hours_worked': hoursWorked,
    };
  }
}

class DailySpendPoint {
  final String date;
  final int amountPaise;

  const DailySpendPoint({
    required this.date,
    required this.amountPaise,
  });

  factory DailySpendPoint.fromJson(Map<String, dynamic> json) {
    return DailySpendPoint(
      date: (json['date'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
    };
  }
}

class DashboardFuelSummary {
  final String? lastMileage;
  final String? averageMileage;
  final String? kmSinceLastFill;
  final int? fuelCostThisWeekPaise;
  final int? estimatedFuelTodayPaise;
  final int? netAfterFuelTodayPaise;
  final String? estimatedRangeKm;
  final bool? lowRangeWarning;
  final String? lastOdometerKm;
  final int? lastRatePerLitrePaise;
  final int? unlinkedPetrolCount;
  final int? fullFillsCount;
  final String? calibrationStatus;
  final String? fuelConfidence;

  const DashboardFuelSummary({
    this.lastMileage,
    this.averageMileage,
    this.kmSinceLastFill,
    this.fuelCostThisWeekPaise,
    this.estimatedFuelTodayPaise,
    this.netAfterFuelTodayPaise,
    this.estimatedRangeKm,
    this.lowRangeWarning,
    this.lastOdometerKm,
    this.lastRatePerLitrePaise,
    this.unlinkedPetrolCount,
    this.fullFillsCount,
    this.calibrationStatus,
    this.fuelConfidence,
  });

  factory DashboardFuelSummary.fromJson(Map<String, dynamic> json) {
    return DashboardFuelSummary(
      lastMileage: json['last_mileage']?.toString(),
      averageMileage: json['average_mileage']?.toString(),
      kmSinceLastFill: json['km_since_last_fill']?.toString(),
      fuelCostThisWeekPaise: json['fuel_cost_this_week'] == null ? null : MoneyFormatter.parsePaise(json['fuel_cost_this_week']),
      estimatedFuelTodayPaise: json['estimated_fuel_today'] == null ? null : MoneyFormatter.parsePaise(json['estimated_fuel_today']),
      netAfterFuelTodayPaise: json['net_after_fuel_today'] == null ? null : MoneyFormatter.parsePaise(json['net_after_fuel_today']),
      estimatedRangeKm: json['estimated_range_km']?.toString(),
      lowRangeWarning: json['low_range_warning'] as bool?,
      lastOdometerKm: json['last_odometer_km']?.toString(),
      lastRatePerLitrePaise: json['last_rate_per_litre'] == null ? null : MoneyFormatter.parsePaise(json['last_rate_per_litre']),
      unlinkedPetrolCount: json['unlinked_petrol_count'] as int?,
      fullFillsCount: json['full_fills_count'] as int?,
      calibrationStatus: json['calibration_status']?.toString(),
      fuelConfidence: json['fuel_confidence']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (lastMileage != null) 'last_mileage': lastMileage,
      if (averageMileage != null) 'average_mileage': averageMileage,
      if (kmSinceLastFill != null) 'km_since_last_fill': kmSinceLastFill,
      if (fuelCostThisWeekPaise != null) 'fuel_cost_this_week': MoneyFormatter.paiseToApiString(fuelCostThisWeekPaise!),
      if (estimatedFuelTodayPaise != null) 'estimated_fuel_today': MoneyFormatter.paiseToApiString(estimatedFuelTodayPaise!),
      if (netAfterFuelTodayPaise != null) 'net_after_fuel_today': MoneyFormatter.paiseToApiString(netAfterFuelTodayPaise!),
      if (estimatedRangeKm != null) 'estimated_range_km': estimatedRangeKm,
      if (lowRangeWarning != null) 'low_range_warning': lowRangeWarning,
      if (lastOdometerKm != null) 'last_odometer_km': lastOdometerKm,
      if (lastRatePerLitrePaise != null) 'last_rate_per_litre': MoneyFormatter.paiseToApiString(lastRatePerLitrePaise!),
      if (unlinkedPetrolCount != null) 'unlinked_petrol_count': unlinkedPetrolCount,
      if (fullFillsCount != null) 'full_fills_count': fullFillsCount,
      if (calibrationStatus != null) 'calibration_status': calibrationStatus,
      if (fuelConfidence != null) 'fuel_confidence': fuelConfidence,
    };
  }
}

class DashboardTargetSummary {
  final String id;
  final String name;
  final String type;
  final int totalAmountPaise;
  final int paidPaise;
  final int remainingPaise;
  final String progressPercent;
  final String? deadline;

  const DashboardTargetSummary({
    required this.id,
    required this.name,
    required this.type,
    required this.totalAmountPaise,
    required this.paidPaise,
    required this.remainingPaise,
    required this.progressPercent,
    this.deadline,
  });

  factory DashboardTargetSummary.fromJson(Map<String, dynamic> json) {
    return DashboardTargetSummary(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      totalAmountPaise: MoneyFormatter.parsePaise(json['total_amount']),
      paidPaise: MoneyFormatter.parsePaise(json['paid']),
      remainingPaise: MoneyFormatter.parsePaise(json['remaining']),
      progressPercent: (json['progress_percent'] ?? '').toString(),
      deadline: json['deadline']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'type': type,
      'total_amount': MoneyFormatter.paiseToApiString(totalAmountPaise),
      'paid': MoneyFormatter.paiseToApiString(paidPaise),
      'remaining': MoneyFormatter.paiseToApiString(remainingPaise),
      'progress_percent': progressPercent,
      if (deadline != null) 'deadline': deadline,
    };
  }
}

class DashboardTodayOut {
  final String date;
  final TodayIncomeSummary todayIncome;
  final int todaySpendPaise;
  final int netProfitPaise;
  final String keepPercent;
  final int dailyGoalPaise;
  final String goalProgressPercent;
  final bool goalReached;
  final Last7DaysSummary last7Days;
  final List<DashboardTargetSummary> topTargets;
  final List<SpendOut> recentSpends;
  final DashboardFuelSummary? fuel;

  const DashboardTodayOut({
    required this.date,
    required this.todayIncome,
    required this.todaySpendPaise,
    required this.netProfitPaise,
    required this.keepPercent,
    required this.dailyGoalPaise,
    required this.goalProgressPercent,
    required this.goalReached,
    required this.last7Days,
    required this.topTargets,
    required this.recentSpends,
    this.fuel,
  });

  factory DashboardTodayOut.fromJson(Map<String, dynamic> json) {
    return DashboardTodayOut(
      date: (json['date'] ?? '').toString(),
      todayIncome: TodayIncomeSummary.fromJson(json['today_income'] as Map<String, dynamic>),
      todaySpendPaise: MoneyFormatter.parsePaise(json['today_spend']),
      netProfitPaise: MoneyFormatter.parsePaise(json['net_profit']),
      keepPercent: (json['keep_percent'] ?? '').toString(),
      dailyGoalPaise: MoneyFormatter.parsePaise(json['daily_goal']),
      goalProgressPercent: (json['goal_progress_percent'] ?? '').toString(),
      goalReached: json['goal_reached'] as bool,
      last7Days: Last7DaysSummary.fromJson(json['last_7_days'] as Map<String, dynamic>),
      topTargets: json['top_targets'] == null ? const [] : (json['top_targets'] as List<dynamic>).map((e) => DashboardTargetSummary.fromJson(e as Map<String, dynamic>)).toList(),
      recentSpends: json['recent_spends'] == null ? const [] : (json['recent_spends'] as List<dynamic>).map((e) => SpendOut.fromJson(e as Map<String, dynamic>)).toList(),
      fuel: json['fuel'] == null ? null : DashboardFuelSummary.fromJson(json['fuel'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'today_income': todayIncome.toJson(),
      'today_spend': MoneyFormatter.paiseToApiString(todaySpendPaise),
      'net_profit': MoneyFormatter.paiseToApiString(netProfitPaise),
      'keep_percent': keepPercent,
      'daily_goal': MoneyFormatter.paiseToApiString(dailyGoalPaise),
      'goal_progress_percent': goalProgressPercent,
      'goal_reached': goalReached,
      'last_7_days': last7Days.toJson(),
      'top_targets': topTargets.map((e) => e.toJson()).toList(),
      'recent_spends': recentSpends.map((e) => e.toJson()).toList(),
      if (fuel != null) 'fuel': fuel!.toJson(),
    };
  }
}

class DayEntryUpsertRequest {
  final int? orderEarningsPaise;
  final int? incentivePaise;
  final int? tipsPaise;
  final int? ordersCount;
  final String? hoursWorked;
  final String? odometerStartKm;
  final String? odometerEndKm;
  final String? dutyStartedAt;
  final String? dutyEndedAt;
  final String? note;
  final String? clientId;

  const DayEntryUpsertRequest({
    this.orderEarningsPaise,
    this.incentivePaise,
    this.tipsPaise,
    this.ordersCount,
    this.hoursWorked,
    this.odometerStartKm,
    this.odometerEndKm,
    this.dutyStartedAt,
    this.dutyEndedAt,
    this.note,
    this.clientId,
  });

  factory DayEntryUpsertRequest.fromJson(Map<String, dynamic> json) {
    return DayEntryUpsertRequest(
      orderEarningsPaise: json['order_earnings'] == null ? null : MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: json['incentive'] == null ? null : MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: json['tips'] == null ? null : MoneyFormatter.parsePaise(json['tips']),
      ordersCount: json['orders_count'] as int?,
      hoursWorked: json['hours_worked']?.toString(),
      odometerStartKm: json['odometer_start_km']?.toString(),
      odometerEndKm: json['odometer_end_km']?.toString(),
      dutyStartedAt: json['duty_started_at']?.toString(),
      dutyEndedAt: json['duty_ended_at']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (orderEarningsPaise != null) 'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise!),
      if (incentivePaise != null) 'incentive': MoneyFormatter.paiseToApiString(incentivePaise!),
      if (tipsPaise != null) 'tips': MoneyFormatter.paiseToApiString(tipsPaise!),
      if (ordersCount != null) 'orders_count': ordersCount,
      if (hoursWorked != null) 'hours_worked': hoursWorked,
      if (odometerStartKm != null) 'odometer_start_km': odometerStartKm,
      if (odometerEndKm != null) 'odometer_end_km': odometerEndKm,
      if (dutyStartedAt != null) 'duty_started_at': dutyStartedAt,
      if (dutyEndedAt != null) 'duty_ended_at': dutyEndedAt,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class DayFuelMetrics {
  final String? litres;
  final int? fuelUsedCostPaise;
  final int? petrolBoughtPaise;
  final String? dayMileageKmL;
  final int? costPerKmPaise;
  final String? confidence;
  final String? calibrationStatus;
  final int? fullFillsCount;

  const DayFuelMetrics({
    this.litres,
    this.fuelUsedCostPaise,
    this.petrolBoughtPaise,
    this.dayMileageKmL,
    this.costPerKmPaise,
    this.confidence,
    this.calibrationStatus,
    this.fullFillsCount,
  });

  factory DayFuelMetrics.fromJson(Map<String, dynamic> json) {
    return DayFuelMetrics(
      litres: json['litres']?.toString(),
      fuelUsedCostPaise: json['fuel_used_cost'] == null ? null : MoneyFormatter.parsePaise(json['fuel_used_cost']),
      petrolBoughtPaise: json['petrol_bought'] == null ? null : MoneyFormatter.parsePaise(json['petrol_bought']),
      dayMileageKmL: json['day_mileage_km_l']?.toString(),
      costPerKmPaise: json['cost_per_km'] == null ? null : MoneyFormatter.parsePaise(json['cost_per_km']),
      confidence: json['confidence']?.toString(),
      calibrationStatus: json['calibration_status']?.toString(),
      fullFillsCount: json['full_fills_count'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (litres != null) 'litres': litres,
      if (fuelUsedCostPaise != null) 'fuel_used_cost': MoneyFormatter.paiseToApiString(fuelUsedCostPaise!),
      if (petrolBoughtPaise != null) 'petrol_bought': MoneyFormatter.paiseToApiString(petrolBoughtPaise!),
      if (dayMileageKmL != null) 'day_mileage_km_l': dayMileageKmL,
      if (costPerKmPaise != null) 'cost_per_km': MoneyFormatter.paiseToApiString(costPerKmPaise!),
      if (confidence != null) 'confidence': confidence,
      if (calibrationStatus != null) 'calibration_status': calibrationStatus,
      if (fullFillsCount != null) 'full_fills_count': fullFillsCount,
    };
  }
}

class DayMetricsListOut {
  final String fromDate;
  final String toDate;
  final List<DayMetricsOut> items;

  const DayMetricsListOut({
    required this.fromDate,
    required this.toDate,
    required this.items,
  });

  factory DayMetricsListOut.fromJson(Map<String, dynamic> json) {
    return DayMetricsListOut(
      fromDate: (json['from_date'] ?? '').toString(),
      toDate: (json['to_date'] ?? '').toString(),
      items: json['items'] == null ? const [] : (json['items'] as List<dynamic>).map((e) => DayMetricsOut.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'from_date': fromDate,
      'to_date': toDate,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }
}

class DayMetricsOut {
  final String date;
  final int? earningsPaise;
  final String? earningsSource;
  final int? spendPaise;
  final int? netProfitPaise;
  final String? keepPercent;
  final int? ordersCount;
  final String? hoursWorked;
  final int? perOrderPaise;
  final int? perHourPaise;
  final String? orderKm;
  final String? dayKm;
  final String? deadKm;
  final String? productiveKmPercent;
  final int? earningsPerKmPaise;
  final int? payPerOrderKmPaise;
  final int? incomeAfterFuelPaise;
  final int? incomeAfterFuelPerKmPaise;
  final String? dutyState;
  final String? odometerStartKm;
  final String? odometerEndKm;
  final String? dutyStartedAt;
  final String? dutyEndedAt;
  final String? dayEntryId;
  final String? dayEntryClientId;
  final DuplicateNoticeOut? duplicateNotice;
  final DayTallySummary tally;
  final DayFuelMetrics fuel;
  final List<String>? warnings;
  final List<OrderOut>? orders;
  final List<IncomeOut>? dayEntries;

  const DayMetricsOut({
    required this.date,
    this.earningsPaise,
    this.earningsSource,
    this.spendPaise,
    this.netProfitPaise,
    this.keepPercent,
    this.ordersCount,
    this.hoursWorked,
    this.perOrderPaise,
    this.perHourPaise,
    this.orderKm,
    this.dayKm,
    this.deadKm,
    this.productiveKmPercent,
    this.earningsPerKmPaise,
    this.payPerOrderKmPaise,
    this.incomeAfterFuelPaise,
    this.incomeAfterFuelPerKmPaise,
    this.dutyState,
    this.odometerStartKm,
    this.odometerEndKm,
    this.dutyStartedAt,
    this.dutyEndedAt,
    this.dayEntryId,
    this.dayEntryClientId,
    this.duplicateNotice,
    required this.tally,
    required this.fuel,
    this.warnings,
    this.orders,
    this.dayEntries,
  });

  factory DayMetricsOut.fromJson(Map<String, dynamic> json) {
    return DayMetricsOut(
      date: (json['date'] ?? '').toString(),
      earningsPaise: json['earnings'] == null ? null : MoneyFormatter.parsePaise(json['earnings']),
      earningsSource: json['earnings_source']?.toString(),
      spendPaise: json['spend'] == null ? null : MoneyFormatter.parsePaise(json['spend']),
      netProfitPaise: json['net_profit'] == null ? null : MoneyFormatter.parsePaise(json['net_profit']),
      keepPercent: json['keep_percent']?.toString(),
      ordersCount: json['orders_count'] as int?,
      hoursWorked: json['hours_worked']?.toString(),
      perOrderPaise: json['per_order'] == null ? null : MoneyFormatter.parsePaise(json['per_order']),
      perHourPaise: json['per_hour'] == null ? null : MoneyFormatter.parsePaise(json['per_hour']),
      orderKm: json['order_km']?.toString(),
      dayKm: json['day_km']?.toString(),
      deadKm: json['dead_km']?.toString(),
      productiveKmPercent: json['productive_km_percent']?.toString(),
      earningsPerKmPaise: json['earnings_per_km'] == null ? null : MoneyFormatter.parsePaise(json['earnings_per_km']),
      payPerOrderKmPaise: json['pay_per_order_km'] == null ? null : MoneyFormatter.parsePaise(json['pay_per_order_km']),
      incomeAfterFuelPaise: json['income_after_fuel'] == null ? null : MoneyFormatter.parsePaise(json['income_after_fuel']),
      incomeAfterFuelPerKmPaise: json['income_after_fuel_per_km'] == null ? null : MoneyFormatter.parsePaise(json['income_after_fuel_per_km']),
      dutyState: json['duty_state']?.toString(),
      odometerStartKm: json['odometer_start_km']?.toString(),
      odometerEndKm: json['odometer_end_km']?.toString(),
      dutyStartedAt: json['duty_started_at']?.toString(),
      dutyEndedAt: json['duty_ended_at']?.toString(),
      dayEntryId: json['day_entry_id']?.toString(),
      dayEntryClientId: json['day_entry_client_id']?.toString(),
      duplicateNotice: json['duplicate_notice'] == null ? null : DuplicateNoticeOut.fromJson(json['duplicate_notice'] as Map<String, dynamic>),
      tally: DayTallySummary.fromJson(json['tally'] as Map<String, dynamic>),
      fuel: DayFuelMetrics.fromJson(json['fuel'] as Map<String, dynamic>),
      warnings: json['warnings'] == null ? null : (json['warnings'] as List<dynamic>).map((e) => e.toString()).toList(),
      orders: json['orders'] == null ? null : (json['orders'] as List<dynamic>).map((e) => OrderOut.fromJson(e as Map<String, dynamic>)).toList(),
      dayEntries: json['day_entries'] == null ? null : (json['day_entries'] as List<dynamic>).map((e) => IncomeOut.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      if (earningsPaise != null) 'earnings': MoneyFormatter.paiseToApiString(earningsPaise!),
      if (earningsSource != null) 'earnings_source': earningsSource,
      if (spendPaise != null) 'spend': MoneyFormatter.paiseToApiString(spendPaise!),
      if (netProfitPaise != null) 'net_profit': MoneyFormatter.paiseToApiString(netProfitPaise!),
      if (keepPercent != null) 'keep_percent': keepPercent,
      if (ordersCount != null) 'orders_count': ordersCount,
      if (hoursWorked != null) 'hours_worked': hoursWorked,
      if (perOrderPaise != null) 'per_order': MoneyFormatter.paiseToApiString(perOrderPaise!),
      if (perHourPaise != null) 'per_hour': MoneyFormatter.paiseToApiString(perHourPaise!),
      if (orderKm != null) 'order_km': orderKm,
      if (dayKm != null) 'day_km': dayKm,
      if (deadKm != null) 'dead_km': deadKm,
      if (productiveKmPercent != null) 'productive_km_percent': productiveKmPercent,
      if (earningsPerKmPaise != null) 'earnings_per_km': MoneyFormatter.paiseToApiString(earningsPerKmPaise!),
      if (payPerOrderKmPaise != null) 'pay_per_order_km': MoneyFormatter.paiseToApiString(payPerOrderKmPaise!),
      if (incomeAfterFuelPaise != null) 'income_after_fuel': MoneyFormatter.paiseToApiString(incomeAfterFuelPaise!),
      if (incomeAfterFuelPerKmPaise != null) 'income_after_fuel_per_km': MoneyFormatter.paiseToApiString(incomeAfterFuelPerKmPaise!),
      if (dutyState != null) 'duty_state': dutyState,
      if (odometerStartKm != null) 'odometer_start_km': odometerStartKm,
      if (odometerEndKm != null) 'odometer_end_km': odometerEndKm,
      if (dutyStartedAt != null) 'duty_started_at': dutyStartedAt,
      if (dutyEndedAt != null) 'duty_ended_at': dutyEndedAt,
      if (dayEntryId != null) 'day_entry_id': dayEntryId,
      if (dayEntryClientId != null) 'day_entry_client_id': dayEntryClientId,
      if (duplicateNotice != null) 'duplicate_notice': duplicateNotice!.toJson(),
      'tally': tally.toJson(),
      'fuel': fuel.toJson(),
      if (warnings != null) 'warnings': warnings,
      if (orders != null) 'orders': orders!.map((e) => e.toJson()).toList(),
      if (dayEntries != null) 'day_entries': dayEntries!.map((e) => e.toJson()).toList(),
    };
  }
}

class DayTallySummary {
  final String? status;
  final String? badgeLabel;
  final String? tallyNote;
  final String? actionLabel;
  final int? earningsDiffPaise;
  final int? tipsDiffPaise;
  final int? countDiff;
  final String? kmStatus;
  final bool? canResolveMissing;
  final int? missingPayoutPaise;
  final int? missingOrdersCount;
  final int? ordersPayoutSumPaise;
  final int? ordersTipSumPaise;
  final int? ordersCountSum;
  final int? dayEntryOrderEarningsPaise;
  final int? dayEntryIncentivePaise;
  final int? dayEntryTipsPaise;
  final int? dayEntryOrdersCount;

  const DayTallySummary({
    this.status,
    this.badgeLabel,
    this.tallyNote,
    this.actionLabel,
    this.earningsDiffPaise,
    this.tipsDiffPaise,
    this.countDiff,
    this.kmStatus,
    this.canResolveMissing,
    this.missingPayoutPaise,
    this.missingOrdersCount,
    this.ordersPayoutSumPaise,
    this.ordersTipSumPaise,
    this.ordersCountSum,
    this.dayEntryOrderEarningsPaise,
    this.dayEntryIncentivePaise,
    this.dayEntryTipsPaise,
    this.dayEntryOrdersCount,
  });

  factory DayTallySummary.fromJson(Map<String, dynamic> json) {
    return DayTallySummary(
      status: json['status']?.toString(),
      badgeLabel: json['badge_label']?.toString(),
      tallyNote: json['tally_note']?.toString(),
      actionLabel: json['action_label']?.toString(),
      earningsDiffPaise: json['earnings_diff'] == null ? null : MoneyFormatter.parsePaise(json['earnings_diff']),
      tipsDiffPaise: json['tips_diff'] == null ? null : MoneyFormatter.parsePaise(json['tips_diff']),
      countDiff: json['count_diff'] as int?,
      kmStatus: json['km_status']?.toString(),
      canResolveMissing: json['can_resolve_missing'] as bool?,
      missingPayoutPaise: json['missing_payout'] == null ? null : MoneyFormatter.parsePaise(json['missing_payout']),
      missingOrdersCount: json['missing_orders_count'] as int?,
      ordersPayoutSumPaise: json['orders_payout_sum'] == null ? null : MoneyFormatter.parsePaise(json['orders_payout_sum']),
      ordersTipSumPaise: json['orders_tip_sum'] == null ? null : MoneyFormatter.parsePaise(json['orders_tip_sum']),
      ordersCountSum: json['orders_count_sum'] as int?,
      dayEntryOrderEarningsPaise: json['day_entry_order_earnings'] == null ? null : MoneyFormatter.parsePaise(json['day_entry_order_earnings']),
      dayEntryIncentivePaise: json['day_entry_incentive'] == null ? null : MoneyFormatter.parsePaise(json['day_entry_incentive']),
      dayEntryTipsPaise: json['day_entry_tips'] == null ? null : MoneyFormatter.parsePaise(json['day_entry_tips']),
      dayEntryOrdersCount: json['day_entry_orders_count'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (status != null) 'status': status,
      if (badgeLabel != null) 'badge_label': badgeLabel,
      if (tallyNote != null) 'tally_note': tallyNote,
      if (actionLabel != null) 'action_label': actionLabel,
      if (earningsDiffPaise != null) 'earnings_diff': MoneyFormatter.paiseToApiString(earningsDiffPaise!),
      if (tipsDiffPaise != null) 'tips_diff': MoneyFormatter.paiseToApiString(tipsDiffPaise!),
      if (countDiff != null) 'count_diff': countDiff,
      if (kmStatus != null) 'km_status': kmStatus,
      if (canResolveMissing != null) 'can_resolve_missing': canResolveMissing,
      if (missingPayoutPaise != null) 'missing_payout': MoneyFormatter.paiseToApiString(missingPayoutPaise!),
      if (missingOrdersCount != null) 'missing_orders_count': missingOrdersCount,
      if (ordersPayoutSumPaise != null) 'orders_payout_sum': MoneyFormatter.paiseToApiString(ordersPayoutSumPaise!),
      if (ordersTipSumPaise != null) 'orders_tip_sum': MoneyFormatter.paiseToApiString(ordersTipSumPaise!),
      if (ordersCountSum != null) 'orders_count_sum': ordersCountSum,
      if (dayEntryOrderEarningsPaise != null) 'day_entry_order_earnings': MoneyFormatter.paiseToApiString(dayEntryOrderEarningsPaise!),
      if (dayEntryIncentivePaise != null) 'day_entry_incentive': MoneyFormatter.paiseToApiString(dayEntryIncentivePaise!),
      if (dayEntryTipsPaise != null) 'day_entry_tips': MoneyFormatter.paiseToApiString(dayEntryTipsPaise!),
      if (dayEntryOrdersCount != null) 'day_entry_orders_count': dayEntryOrdersCount,
    };
  }
}

class DeleteMeRequest {
  final String password;

  const DeleteMeRequest({
    required this.password,
  });

  factory DeleteMeRequest.fromJson(Map<String, dynamic> json) {
    return DeleteMeRequest(
      password: (json['password'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'password': password,
    };
  }
}

class DuplicateBackupItemOut {
  final String backupId;
  final int orderEarningsPaise;
  final int incentivePaise;
  final int tipsPaise;
  final int totalPaise;
  final int ordersCount;
  final String hoursWorked;
  final String archivedAt;

  const DuplicateBackupItemOut({
    required this.backupId,
    required this.orderEarningsPaise,
    required this.incentivePaise,
    required this.tipsPaise,
    required this.totalPaise,
    required this.ordersCount,
    required this.hoursWorked,
    required this.archivedAt,
  });

  factory DuplicateBackupItemOut.fromJson(Map<String, dynamic> json) {
    return DuplicateBackupItemOut(
      backupId: (json['backup_id'] ?? '').toString(),
      orderEarningsPaise: MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: MoneyFormatter.parsePaise(json['tips']),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursWorked: (json['hours_worked'] ?? '').toString(),
      archivedAt: (json['archived_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'backup_id': backupId,
      'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise),
      'incentive': MoneyFormatter.paiseToApiString(incentivePaise),
      'tips': MoneyFormatter.paiseToApiString(tipsPaise),
      'total': MoneyFormatter.paiseToApiString(totalPaise),
      'orders_count': ordersCount,
      'hours_worked': hoursWorked,
      'archived_at': archivedAt,
    };
  }
}

class DuplicateNoticeOut {
  final String entryDate;
  final int removedCount;
  final String message;
  final List<DuplicateBackupItemOut>? items;

  const DuplicateNoticeOut({
    required this.entryDate,
    required this.removedCount,
    required this.message,
    this.items,
  });

  factory DuplicateNoticeOut.fromJson(Map<String, dynamic> json) {
    return DuplicateNoticeOut(
      entryDate: (json['entry_date'] ?? '').toString(),
      removedCount: (json['removed_count'] as num).toInt(),
      message: (json['message'] ?? '').toString(),
      items: json['items'] == null ? null : (json['items'] as List<dynamic>).map((e) => DuplicateBackupItemOut.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'entry_date': entryDate,
      'removed_count': removedCount,
      'message': message,
      if (items != null) 'items': items!.map((e) => e.toJson()).toList(),
    };
  }
}

class DutyEndRequest {
  final String? entryDate;
  final int? orderEarningsPaise;
  final int? incentivePaise;
  final int? tipsPaise;
  final int? ordersCount;
  final String? hoursWorked;
  final String? odometerStartKm;
  final String? odometerEndKm;
  final String? dutyStartedAt;
  final String? dutyEndedAt;
  final String? note;
  final String? clientId;

  const DutyEndRequest({
    this.entryDate,
    this.orderEarningsPaise,
    this.incentivePaise,
    this.tipsPaise,
    this.ordersCount,
    this.hoursWorked,
    this.odometerStartKm,
    this.odometerEndKm,
    this.dutyStartedAt,
    this.dutyEndedAt,
    this.note,
    this.clientId,
  });

  factory DutyEndRequest.fromJson(Map<String, dynamic> json) {
    return DutyEndRequest(
      entryDate: json['entry_date']?.toString(),
      orderEarningsPaise: json['order_earnings'] == null ? null : MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: json['incentive'] == null ? null : MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: json['tips'] == null ? null : MoneyFormatter.parsePaise(json['tips']),
      ordersCount: json['orders_count'] as int?,
      hoursWorked: json['hours_worked']?.toString(),
      odometerStartKm: json['odometer_start_km']?.toString(),
      odometerEndKm: json['odometer_end_km']?.toString(),
      dutyStartedAt: json['duty_started_at']?.toString(),
      dutyEndedAt: json['duty_ended_at']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      if (orderEarningsPaise != null) 'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise!),
      if (incentivePaise != null) 'incentive': MoneyFormatter.paiseToApiString(incentivePaise!),
      if (tipsPaise != null) 'tips': MoneyFormatter.paiseToApiString(tipsPaise!),
      if (ordersCount != null) 'orders_count': ordersCount,
      if (hoursWorked != null) 'hours_worked': hoursWorked,
      if (odometerStartKm != null) 'odometer_start_km': odometerStartKm,
      if (odometerEndKm != null) 'odometer_end_km': odometerEndKm,
      if (dutyStartedAt != null) 'duty_started_at': dutyStartedAt,
      if (dutyEndedAt != null) 'duty_ended_at': dutyEndedAt,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class DutyStartRequest {
  final String? entryDate;
  final String odometerStartKm;
  final String? startedAt;
  final String? clientId;

  const DutyStartRequest({
    this.entryDate,
    required this.odometerStartKm,
    this.startedAt,
    this.clientId,
  });

  factory DutyStartRequest.fromJson(Map<String, dynamic> json) {
    return DutyStartRequest(
      entryDate: json['entry_date']?.toString(),
      odometerStartKm: (json['odometer_start_km'] ?? '').toString(),
      startedAt: json['started_at']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      'odometer_start_km': odometerStartKm,
      if (startedAt != null) 'started_at': startedAt,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class FuelEstimateOut {
  final String vehicleId;
  final String? tankCapacityL;
  final String? averageMileageKmL;
  final String? lastFullOdometerKm;
  final String? latestOdometerKm;
  final String? kmSinceLastFull;
  final String? estimatedFuelLeftL;
  final String? estimatedRangeKm;
  final String? avgKmPerDay;
  final String? nextFillDate;
  final bool? lowRangeWarning;
  final bool? isEstimate;
  final String? statusNote;

  const FuelEstimateOut({
    required this.vehicleId,
    this.tankCapacityL,
    this.averageMileageKmL,
    this.lastFullOdometerKm,
    this.latestOdometerKm,
    this.kmSinceLastFull,
    this.estimatedFuelLeftL,
    this.estimatedRangeKm,
    this.avgKmPerDay,
    this.nextFillDate,
    this.lowRangeWarning,
    this.isEstimate,
    this.statusNote,
  });

  factory FuelEstimateOut.fromJson(Map<String, dynamic> json) {
    return FuelEstimateOut(
      vehicleId: (json['vehicle_id'] ?? '').toString(),
      tankCapacityL: json['tank_capacity_l']?.toString(),
      averageMileageKmL: json['average_mileage_km_l']?.toString(),
      lastFullOdometerKm: json['last_full_odometer_km']?.toString(),
      latestOdometerKm: json['latest_odometer_km']?.toString(),
      kmSinceLastFull: json['km_since_last_full']?.toString(),
      estimatedFuelLeftL: json['estimated_fuel_left_l']?.toString(),
      estimatedRangeKm: json['estimated_range_km']?.toString(),
      avgKmPerDay: json['avg_km_per_day']?.toString(),
      nextFillDate: json['next_fill_date']?.toString(),
      lowRangeWarning: json['low_range_warning'] as bool?,
      isEstimate: json['is_estimate'] as bool?,
      statusNote: json['status_note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'vehicle_id': vehicleId,
      if (tankCapacityL != null) 'tank_capacity_l': tankCapacityL,
      if (averageMileageKmL != null) 'average_mileage_km_l': averageMileageKmL,
      if (lastFullOdometerKm != null) 'last_full_odometer_km': lastFullOdometerKm,
      if (latestOdometerKm != null) 'latest_odometer_km': latestOdometerKm,
      if (kmSinceLastFull != null) 'km_since_last_full': kmSinceLastFull,
      if (estimatedFuelLeftL != null) 'estimated_fuel_left_l': estimatedFuelLeftL,
      if (estimatedRangeKm != null) 'estimated_range_km': estimatedRangeKm,
      if (avgKmPerDay != null) 'avg_km_per_day': avgKmPerDay,
      if (nextFillDate != null) 'next_fill_date': nextFillDate,
      if (lowRangeWarning != null) 'low_range_warning': lowRangeWarning,
      if (isEstimate != null) 'is_estimate': isEstimate,
      if (statusNote != null) 'status_note': statusNote,
    };
  }
}

class FuelInsightOut {
  final String code;
  final String title;
  final String tone;

  const FuelInsightOut({
    required this.code,
    required this.title,
    required this.tone,
  });

  factory FuelInsightOut.fromJson(Map<String, dynamic> json) {
    return FuelInsightOut(
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      tone: (json['tone'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'title': title,
      'tone': tone,
    };
  }
}

class FuelLogCreate {
  final String? vehicleId;
  final String? logDate;
  final String odometerKm;
  final String litres;
  final int pricePerLitrePaise;
  final int amountPaise;
  final bool? isFullTank;
  final bool? odometerReset;
  final String? spendEntryId;
  final String? note;
  final String? pump;
  final String? clientId;

  const FuelLogCreate({
    this.vehicleId,
    this.logDate,
    required this.odometerKm,
    required this.litres,
    required this.pricePerLitrePaise,
    required this.amountPaise,
    this.isFullTank,
    this.odometerReset,
    this.spendEntryId,
    this.note,
    this.pump,
    this.clientId,
  });

  factory FuelLogCreate.fromJson(Map<String, dynamic> json) {
    return FuelLogCreate(
      vehicleId: json['vehicle_id']?.toString(),
      logDate: json['log_date']?.toString(),
      odometerKm: (json['odometer_km'] ?? '').toString(),
      litres: (json['litres'] ?? '').toString(),
      pricePerLitrePaise: MoneyFormatter.parsePaise(json['price_per_litre']),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      isFullTank: json['is_full_tank'] as bool?,
      odometerReset: json['odometer_reset'] as bool?,
      spendEntryId: json['spend_entry_id']?.toString(),
      note: json['note']?.toString(),
      pump: json['pump']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (logDate != null) 'log_date': logDate,
      'odometer_km': odometerKm,
      'litres': litres,
      'price_per_litre': MoneyFormatter.paiseToApiString(pricePerLitrePaise),
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      if (isFullTank != null) 'is_full_tank': isFullTank,
      if (odometerReset != null) 'odometer_reset': odometerReset,
      if (spendEntryId != null) 'spend_entry_id': spendEntryId,
      if (note != null) 'note': note,
      if (pump != null) 'pump': pump,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class FuelLogListOut {
  final List<FuelLogOut> items;
  final int total;
  final int limit;
  final int offset;

  const FuelLogListOut({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  factory FuelLogListOut.fromJson(Map<String, dynamic> json) {
    return FuelLogListOut(
      items: json['items'] == null ? const [] : (json['items'] as List<dynamic>).map((e) => FuelLogOut.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toInt(),
      limit: (json['limit'] as num).toInt(),
      offset: (json['offset'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((e) => e.toJson()).toList(),
      'total': total,
      'limit': limit,
      'offset': offset,
    };
  }
}

class FuelLogOut {
  final String id;
  final String vehicleId;
  final String logDate;
  final String odometerKm;
  final String litres;
  final int pricePerLitrePaise;
  final int amountPaise;
  final bool isFullTank;
  final bool odometerReset;
  final bool mileageConfirmed;
  final String? spendEntryId;
  final String? note;
  final String? pump;
  final String? clientId;
  final String createdAt;
  final String updatedAt;
  final String? mileageKmPerL;
  final int? costPerKmPaise;
  final String? distanceSinceLastFillKm;
  final String? segmentDistanceKm;
  final String? segmentLitres;
  final bool? isSuspicious;
  final List<String>? warnings;

  const FuelLogOut({
    required this.id,
    required this.vehicleId,
    required this.logDate,
    required this.odometerKm,
    required this.litres,
    required this.pricePerLitrePaise,
    required this.amountPaise,
    required this.isFullTank,
    required this.odometerReset,
    required this.mileageConfirmed,
    this.spendEntryId,
    this.note,
    this.pump,
    this.clientId,
    required this.createdAt,
    required this.updatedAt,
    this.mileageKmPerL,
    this.costPerKmPaise,
    this.distanceSinceLastFillKm,
    this.segmentDistanceKm,
    this.segmentLitres,
    this.isSuspicious,
    this.warnings,
  });

  factory FuelLogOut.fromJson(Map<String, dynamic> json) {
    return FuelLogOut(
      id: (json['id'] ?? '').toString(),
      vehicleId: (json['vehicle_id'] ?? '').toString(),
      logDate: (json['log_date'] ?? '').toString(),
      odometerKm: (json['odometer_km'] ?? '').toString(),
      litres: (json['litres'] ?? '').toString(),
      pricePerLitrePaise: MoneyFormatter.parsePaise(json['price_per_litre']),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      isFullTank: json['is_full_tank'] as bool,
      odometerReset: json['odometer_reset'] as bool,
      mileageConfirmed: json['mileage_confirmed'] as bool,
      spendEntryId: json['spend_entry_id']?.toString(),
      note: json['note']?.toString(),
      pump: json['pump']?.toString(),
      clientId: json['client_id']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
      mileageKmPerL: json['mileage_km_per_l']?.toString(),
      costPerKmPaise: json['cost_per_km'] == null ? null : MoneyFormatter.parsePaise(json['cost_per_km']),
      distanceSinceLastFillKm: json['distance_since_last_fill_km']?.toString(),
      segmentDistanceKm: json['segment_distance_km']?.toString(),
      segmentLitres: json['segment_litres']?.toString(),
      isSuspicious: json['is_suspicious'] as bool?,
      warnings: json['warnings'] == null ? null : (json['warnings'] as List<dynamic>).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'vehicle_id': vehicleId,
      'log_date': logDate,
      'odometer_km': odometerKm,
      'litres': litres,
      'price_per_litre': MoneyFormatter.paiseToApiString(pricePerLitrePaise),
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'is_full_tank': isFullTank,
      'odometer_reset': odometerReset,
      'mileage_confirmed': mileageConfirmed,
      if (spendEntryId != null) 'spend_entry_id': spendEntryId,
      if (note != null) 'note': note,
      if (pump != null) 'pump': pump,
      if (clientId != null) 'client_id': clientId,
      'created_at': createdAt,
      'updated_at': updatedAt,
      if (mileageKmPerL != null) 'mileage_km_per_l': mileageKmPerL,
      if (costPerKmPaise != null) 'cost_per_km': MoneyFormatter.paiseToApiString(costPerKmPaise!),
      if (distanceSinceLastFillKm != null) 'distance_since_last_fill_km': distanceSinceLastFillKm,
      if (segmentDistanceKm != null) 'segment_distance_km': segmentDistanceKm,
      if (segmentLitres != null) 'segment_litres': segmentLitres,
      if (isSuspicious != null) 'is_suspicious': isSuspicious,
      if (warnings != null) 'warnings': warnings,
    };
  }
}

class FuelLogUpdate {
  final String? logDate;
  final String? odometerKm;
  final String? litres;
  final int? pricePerLitrePaise;
  final int? amountPaise;
  final bool? isFullTank;
  final bool? odometerReset;
  final bool? mileageConfirmed;
  final String? note;
  final String? pump;

  const FuelLogUpdate({
    this.logDate,
    this.odometerKm,
    this.litres,
    this.pricePerLitrePaise,
    this.amountPaise,
    this.isFullTank,
    this.odometerReset,
    this.mileageConfirmed,
    this.note,
    this.pump,
  });

  factory FuelLogUpdate.fromJson(Map<String, dynamic> json) {
    return FuelLogUpdate(
      logDate: json['log_date']?.toString(),
      odometerKm: json['odometer_km']?.toString(),
      litres: json['litres']?.toString(),
      pricePerLitrePaise: json['price_per_litre'] == null ? null : MoneyFormatter.parsePaise(json['price_per_litre']),
      amountPaise: json['amount'] == null ? null : MoneyFormatter.parsePaise(json['amount']),
      isFullTank: json['is_full_tank'] as bool?,
      odometerReset: json['odometer_reset'] as bool?,
      mileageConfirmed: json['mileage_confirmed'] as bool?,
      note: json['note']?.toString(),
      pump: json['pump']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (logDate != null) 'log_date': logDate,
      if (odometerKm != null) 'odometer_km': odometerKm,
      if (litres != null) 'litres': litres,
      if (pricePerLitrePaise != null) 'price_per_litre': MoneyFormatter.paiseToApiString(pricePerLitrePaise!),
      if (amountPaise != null) 'amount': MoneyFormatter.paiseToApiString(amountPaise!),
      if (isFullTank != null) 'is_full_tank': isFullTank,
      if (odometerReset != null) 'odometer_reset': odometerReset,
      if (mileageConfirmed != null) 'mileage_confirmed': mileageConfirmed,
      if (note != null) 'note': note,
      if (pump != null) 'pump': pump,
    };
  }
}

class FuelMileagePoint {
  final String logId;
  final String date;
  final String odometerKm;
  final String distanceKm;
  final String litres;
  final int costPaise;
  final String mileageKmPerL;
  final int? costPerKmPaise;
  final bool? isSuspicious;
  final bool? confirmed;

  const FuelMileagePoint({
    required this.logId,
    required this.date,
    required this.odometerKm,
    required this.distanceKm,
    required this.litres,
    required this.costPaise,
    required this.mileageKmPerL,
    this.costPerKmPaise,
    this.isSuspicious,
    this.confirmed,
  });

  factory FuelMileagePoint.fromJson(Map<String, dynamic> json) {
    return FuelMileagePoint(
      logId: (json['log_id'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      odometerKm: (json['odometer_km'] ?? '').toString(),
      distanceKm: (json['distance_km'] ?? '').toString(),
      litres: (json['litres'] ?? '').toString(),
      costPaise: MoneyFormatter.parsePaise(json['cost']),
      mileageKmPerL: (json['mileage_km_per_l'] ?? '').toString(),
      costPerKmPaise: json['cost_per_km'] == null ? null : MoneyFormatter.parsePaise(json['cost_per_km']),
      isSuspicious: json['is_suspicious'] as bool?,
      confirmed: json['confirmed'] as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'log_id': logId,
      'date': date,
      'odometer_km': odometerKm,
      'distance_km': distanceKm,
      'litres': litres,
      'cost': MoneyFormatter.paiseToApiString(costPaise),
      'mileage_km_per_l': mileageKmPerL,
      if (costPerKmPaise != null) 'cost_per_km': MoneyFormatter.paiseToApiString(costPerKmPaise!),
      if (isSuspicious != null) 'is_suspicious': isSuspicious,
      if (confirmed != null) 'confirmed': confirmed,
    };
  }
}

class FuelMileageSeriesOut {
  final String period;
  final String? averageMileage;
  final String? lifetimeAvgMileage;
  final List<FuelMileagePoint> points;

  const FuelMileageSeriesOut({
    required this.period,
    this.averageMileage,
    this.lifetimeAvgMileage,
    required this.points,
  });

  factory FuelMileageSeriesOut.fromJson(Map<String, dynamic> json) {
    return FuelMileageSeriesOut(
      period: (json['period'] ?? '').toString(),
      averageMileage: json['average_mileage']?.toString(),
      lifetimeAvgMileage: json['lifetime_avg_mileage']?.toString(),
      points: json['points'] == null ? const [] : (json['points'] as List<dynamic>).map((e) => FuelMileagePoint.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'period': period,
      if (averageMileage != null) 'average_mileage': averageMileage,
      if (lifetimeAvgMileage != null) 'lifetime_avg_mileage': lifetimeAvgMileage,
      'points': points.map((e) => e.toJson()).toList(),
    };
  }
}

class FuelSummaryOut {
  final String period;
  final String? fromDate;
  final String? toDate;
  final VehicleOut vehicle;
  final String kmRidden;
  final String litres;
  final int fuelCostPaise;
  final int? petrolBoughtPaise;
  final int? fuelLogCostPaise;
  final String? fuelUsedLitres;
  final int? fuelUsedCostPaise;
  final String? fuelConfidence;
  final int fillsCount;
  final String? averageMileage;
  final int? averagePricePerLitrePaise;
  final int? fuelCostPerKmPaise;
  final String? fuelPercentOfIncome;
  final int? earningsPerKmPaise;
  final int? incomeAfterFuelPaise;
  final int? netAfterFuelPaise;
  final int? kmCoverageDays;
  final int? totalLoggedDays;
  final int? unlinkedPetrolCount;
  final int? unlinkedPetrolAmountPaise;
  final int? fullFillsCount;
  final String? calibrationStatus;
  final bool? needsCalibrationNudge;
  final String? lifetimeAvgMileage;
  final String? last5AvgMileage;
  final String? bestMileage;
  final String? worstMileage;
  final String? lastFillMileage;
  final String? lastFillVsAvgDelta;
  final int? lastRatePerLitrePaise;
  final bool? lastIsFullTank;
  final String? lastOdometerKm;
  final String? kmSinceLastFill;
  final int? validSegmentsCount;
  final int? totalFillsCount;
  final List<FuelInsightOut>? insights;

  const FuelSummaryOut({
    required this.period,
    this.fromDate,
    this.toDate,
    required this.vehicle,
    required this.kmRidden,
    required this.litres,
    required this.fuelCostPaise,
    this.petrolBoughtPaise,
    this.fuelLogCostPaise,
    this.fuelUsedLitres,
    this.fuelUsedCostPaise,
    this.fuelConfidence,
    required this.fillsCount,
    this.averageMileage,
    this.averagePricePerLitrePaise,
    this.fuelCostPerKmPaise,
    this.fuelPercentOfIncome,
    this.earningsPerKmPaise,
    this.incomeAfterFuelPaise,
    this.netAfterFuelPaise,
    this.kmCoverageDays,
    this.totalLoggedDays,
    this.unlinkedPetrolCount,
    this.unlinkedPetrolAmountPaise,
    this.fullFillsCount,
    this.calibrationStatus,
    this.needsCalibrationNudge,
    this.lifetimeAvgMileage,
    this.last5AvgMileage,
    this.bestMileage,
    this.worstMileage,
    this.lastFillMileage,
    this.lastFillVsAvgDelta,
    this.lastRatePerLitrePaise,
    this.lastIsFullTank,
    this.lastOdometerKm,
    this.kmSinceLastFill,
    this.validSegmentsCount,
    this.totalFillsCount,
    this.insights,
  });

  factory FuelSummaryOut.fromJson(Map<String, dynamic> json) {
    return FuelSummaryOut(
      period: (json['period'] ?? '').toString(),
      fromDate: json['from_date']?.toString(),
      toDate: json['to_date']?.toString(),
      vehicle: VehicleOut.fromJson(json['vehicle'] as Map<String, dynamic>),
      kmRidden: (json['km_ridden'] ?? '').toString(),
      litres: (json['litres'] ?? '').toString(),
      fuelCostPaise: MoneyFormatter.parsePaise(json['fuel_cost']),
      petrolBoughtPaise: json['petrol_bought'] == null ? null : MoneyFormatter.parsePaise(json['petrol_bought']),
      fuelLogCostPaise: json['fuel_log_cost'] == null ? null : MoneyFormatter.parsePaise(json['fuel_log_cost']),
      fuelUsedLitres: json['fuel_used_litres']?.toString(),
      fuelUsedCostPaise: json['fuel_used_cost'] == null ? null : MoneyFormatter.parsePaise(json['fuel_used_cost']),
      fuelConfidence: json['fuel_confidence']?.toString(),
      fillsCount: (json['fills_count'] as num).toInt(),
      averageMileage: json['average_mileage']?.toString(),
      averagePricePerLitrePaise: json['average_price_per_litre'] == null ? null : MoneyFormatter.parsePaise(json['average_price_per_litre']),
      fuelCostPerKmPaise: json['fuel_cost_per_km'] == null ? null : MoneyFormatter.parsePaise(json['fuel_cost_per_km']),
      fuelPercentOfIncome: json['fuel_percent_of_income']?.toString(),
      earningsPerKmPaise: json['earnings_per_km'] == null ? null : MoneyFormatter.parsePaise(json['earnings_per_km']),
      incomeAfterFuelPaise: json['income_after_fuel'] == null ? null : MoneyFormatter.parsePaise(json['income_after_fuel']),
      netAfterFuelPaise: json['net_after_fuel'] == null ? null : MoneyFormatter.parsePaise(json['net_after_fuel']),
      kmCoverageDays: json['km_coverage_days'] as int?,
      totalLoggedDays: json['total_logged_days'] as int?,
      unlinkedPetrolCount: json['unlinked_petrol_count'] as int?,
      unlinkedPetrolAmountPaise: json['unlinked_petrol_amount'] == null ? null : MoneyFormatter.parsePaise(json['unlinked_petrol_amount']),
      fullFillsCount: json['full_fills_count'] as int?,
      calibrationStatus: json['calibration_status']?.toString(),
      needsCalibrationNudge: json['needs_calibration_nudge'] as bool?,
      lifetimeAvgMileage: json['lifetime_avg_mileage']?.toString(),
      last5AvgMileage: json['last_5_avg_mileage']?.toString(),
      bestMileage: json['best_mileage']?.toString(),
      worstMileage: json['worst_mileage']?.toString(),
      lastFillMileage: json['last_fill_mileage']?.toString(),
      lastFillVsAvgDelta: json['last_fill_vs_avg_delta']?.toString(),
      lastRatePerLitrePaise: json['last_rate_per_litre'] == null ? null : MoneyFormatter.parsePaise(json['last_rate_per_litre']),
      lastIsFullTank: json['last_is_full_tank'] as bool?,
      lastOdometerKm: json['last_odometer_km']?.toString(),
      kmSinceLastFill: json['km_since_last_fill']?.toString(),
      validSegmentsCount: json['valid_segments_count'] as int?,
      totalFillsCount: json['total_fills_count'] as int?,
      insights: json['insights'] == null ? null : (json['insights'] as List<dynamic>).map((e) => FuelInsightOut.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'period': period,
      if (fromDate != null) 'from_date': fromDate,
      if (toDate != null) 'to_date': toDate,
      'vehicle': vehicle.toJson(),
      'km_ridden': kmRidden,
      'litres': litres,
      'fuel_cost': MoneyFormatter.paiseToApiString(fuelCostPaise),
      if (petrolBoughtPaise != null) 'petrol_bought': MoneyFormatter.paiseToApiString(petrolBoughtPaise!),
      if (fuelLogCostPaise != null) 'fuel_log_cost': MoneyFormatter.paiseToApiString(fuelLogCostPaise!),
      if (fuelUsedLitres != null) 'fuel_used_litres': fuelUsedLitres,
      if (fuelUsedCostPaise != null) 'fuel_used_cost': MoneyFormatter.paiseToApiString(fuelUsedCostPaise!),
      if (fuelConfidence != null) 'fuel_confidence': fuelConfidence,
      'fills_count': fillsCount,
      if (averageMileage != null) 'average_mileage': averageMileage,
      if (averagePricePerLitrePaise != null) 'average_price_per_litre': MoneyFormatter.paiseToApiString(averagePricePerLitrePaise!),
      if (fuelCostPerKmPaise != null) 'fuel_cost_per_km': MoneyFormatter.paiseToApiString(fuelCostPerKmPaise!),
      if (fuelPercentOfIncome != null) 'fuel_percent_of_income': fuelPercentOfIncome,
      if (earningsPerKmPaise != null) 'earnings_per_km': MoneyFormatter.paiseToApiString(earningsPerKmPaise!),
      if (incomeAfterFuelPaise != null) 'income_after_fuel': MoneyFormatter.paiseToApiString(incomeAfterFuelPaise!),
      if (netAfterFuelPaise != null) 'net_after_fuel': MoneyFormatter.paiseToApiString(netAfterFuelPaise!),
      if (kmCoverageDays != null) 'km_coverage_days': kmCoverageDays,
      if (totalLoggedDays != null) 'total_logged_days': totalLoggedDays,
      if (unlinkedPetrolCount != null) 'unlinked_petrol_count': unlinkedPetrolCount,
      if (unlinkedPetrolAmountPaise != null) 'unlinked_petrol_amount': MoneyFormatter.paiseToApiString(unlinkedPetrolAmountPaise!),
      if (fullFillsCount != null) 'full_fills_count': fullFillsCount,
      if (calibrationStatus != null) 'calibration_status': calibrationStatus,
      if (needsCalibrationNudge != null) 'needs_calibration_nudge': needsCalibrationNudge,
      if (lifetimeAvgMileage != null) 'lifetime_avg_mileage': lifetimeAvgMileage,
      if (last5AvgMileage != null) 'last_5_avg_mileage': last5AvgMileage,
      if (bestMileage != null) 'best_mileage': bestMileage,
      if (worstMileage != null) 'worst_mileage': worstMileage,
      if (lastFillMileage != null) 'last_fill_mileage': lastFillMileage,
      if (lastFillVsAvgDelta != null) 'last_fill_vs_avg_delta': lastFillVsAvgDelta,
      if (lastRatePerLitrePaise != null) 'last_rate_per_litre': MoneyFormatter.paiseToApiString(lastRatePerLitrePaise!),
      if (lastIsFullTank != null) 'last_is_full_tank': lastIsFullTank,
      if (lastOdometerKm != null) 'last_odometer_km': lastOdometerKm,
      if (kmSinceLastFill != null) 'km_since_last_fill': kmSinceLastFill,
      if (validSegmentsCount != null) 'valid_segments_count': validSegmentsCount,
      if (totalFillsCount != null) 'total_fills_count': totalFillsCount,
      if (insights != null) 'insights': insights!.map((e) => e.toJson()).toList(),
    };
  }
}

class HomeMoneyOut {
  final String period;
  final String metric;
  final String fromDate;
  final String toDate;
  final String prevFromDate;
  final String prevToDate;
  final int headlineAmountPaise;
  final int earnedPaise;
  final int spentPaise;
  final int netProfitPaise;
  final String keepPercent;
  final int previousHeadlineAmountPaise;
  final String? changePercent;
  final int dailyGoalPaise;
  final int goalTargetForPeriodPaise;
  final String goalProgressPercent;
  final bool goalReached;
  final int daysElapsed;
  final int totalDaysInPeriod;
  final int ordersCount;
  final String hoursWorked;
  final int? perOrderPaise;
  final String? dayKm;
  final int? earningsPerKmPaise;
  final int? kmCoverageDays;
  final int? totalLoggedDays;
  final String? todayDutyState;
  final String? todayTallyStatus;
  final String? todayTallyLabel;
  final String? todayTallyNote;
  final String? todayEarningsSource;
  final int? todayOrdersCount;
  final String? todayHoursWorked;
  final String? todayDayKm;
  final String? todayOrderKm;
  final int? todayPerOrderPaise;
  final String? mondayRecap;
  final int? dueSoonTargetsCount;
  final DashboardFuelSummary? fuel;
  final List<SmartInsightOut>? insights;
  final List<DashboardTargetSummary>? topTargets;
  final List<SpendOut>? recentSpends;

  const HomeMoneyOut({
    required this.period,
    required this.metric,
    required this.fromDate,
    required this.toDate,
    required this.prevFromDate,
    required this.prevToDate,
    required this.headlineAmountPaise,
    required this.earnedPaise,
    required this.spentPaise,
    required this.netProfitPaise,
    required this.keepPercent,
    required this.previousHeadlineAmountPaise,
    this.changePercent,
    required this.dailyGoalPaise,
    required this.goalTargetForPeriodPaise,
    required this.goalProgressPercent,
    required this.goalReached,
    required this.daysElapsed,
    required this.totalDaysInPeriod,
    required this.ordersCount,
    required this.hoursWorked,
    this.perOrderPaise,
    this.dayKm,
    this.earningsPerKmPaise,
    this.kmCoverageDays,
    this.totalLoggedDays,
    this.todayDutyState,
    this.todayTallyStatus,
    this.todayTallyLabel,
    this.todayTallyNote,
    this.todayEarningsSource,
    this.todayOrdersCount,
    this.todayHoursWorked,
    this.todayDayKm,
    this.todayOrderKm,
    this.todayPerOrderPaise,
    this.mondayRecap,
    this.dueSoonTargetsCount,
    this.fuel,
    this.insights,
    this.topTargets,
    this.recentSpends,
  });

  factory HomeMoneyOut.fromJson(Map<String, dynamic> json) {
    return HomeMoneyOut(
      period: (json['period'] ?? '').toString(),
      metric: (json['metric'] ?? '').toString(),
      fromDate: (json['from_date'] ?? '').toString(),
      toDate: (json['to_date'] ?? '').toString(),
      prevFromDate: (json['prev_from_date'] ?? '').toString(),
      prevToDate: (json['prev_to_date'] ?? '').toString(),
      headlineAmountPaise: MoneyFormatter.parsePaise(json['headline_amount']),
      earnedPaise: MoneyFormatter.parsePaise(json['earned']),
      spentPaise: MoneyFormatter.parsePaise(json['spent']),
      netProfitPaise: MoneyFormatter.parsePaise(json['net_profit']),
      keepPercent: (json['keep_percent'] ?? '').toString(),
      previousHeadlineAmountPaise: MoneyFormatter.parsePaise(json['previous_headline_amount']),
      changePercent: json['change_percent']?.toString(),
      dailyGoalPaise: MoneyFormatter.parsePaise(json['daily_goal']),
      goalTargetForPeriodPaise: MoneyFormatter.parsePaise(json['goal_target_for_period']),
      goalProgressPercent: (json['goal_progress_percent'] ?? '').toString(),
      goalReached: json['goal_reached'] as bool,
      daysElapsed: (json['days_elapsed'] as num).toInt(),
      totalDaysInPeriod: (json['total_days_in_period'] as num).toInt(),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursWorked: (json['hours_worked'] ?? '').toString(),
      perOrderPaise: json['per_order'] == null ? null : MoneyFormatter.parsePaise(json['per_order']),
      dayKm: json['day_km']?.toString(),
      earningsPerKmPaise: json['earnings_per_km'] == null ? null : MoneyFormatter.parsePaise(json['earnings_per_km']),
      kmCoverageDays: json['km_coverage_days'] as int?,
      totalLoggedDays: json['total_logged_days'] as int?,
      todayDutyState: json['today_duty_state']?.toString(),
      todayTallyStatus: json['today_tally_status']?.toString(),
      todayTallyLabel: json['today_tally_label']?.toString(),
      todayTallyNote: json['today_tally_note']?.toString(),
      todayEarningsSource: json['today_earnings_source']?.toString(),
      todayOrdersCount: json['today_orders_count'] as int?,
      todayHoursWorked: json['today_hours_worked']?.toString(),
      todayDayKm: json['today_day_km']?.toString(),
      todayOrderKm: json['today_order_km']?.toString(),
      todayPerOrderPaise: json['today_per_order'] == null ? null : MoneyFormatter.parsePaise(json['today_per_order']),
      mondayRecap: json['monday_recap']?.toString(),
      dueSoonTargetsCount: json['due_soon_targets_count'] as int?,
      fuel: json['fuel'] == null ? null : DashboardFuelSummary.fromJson(json['fuel'] as Map<String, dynamic>),
      insights: json['insights'] == null ? null : (json['insights'] as List<dynamic>).map((e) => SmartInsightOut.fromJson(e as Map<String, dynamic>)).toList(),
      topTargets: json['top_targets'] == null ? null : (json['top_targets'] as List<dynamic>).map((e) => DashboardTargetSummary.fromJson(e as Map<String, dynamic>)).toList(),
      recentSpends: json['recent_spends'] == null ? null : (json['recent_spends'] as List<dynamic>).map((e) => SpendOut.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'period': period,
      'metric': metric,
      'from_date': fromDate,
      'to_date': toDate,
      'prev_from_date': prevFromDate,
      'prev_to_date': prevToDate,
      'headline_amount': MoneyFormatter.paiseToApiString(headlineAmountPaise),
      'earned': MoneyFormatter.paiseToApiString(earnedPaise),
      'spent': MoneyFormatter.paiseToApiString(spentPaise),
      'net_profit': MoneyFormatter.paiseToApiString(netProfitPaise),
      'keep_percent': keepPercent,
      'previous_headline_amount': MoneyFormatter.paiseToApiString(previousHeadlineAmountPaise),
      if (changePercent != null) 'change_percent': changePercent,
      'daily_goal': MoneyFormatter.paiseToApiString(dailyGoalPaise),
      'goal_target_for_period': MoneyFormatter.paiseToApiString(goalTargetForPeriodPaise),
      'goal_progress_percent': goalProgressPercent,
      'goal_reached': goalReached,
      'days_elapsed': daysElapsed,
      'total_days_in_period': totalDaysInPeriod,
      'orders_count': ordersCount,
      'hours_worked': hoursWorked,
      if (perOrderPaise != null) 'per_order': MoneyFormatter.paiseToApiString(perOrderPaise!),
      if (dayKm != null) 'day_km': dayKm,
      if (earningsPerKmPaise != null) 'earnings_per_km': MoneyFormatter.paiseToApiString(earningsPerKmPaise!),
      if (kmCoverageDays != null) 'km_coverage_days': kmCoverageDays,
      if (totalLoggedDays != null) 'total_logged_days': totalLoggedDays,
      if (todayDutyState != null) 'today_duty_state': todayDutyState,
      if (todayTallyStatus != null) 'today_tally_status': todayTallyStatus,
      if (todayTallyLabel != null) 'today_tally_label': todayTallyLabel,
      if (todayTallyNote != null) 'today_tally_note': todayTallyNote,
      if (todayEarningsSource != null) 'today_earnings_source': todayEarningsSource,
      if (todayOrdersCount != null) 'today_orders_count': todayOrdersCount,
      if (todayHoursWorked != null) 'today_hours_worked': todayHoursWorked,
      if (todayDayKm != null) 'today_day_km': todayDayKm,
      if (todayOrderKm != null) 'today_order_km': todayOrderKm,
      if (todayPerOrderPaise != null) 'today_per_order': MoneyFormatter.paiseToApiString(todayPerOrderPaise!),
      if (mondayRecap != null) 'monday_recap': mondayRecap,
      if (dueSoonTargetsCount != null) 'due_soon_targets_count': dueSoonTargetsCount,
      if (fuel != null) 'fuel': fuel!.toJson(),
      if (insights != null) 'insights': insights!.map((e) => e.toJson()).toList(),
      if (topTargets != null) 'top_targets': topTargets!.map((e) => e.toJson()).toList(),
      if (recentSpends != null) 'recent_spends': recentSpends!.map((e) => e.toJson()).toList(),
    };
  }
}

class HourlyEarningSlotOut {
  final int hour;
  final String label;
  final int earningsPaise;
  final int ordersCount;
  final int? hoursLogged;

  const HourlyEarningSlotOut({
    required this.hour,
    required this.label,
    required this.earningsPaise,
    required this.ordersCount,
    this.hoursLogged,
  });

  factory HourlyEarningSlotOut.fromJson(Map<String, dynamic> json) {
    return HourlyEarningSlotOut(
      hour: (json['hour'] as num).toInt(),
      label: (json['label'] ?? '').toString(),
      earningsPaise: MoneyFormatter.parsePaise(json['earnings']),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursLogged: json['hours_logged'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'hour': hour,
      'label': label,
      'earnings': MoneyFormatter.paiseToApiString(earningsPaise),
      'orders_count': ordersCount,
      if (hoursLogged != null) 'hours_logged': hoursLogged,
    };
  }
}

class IncomeAnalysisOut {
  final String period;
  final String fromDate;
  final String toDate;
  final int totalIncomePaise;
  final List<DailyIncomePoint> dailySeries;
  final IncomeSplitPercentages splitPercentages;
  final BestWeekdayOut? bestWeekday;
  final int? perOrderPaise;
  final int? perHourPaise;
  final int previousIncomeTotalPaise;
  final String? changePercent;
  final String? orderKm;
  final String? dayKm;
  final String? deadKm;
  final String? productiveKmPercent;
  final int? payPerOrderKmPaise;
  final int? earningsPerKmPaise;
  final int? kmCoverageDays;
  final int? totalLoggedDays;
  final HourlyEarningSlotOut? bestTimeSlot;
  final List<HourlyEarningSlotOut>? hourlySlots;
  final List<OrderMixItemOut>? orderMix;
  final String? orderMixInsight;

  const IncomeAnalysisOut({
    required this.period,
    required this.fromDate,
    required this.toDate,
    required this.totalIncomePaise,
    required this.dailySeries,
    required this.splitPercentages,
    this.bestWeekday,
    this.perOrderPaise,
    this.perHourPaise,
    required this.previousIncomeTotalPaise,
    this.changePercent,
    this.orderKm,
    this.dayKm,
    this.deadKm,
    this.productiveKmPercent,
    this.payPerOrderKmPaise,
    this.earningsPerKmPaise,
    this.kmCoverageDays,
    this.totalLoggedDays,
    this.bestTimeSlot,
    this.hourlySlots,
    this.orderMix,
    this.orderMixInsight,
  });

  factory IncomeAnalysisOut.fromJson(Map<String, dynamic> json) {
    return IncomeAnalysisOut(
      period: (json['period'] ?? '').toString(),
      fromDate: (json['from_date'] ?? '').toString(),
      toDate: (json['to_date'] ?? '').toString(),
      totalIncomePaise: MoneyFormatter.parsePaise(json['total_income']),
      dailySeries: json['daily_series'] == null ? const [] : (json['daily_series'] as List<dynamic>).map((e) => DailyIncomePoint.fromJson(e as Map<String, dynamic>)).toList(),
      splitPercentages: IncomeSplitPercentages.fromJson(json['split_percentages'] as Map<String, dynamic>),
      bestWeekday: json['best_weekday'] == null ? null : BestWeekdayOut.fromJson(json['best_weekday'] as Map<String, dynamic>),
      perOrderPaise: json['per_order'] == null ? null : MoneyFormatter.parsePaise(json['per_order']),
      perHourPaise: json['per_hour'] == null ? null : MoneyFormatter.parsePaise(json['per_hour']),
      previousIncomeTotalPaise: MoneyFormatter.parsePaise(json['previous_income_total']),
      changePercent: json['change_percent']?.toString(),
      orderKm: json['order_km']?.toString(),
      dayKm: json['day_km']?.toString(),
      deadKm: json['dead_km']?.toString(),
      productiveKmPercent: json['productive_km_percent']?.toString(),
      payPerOrderKmPaise: json['pay_per_order_km'] == null ? null : MoneyFormatter.parsePaise(json['pay_per_order_km']),
      earningsPerKmPaise: json['earnings_per_km'] == null ? null : MoneyFormatter.parsePaise(json['earnings_per_km']),
      kmCoverageDays: json['km_coverage_days'] as int?,
      totalLoggedDays: json['total_logged_days'] as int?,
      bestTimeSlot: json['best_time_slot'] == null ? null : HourlyEarningSlotOut.fromJson(json['best_time_slot'] as Map<String, dynamic>),
      hourlySlots: json['hourly_slots'] == null ? null : (json['hourly_slots'] as List<dynamic>).map((e) => HourlyEarningSlotOut.fromJson(e as Map<String, dynamic>)).toList(),
      orderMix: json['order_mix'] == null ? null : (json['order_mix'] as List<dynamic>).map((e) => OrderMixItemOut.fromJson(e as Map<String, dynamic>)).toList(),
      orderMixInsight: json['order_mix_insight']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'period': period,
      'from_date': fromDate,
      'to_date': toDate,
      'total_income': MoneyFormatter.paiseToApiString(totalIncomePaise),
      'daily_series': dailySeries.map((e) => e.toJson()).toList(),
      'split_percentages': splitPercentages.toJson(),
      if (bestWeekday != null) 'best_weekday': bestWeekday!.toJson(),
      if (perOrderPaise != null) 'per_order': MoneyFormatter.paiseToApiString(perOrderPaise!),
      if (perHourPaise != null) 'per_hour': MoneyFormatter.paiseToApiString(perHourPaise!),
      'previous_income_total': MoneyFormatter.paiseToApiString(previousIncomeTotalPaise),
      if (changePercent != null) 'change_percent': changePercent,
      if (orderKm != null) 'order_km': orderKm,
      if (dayKm != null) 'day_km': dayKm,
      if (deadKm != null) 'dead_km': deadKm,
      if (productiveKmPercent != null) 'productive_km_percent': productiveKmPercent,
      if (payPerOrderKmPaise != null) 'pay_per_order_km': MoneyFormatter.paiseToApiString(payPerOrderKmPaise!),
      if (earningsPerKmPaise != null) 'earnings_per_km': MoneyFormatter.paiseToApiString(earningsPerKmPaise!),
      if (kmCoverageDays != null) 'km_coverage_days': kmCoverageDays,
      if (totalLoggedDays != null) 'total_logged_days': totalLoggedDays,
      if (bestTimeSlot != null) 'best_time_slot': bestTimeSlot!.toJson(),
      if (hourlySlots != null) 'hourly_slots': hourlySlots!.map((e) => e.toJson()).toList(),
      if (orderMix != null) 'order_mix': orderMix!.map((e) => e.toJson()).toList(),
      if (orderMixInsight != null) 'order_mix_insight': orderMixInsight,
    };
  }
}

class IncomeCreate {
  final String? entryDate;
  final int? orderEarningsPaise;
  final int? incentivePaise;
  final int? tipsPaise;
  final int? ordersCount;
  final String? hoursWorked;
  final String? odometerStartKm;
  final String? odometerEndKm;
  final String? dutyStartedAt;
  final String? dutyEndedAt;
  final String? note;
  final String? clientId;

  const IncomeCreate({
    this.entryDate,
    this.orderEarningsPaise,
    this.incentivePaise,
    this.tipsPaise,
    this.ordersCount,
    this.hoursWorked,
    this.odometerStartKm,
    this.odometerEndKm,
    this.dutyStartedAt,
    this.dutyEndedAt,
    this.note,
    this.clientId,
  });

  factory IncomeCreate.fromJson(Map<String, dynamic> json) {
    return IncomeCreate(
      entryDate: json['entry_date']?.toString(),
      orderEarningsPaise: json['order_earnings'] == null ? null : MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: json['incentive'] == null ? null : MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: json['tips'] == null ? null : MoneyFormatter.parsePaise(json['tips']),
      ordersCount: json['orders_count'] as int?,
      hoursWorked: json['hours_worked']?.toString(),
      odometerStartKm: json['odometer_start_km']?.toString(),
      odometerEndKm: json['odometer_end_km']?.toString(),
      dutyStartedAt: json['duty_started_at']?.toString(),
      dutyEndedAt: json['duty_ended_at']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      if (orderEarningsPaise != null) 'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise!),
      if (incentivePaise != null) 'incentive': MoneyFormatter.paiseToApiString(incentivePaise!),
      if (tipsPaise != null) 'tips': MoneyFormatter.paiseToApiString(tipsPaise!),
      if (ordersCount != null) 'orders_count': ordersCount,
      if (hoursWorked != null) 'hours_worked': hoursWorked,
      if (odometerStartKm != null) 'odometer_start_km': odometerStartKm,
      if (odometerEndKm != null) 'odometer_end_km': odometerEndKm,
      if (dutyStartedAt != null) 'duty_started_at': dutyStartedAt,
      if (dutyEndedAt != null) 'duty_ended_at': dutyEndedAt,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class IncomeListOut {
  final List<IncomeOut> items;
  final int total;
  final int limit;
  final int offset;

  const IncomeListOut({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  factory IncomeListOut.fromJson(Map<String, dynamic> json) {
    return IncomeListOut(
      items: json['items'] == null ? const [] : (json['items'] as List<dynamic>).map((e) => IncomeOut.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toInt(),
      limit: (json['limit'] as num).toInt(),
      offset: (json['offset'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((e) => e.toJson()).toList(),
      'total': total,
      'limit': limit,
      'offset': offset,
    };
  }
}

class IncomeOut {
  final String id;
  final String entryDate;
  final int orderEarningsPaise;
  final int incentivePaise;
  final int tipsPaise;
  final int totalPaise;
  final int ordersCount;
  final String hoursWorked;
  final String? odometerStartKm;
  final String? odometerEndKm;
  final String? dutyStartedAt;
  final String? dutyEndedAt;
  final String? note;
  final String? clientId;
  final String createdAt;
  final String updatedAt;

  const IncomeOut({
    required this.id,
    required this.entryDate,
    required this.orderEarningsPaise,
    required this.incentivePaise,
    required this.tipsPaise,
    required this.totalPaise,
    required this.ordersCount,
    required this.hoursWorked,
    this.odometerStartKm,
    this.odometerEndKm,
    this.dutyStartedAt,
    this.dutyEndedAt,
    this.note,
    this.clientId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory IncomeOut.fromJson(Map<String, dynamic> json) {
    return IncomeOut(
      id: (json['id'] ?? '').toString(),
      entryDate: (json['entry_date'] ?? '').toString(),
      orderEarningsPaise: MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: MoneyFormatter.parsePaise(json['tips']),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursWorked: (json['hours_worked'] ?? '').toString(),
      odometerStartKm: json['odometer_start_km']?.toString(),
      odometerEndKm: json['odometer_end_km']?.toString(),
      dutyStartedAt: json['duty_started_at']?.toString(),
      dutyEndedAt: json['duty_ended_at']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'entry_date': entryDate,
      'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise),
      'incentive': MoneyFormatter.paiseToApiString(incentivePaise),
      'tips': MoneyFormatter.paiseToApiString(tipsPaise),
      'total': MoneyFormatter.paiseToApiString(totalPaise),
      'orders_count': ordersCount,
      'hours_worked': hoursWorked,
      if (odometerStartKm != null) 'odometer_start_km': odometerStartKm,
      if (odometerEndKm != null) 'odometer_end_km': odometerEndKm,
      if (dutyStartedAt != null) 'duty_started_at': dutyStartedAt,
      if (dutyEndedAt != null) 'duty_ended_at': dutyEndedAt,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class IncomeSplitPercentages {
  final String orderEarnings;
  final String incentive;
  final String tips;

  const IncomeSplitPercentages({
    required this.orderEarnings,
    required this.incentive,
    required this.tips,
  });

  factory IncomeSplitPercentages.fromJson(Map<String, dynamic> json) {
    return IncomeSplitPercentages(
      orderEarnings: (json['order_earnings'] ?? '').toString(),
      incentive: (json['incentive'] ?? '').toString(),
      tips: (json['tips'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'order_earnings': orderEarnings,
      'incentive': incentive,
      'tips': tips,
    };
  }
}

class IncomeSplitTotals {
  final int orderEarningsPaise;
  final int incentivePaise;
  final int tipsPaise;
  final int totalPaise;

  const IncomeSplitTotals({
    required this.orderEarningsPaise,
    required this.incentivePaise,
    required this.tipsPaise,
    required this.totalPaise,
  });

  factory IncomeSplitTotals.fromJson(Map<String, dynamic> json) {
    return IncomeSplitTotals(
      orderEarningsPaise: MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: MoneyFormatter.parsePaise(json['tips']),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise),
      'incentive': MoneyFormatter.paiseToApiString(incentivePaise),
      'tips': MoneyFormatter.paiseToApiString(tipsPaise),
      'total': MoneyFormatter.paiseToApiString(totalPaise),
    };
  }
}

class IncomeUpdate {
  final String? entryDate;
  final int? orderEarningsPaise;
  final int? incentivePaise;
  final int? tipsPaise;
  final int? ordersCount;
  final String? hoursWorked;
  final String? odometerStartKm;
  final String? odometerEndKm;
  final String? dutyStartedAt;
  final String? dutyEndedAt;
  final String? note;

  const IncomeUpdate({
    this.entryDate,
    this.orderEarningsPaise,
    this.incentivePaise,
    this.tipsPaise,
    this.ordersCount,
    this.hoursWorked,
    this.odometerStartKm,
    this.odometerEndKm,
    this.dutyStartedAt,
    this.dutyEndedAt,
    this.note,
  });

  factory IncomeUpdate.fromJson(Map<String, dynamic> json) {
    return IncomeUpdate(
      entryDate: json['entry_date']?.toString(),
      orderEarningsPaise: json['order_earnings'] == null ? null : MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: json['incentive'] == null ? null : MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: json['tips'] == null ? null : MoneyFormatter.parsePaise(json['tips']),
      ordersCount: json['orders_count'] as int?,
      hoursWorked: json['hours_worked']?.toString(),
      odometerStartKm: json['odometer_start_km']?.toString(),
      odometerEndKm: json['odometer_end_km']?.toString(),
      dutyStartedAt: json['duty_started_at']?.toString(),
      dutyEndedAt: json['duty_ended_at']?.toString(),
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      if (orderEarningsPaise != null) 'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise!),
      if (incentivePaise != null) 'incentive': MoneyFormatter.paiseToApiString(incentivePaise!),
      if (tipsPaise != null) 'tips': MoneyFormatter.paiseToApiString(tipsPaise!),
      if (ordersCount != null) 'orders_count': ordersCount,
      if (hoursWorked != null) 'hours_worked': hoursWorked,
      if (odometerStartKm != null) 'odometer_start_km': odometerStartKm,
      if (odometerEndKm != null) 'odometer_end_km': odometerEndKm,
      if (dutyStartedAt != null) 'duty_started_at': dutyStartedAt,
      if (dutyEndedAt != null) 'duty_ended_at': dutyEndedAt,
      if (note != null) 'note': note,
    };
  }
}

class Last7DaysSummary {
  final String fromDate;
  final String toDate;
  final int incomePaise;
  final int spendPaise;
  final int savedPaise;

  const Last7DaysSummary({
    required this.fromDate,
    required this.toDate,
    required this.incomePaise,
    required this.spendPaise,
    required this.savedPaise,
  });

  factory Last7DaysSummary.fromJson(Map<String, dynamic> json) {
    return Last7DaysSummary(
      fromDate: (json['from_date'] ?? '').toString(),
      toDate: (json['to_date'] ?? '').toString(),
      incomePaise: MoneyFormatter.parsePaise(json['income']),
      spendPaise: MoneyFormatter.parsePaise(json['spend']),
      savedPaise: MoneyFormatter.parsePaise(json['saved']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'from_date': fromDate,
      'to_date': toDate,
      'income': MoneyFormatter.paiseToApiString(incomePaise),
      'spend': MoneyFormatter.paiseToApiString(spendPaise),
      'saved': MoneyFormatter.paiseToApiString(savedPaise),
    };
  }
}

class LoginRequest {
  final String phone;
  final String password;

  const LoginRequest({
    required this.phone,
    required this.password,
  });

  factory LoginRequest.fromJson(Map<String, dynamic> json) {
    return LoginRequest(
      phone: (json['phone'] ?? '').toString(),
      password: (json['password'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'phone': phone,
      'password': password,
    };
  }
}

class MessageResponse {
  final String detail;

  const MessageResponse({
    required this.detail,
  });

  factory MessageResponse.fromJson(Map<String, dynamic> json) {
    return MessageResponse(
      detail: (json['detail'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'detail': detail,
    };
  }
}

class OdometerReadingCreate {
  final String? vehicleId;
  final String? readingDate;
  final String odometerKm;
  final String? clientId;

  const OdometerReadingCreate({
    this.vehicleId,
    this.readingDate,
    required this.odometerKm,
    this.clientId,
  });

  factory OdometerReadingCreate.fromJson(Map<String, dynamic> json) {
    return OdometerReadingCreate(
      vehicleId: json['vehicle_id']?.toString(),
      readingDate: json['reading_date']?.toString(),
      odometerKm: (json['odometer_km'] ?? '').toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (readingDate != null) 'reading_date': readingDate,
      'odometer_km': odometerKm,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class OdometerReadingOut {
  final String id;
  final String vehicleId;
  final String readingDate;
  final String odometerKm;
  final String? clientId;
  final String createdAt;
  final String updatedAt;

  const OdometerReadingOut({
    required this.id,
    required this.vehicleId,
    required this.readingDate,
    required this.odometerKm,
    this.clientId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory OdometerReadingOut.fromJson(Map<String, dynamic> json) {
    return OdometerReadingOut(
      id: (json['id'] ?? '').toString(),
      vehicleId: (json['vehicle_id'] ?? '').toString(),
      readingDate: (json['reading_date'] ?? '').toString(),
      odometerKm: (json['odometer_km'] ?? '').toString(),
      clientId: json['client_id']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'vehicle_id': vehicleId,
      'reading_date': readingDate,
      'odometer_km': odometerKm,
      if (clientId != null) 'client_id': clientId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class OrderCreate {
  final String? orderDate;
  final String? orderedAt;
  final int payoutPaise;
  final int? tipPaise;
  final String? pickupKm;
  final String? dropKm;
  final int? orderCount;
  final String? kind;
  final String? kmMode;
  final String? restaurant;
  final String? note;
  final String? clientId;

  const OrderCreate({
    this.orderDate,
    this.orderedAt,
    required this.payoutPaise,
    this.tipPaise,
    this.pickupKm,
    this.dropKm,
    this.orderCount,
    this.kind,
    this.kmMode,
    this.restaurant,
    this.note,
    this.clientId,
  });

  factory OrderCreate.fromJson(Map<String, dynamic> json) {
    return OrderCreate(
      orderDate: json['order_date']?.toString(),
      orderedAt: json['ordered_at']?.toString(),
      payoutPaise: MoneyFormatter.parsePaise(json['payout']),
      tipPaise: json['tip'] == null ? null : MoneyFormatter.parsePaise(json['tip']),
      pickupKm: json['pickup_km']?.toString(),
      dropKm: json['drop_km']?.toString(),
      orderCount: json['order_count'] as int?,
      kind: json['kind']?.toString(),
      kmMode: json['km_mode']?.toString(),
      restaurant: json['restaurant']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (orderDate != null) 'order_date': orderDate,
      if (orderedAt != null) 'ordered_at': orderedAt,
      'payout': MoneyFormatter.paiseToApiString(payoutPaise),
      if (tipPaise != null) 'tip': MoneyFormatter.paiseToApiString(tipPaise!),
      if (pickupKm != null) 'pickup_km': pickupKm,
      if (dropKm != null) 'drop_km': dropKm,
      if (orderCount != null) 'order_count': orderCount,
      if (kind != null) 'kind': kind,
      if (kmMode != null) 'km_mode': kmMode,
      if (restaurant != null) 'restaurant': restaurant,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class OrderListOut {
  final List<OrderOut> items;
  final int total;
  final int limit;
  final int offset;
  final int? runningPayoutPaise;
  final int? runningTipPaise;
  final int? runningTotalPaise;
  final int? runningOrdersCount;
  final String? runningOrderKm;

  const OrderListOut({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
    this.runningPayoutPaise,
    this.runningTipPaise,
    this.runningTotalPaise,
    this.runningOrdersCount,
    this.runningOrderKm,
  });

  factory OrderListOut.fromJson(Map<String, dynamic> json) {
    return OrderListOut(
      items: json['items'] == null ? const [] : (json['items'] as List<dynamic>).map((e) => OrderOut.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toInt(),
      limit: (json['limit'] as num).toInt(),
      offset: (json['offset'] as num).toInt(),
      runningPayoutPaise: json['running_payout'] == null ? null : MoneyFormatter.parsePaise(json['running_payout']),
      runningTipPaise: json['running_tip'] == null ? null : MoneyFormatter.parsePaise(json['running_tip']),
      runningTotalPaise: json['running_total'] == null ? null : MoneyFormatter.parsePaise(json['running_total']),
      runningOrdersCount: json['running_orders_count'] as int?,
      runningOrderKm: json['running_order_km']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((e) => e.toJson()).toList(),
      'total': total,
      'limit': limit,
      'offset': offset,
      if (runningPayoutPaise != null) 'running_payout': MoneyFormatter.paiseToApiString(runningPayoutPaise!),
      if (runningTipPaise != null) 'running_tip': MoneyFormatter.paiseToApiString(runningTipPaise!),
      if (runningTotalPaise != null) 'running_total': MoneyFormatter.paiseToApiString(runningTotalPaise!),
      if (runningOrdersCount != null) 'running_orders_count': runningOrdersCount,
      if (runningOrderKm != null) 'running_order_km': runningOrderKm,
    };
  }
}

class OrderMixItemOut {
  final int orderCount;
  final String label;
  final int tripsCount;
  final int ordersCount;
  final String sharePercent;
  final int totalPayoutPaise;
  final int avgPayoutPerTripPaise;
  final int avgPayoutPerOrderPaise;
  final int? avgPayPerKmPaise;

  const OrderMixItemOut({
    required this.orderCount,
    required this.label,
    required this.tripsCount,
    required this.ordersCount,
    required this.sharePercent,
    required this.totalPayoutPaise,
    required this.avgPayoutPerTripPaise,
    required this.avgPayoutPerOrderPaise,
    this.avgPayPerKmPaise,
  });

  factory OrderMixItemOut.fromJson(Map<String, dynamic> json) {
    return OrderMixItemOut(
      orderCount: (json['order_count'] as num).toInt(),
      label: (json['label'] ?? '').toString(),
      tripsCount: (json['trips_count'] as num).toInt(),
      ordersCount: (json['orders_count'] as num).toInt(),
      sharePercent: (json['share_percent'] ?? '').toString(),
      totalPayoutPaise: MoneyFormatter.parsePaise(json['total_payout']),
      avgPayoutPerTripPaise: MoneyFormatter.parsePaise(json['avg_payout_per_trip']),
      avgPayoutPerOrderPaise: MoneyFormatter.parsePaise(json['avg_payout_per_order']),
      avgPayPerKmPaise: json['avg_pay_per_km'] == null ? null : MoneyFormatter.parsePaise(json['avg_pay_per_km']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'order_count': orderCount,
      'label': label,
      'trips_count': tripsCount,
      'orders_count': ordersCount,
      'share_percent': sharePercent,
      'total_payout': MoneyFormatter.paiseToApiString(totalPayoutPaise),
      'avg_payout_per_trip': MoneyFormatter.paiseToApiString(avgPayoutPerTripPaise),
      'avg_payout_per_order': MoneyFormatter.paiseToApiString(avgPayoutPerOrderPaise),
      if (avgPayPerKmPaise != null) 'avg_pay_per_km': MoneyFormatter.paiseToApiString(avgPayPerKmPaise!),
    };
  }
}

class OrderOut {
  final String id;
  final String orderDate;
  final String orderedAt;
  final int payoutPaise;
  final int tipPaise;
  final int totalPaise;
  final String pickupKm;
  final String dropKm;
  final String orderKm;
  final int orderCount;
  final String kind;
  final String? kmMode;
  final String? restaurant;
  final String? note;
  final String? clientId;
  final int? perOrderPaise;
  final int? payPerKmPaise;
  final bool? isLowPay;
  final String createdAt;
  final String updatedAt;

  const OrderOut({
    required this.id,
    required this.orderDate,
    required this.orderedAt,
    required this.payoutPaise,
    required this.tipPaise,
    required this.totalPaise,
    required this.pickupKm,
    required this.dropKm,
    required this.orderKm,
    required this.orderCount,
    required this.kind,
    this.kmMode,
    this.restaurant,
    this.note,
    this.clientId,
    this.perOrderPaise,
    this.payPerKmPaise,
    this.isLowPay,
    required this.createdAt,
    required this.updatedAt,
  });

  factory OrderOut.fromJson(Map<String, dynamic> json) {
    return OrderOut(
      id: (json['id'] ?? '').toString(),
      orderDate: (json['order_date'] ?? '').toString(),
      orderedAt: (json['ordered_at'] ?? '').toString(),
      payoutPaise: MoneyFormatter.parsePaise(json['payout']),
      tipPaise: MoneyFormatter.parsePaise(json['tip']),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
      pickupKm: (json['pickup_km'] ?? '').toString(),
      dropKm: (json['drop_km'] ?? '').toString(),
      orderKm: (json['order_km'] ?? '').toString(),
      orderCount: (json['order_count'] as num).toInt(),
      kind: (json['kind'] ?? '').toString(),
      kmMode: json['km_mode']?.toString(),
      restaurant: json['restaurant']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
      perOrderPaise: json['per_order'] == null ? null : MoneyFormatter.parsePaise(json['per_order']),
      payPerKmPaise: json['pay_per_km'] == null ? null : MoneyFormatter.parsePaise(json['pay_per_km']),
      isLowPay: json['is_low_pay'] as bool?,
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'order_date': orderDate,
      'ordered_at': orderedAt,
      'payout': MoneyFormatter.paiseToApiString(payoutPaise),
      'tip': MoneyFormatter.paiseToApiString(tipPaise),
      'total': MoneyFormatter.paiseToApiString(totalPaise),
      'pickup_km': pickupKm,
      'drop_km': dropKm,
      'order_km': orderKm,
      'order_count': orderCount,
      'kind': kind,
      if (kmMode != null) 'km_mode': kmMode,
      if (restaurant != null) 'restaurant': restaurant,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
      if (perOrderPaise != null) 'per_order': MoneyFormatter.paiseToApiString(perOrderPaise!),
      if (payPerKmPaise != null) 'pay_per_km': MoneyFormatter.paiseToApiString(payPerKmPaise!),
      if (isLowPay != null) 'is_low_pay': isLowPay,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class OrderUpdate {
  final String? orderDate;
  final String? orderedAt;
  final int? payoutPaise;
  final int? tipPaise;
  final String? pickupKm;
  final String? dropKm;
  final int? orderCount;
  final String? kind;
  final String? kmMode;
  final String? restaurant;
  final String? note;

  const OrderUpdate({
    this.orderDate,
    this.orderedAt,
    this.payoutPaise,
    this.tipPaise,
    this.pickupKm,
    this.dropKm,
    this.orderCount,
    this.kind,
    this.kmMode,
    this.restaurant,
    this.note,
  });

  factory OrderUpdate.fromJson(Map<String, dynamic> json) {
    return OrderUpdate(
      orderDate: json['order_date']?.toString(),
      orderedAt: json['ordered_at']?.toString(),
      payoutPaise: json['payout'] == null ? null : MoneyFormatter.parsePaise(json['payout']),
      tipPaise: json['tip'] == null ? null : MoneyFormatter.parsePaise(json['tip']),
      pickupKm: json['pickup_km']?.toString(),
      dropKm: json['drop_km']?.toString(),
      orderCount: json['order_count'] as int?,
      kind: json['kind']?.toString(),
      kmMode: json['km_mode']?.toString(),
      restaurant: json['restaurant']?.toString(),
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (orderDate != null) 'order_date': orderDate,
      if (orderedAt != null) 'ordered_at': orderedAt,
      if (payoutPaise != null) 'payout': MoneyFormatter.paiseToApiString(payoutPaise!),
      if (tipPaise != null) 'tip': MoneyFormatter.paiseToApiString(tipPaise!),
      if (pickupKm != null) 'pickup_km': pickupKm,
      if (dropKm != null) 'drop_km': dropKm,
      if (orderCount != null) 'order_count': orderCount,
      if (kind != null) 'kind': kind,
      if (kmMode != null) 'km_mode': kmMode,
      if (restaurant != null) 'restaurant': restaurant,
      if (note != null) 'note': note,
    };
  }
}

class PeriodChangeOut {
  final String? incomePercent;
  final String? spendPercent;
  final String? netPercent;

  const PeriodChangeOut({
    this.incomePercent,
    this.spendPercent,
    this.netPercent,
  });

  factory PeriodChangeOut.fromJson(Map<String, dynamic> json) {
    return PeriodChangeOut(
      incomePercent: json['income_percent']?.toString(),
      spendPercent: json['spend_percent']?.toString(),
      netPercent: json['net_percent']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (incomePercent != null) 'income_percent': incomePercent,
      if (spendPercent != null) 'spend_percent': spendPercent,
      if (netPercent != null) 'net_percent': netPercent,
    };
  }
}

class QuickAddCreate {
  final String label;
  final int amountPaise;
  final String category;
  final String? categoryId;
  final int? sortOrder;

  const QuickAddCreate({
    required this.label,
    required this.amountPaise,
    required this.category,
    this.categoryId,
    this.sortOrder,
  });

  factory QuickAddCreate.fromJson(Map<String, dynamic> json) {
    return QuickAddCreate(
      label: (json['label'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      sortOrder: json['sort_order'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'label': label,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (sortOrder != null) 'sort_order': sortOrder,
    };
  }
}

class QuickAddOut {
  final String id;
  final String label;
  final int amountPaise;
  final String category;
  final String? categoryId;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;

  const QuickAddOut({
    required this.id,
    required this.label,
    required this.amountPaise,
    required this.category,
    this.categoryId,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  factory QuickAddOut.fromJson(Map<String, dynamic> json) {
    return QuickAddOut(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      sortOrder: (json['sort_order'] as num).toInt(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'label': label,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (categoryId != null) 'category_id': categoryId,
      'sort_order': sortOrder,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class QuickAddUpdate {
  final String? label;
  final int? amountPaise;
  final String? category;
  final String? categoryId;
  final int? sortOrder;

  const QuickAddUpdate({
    this.label,
    this.amountPaise,
    this.category,
    this.categoryId,
    this.sortOrder,
  });

  factory QuickAddUpdate.fromJson(Map<String, dynamic> json) {
    return QuickAddUpdate(
      label: json['label']?.toString(),
      amountPaise: json['amount'] == null ? null : MoneyFormatter.parsePaise(json['amount']),
      category: json['category']?.toString(),
      categoryId: json['category_id']?.toString(),
      sortOrder: json['sort_order'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (label != null) 'label': label,
      if (amountPaise != null) 'amount': MoneyFormatter.paiseToApiString(amountPaise!),
      if (category != null) 'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (sortOrder != null) 'sort_order': sortOrder,
    };
  }
}

class RegisterRequest {
  final String name;
  final String phone;
  final String password;
  final String zomatoId;

  const RegisterRequest({
    required this.name,
    required this.phone,
    required this.password,
    required this.zomatoId,
  });

  factory RegisterRequest.fromJson(Map<String, dynamic> json) {
    return RegisterRequest(
      name: (json['name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      password: (json['password'] ?? '').toString(),
      zomatoId: (json['zomato_id'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'phone': phone,
      'password': password,
      'zomato_id': zomatoId,
    };
  }
}

class ReportFuelSummary {
  final String? kmRidden;
  final String? litres;
  final int? fuelCostPaise;
  final int? petrolBoughtPaise;
  final int? fuelLogCostPaise;
  final String? fuelUsedLitres;
  final int? fuelUsedCostPaise;
  final String? fuelConfidence;
  final String? averageMileage;
  final int? averagePricePerLitrePaise;
  final int? fuelCostPerKmPaise;
  final int? earningsPerKmPaise;
  final int? incomeAfterFuelPaise;
  final int? netAfterFuelPaise;
  final String? fuelPercentOfIncome;
  final int? kmCoverageDays;
  final int? totalLoggedDays;
  final int? unlinkedPetrolCount;
  final int? fullFillsCount;
  final String? calibrationStatus;

  const ReportFuelSummary({
    this.kmRidden,
    this.litres,
    this.fuelCostPaise,
    this.petrolBoughtPaise,
    this.fuelLogCostPaise,
    this.fuelUsedLitres,
    this.fuelUsedCostPaise,
    this.fuelConfidence,
    this.averageMileage,
    this.averagePricePerLitrePaise,
    this.fuelCostPerKmPaise,
    this.earningsPerKmPaise,
    this.incomeAfterFuelPaise,
    this.netAfterFuelPaise,
    this.fuelPercentOfIncome,
    this.kmCoverageDays,
    this.totalLoggedDays,
    this.unlinkedPetrolCount,
    this.fullFillsCount,
    this.calibrationStatus,
  });

  factory ReportFuelSummary.fromJson(Map<String, dynamic> json) {
    return ReportFuelSummary(
      kmRidden: json['km_ridden']?.toString(),
      litres: json['litres']?.toString(),
      fuelCostPaise: json['fuel_cost'] == null ? null : MoneyFormatter.parsePaise(json['fuel_cost']),
      petrolBoughtPaise: json['petrol_bought'] == null ? null : MoneyFormatter.parsePaise(json['petrol_bought']),
      fuelLogCostPaise: json['fuel_log_cost'] == null ? null : MoneyFormatter.parsePaise(json['fuel_log_cost']),
      fuelUsedLitres: json['fuel_used_litres']?.toString(),
      fuelUsedCostPaise: json['fuel_used_cost'] == null ? null : MoneyFormatter.parsePaise(json['fuel_used_cost']),
      fuelConfidence: json['fuel_confidence']?.toString(),
      averageMileage: json['average_mileage']?.toString(),
      averagePricePerLitrePaise: json['average_price_per_litre'] == null ? null : MoneyFormatter.parsePaise(json['average_price_per_litre']),
      fuelCostPerKmPaise: json['fuel_cost_per_km'] == null ? null : MoneyFormatter.parsePaise(json['fuel_cost_per_km']),
      earningsPerKmPaise: json['earnings_per_km'] == null ? null : MoneyFormatter.parsePaise(json['earnings_per_km']),
      incomeAfterFuelPaise: json['income_after_fuel'] == null ? null : MoneyFormatter.parsePaise(json['income_after_fuel']),
      netAfterFuelPaise: json['net_after_fuel'] == null ? null : MoneyFormatter.parsePaise(json['net_after_fuel']),
      fuelPercentOfIncome: json['fuel_percent_of_income']?.toString(),
      kmCoverageDays: json['km_coverage_days'] as int?,
      totalLoggedDays: json['total_logged_days'] as int?,
      unlinkedPetrolCount: json['unlinked_petrol_count'] as int?,
      fullFillsCount: json['full_fills_count'] as int?,
      calibrationStatus: json['calibration_status']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (kmRidden != null) 'km_ridden': kmRidden,
      if (litres != null) 'litres': litres,
      if (fuelCostPaise != null) 'fuel_cost': MoneyFormatter.paiseToApiString(fuelCostPaise!),
      if (petrolBoughtPaise != null) 'petrol_bought': MoneyFormatter.paiseToApiString(petrolBoughtPaise!),
      if (fuelLogCostPaise != null) 'fuel_log_cost': MoneyFormatter.paiseToApiString(fuelLogCostPaise!),
      if (fuelUsedLitres != null) 'fuel_used_litres': fuelUsedLitres,
      if (fuelUsedCostPaise != null) 'fuel_used_cost': MoneyFormatter.paiseToApiString(fuelUsedCostPaise!),
      if (fuelConfidence != null) 'fuel_confidence': fuelConfidence,
      if (averageMileage != null) 'average_mileage': averageMileage,
      if (averagePricePerLitrePaise != null) 'average_price_per_litre': MoneyFormatter.paiseToApiString(averagePricePerLitrePaise!),
      if (fuelCostPerKmPaise != null) 'fuel_cost_per_km': MoneyFormatter.paiseToApiString(fuelCostPerKmPaise!),
      if (earningsPerKmPaise != null) 'earnings_per_km': MoneyFormatter.paiseToApiString(earningsPerKmPaise!),
      if (incomeAfterFuelPaise != null) 'income_after_fuel': MoneyFormatter.paiseToApiString(incomeAfterFuelPaise!),
      if (netAfterFuelPaise != null) 'net_after_fuel': MoneyFormatter.paiseToApiString(netAfterFuelPaise!),
      if (fuelPercentOfIncome != null) 'fuel_percent_of_income': fuelPercentOfIncome,
      if (kmCoverageDays != null) 'km_coverage_days': kmCoverageDays,
      if (totalLoggedDays != null) 'total_logged_days': totalLoggedDays,
      if (unlinkedPetrolCount != null) 'unlinked_petrol_count': unlinkedPetrolCount,
      if (fullFillsCount != null) 'full_fills_count': fullFillsCount,
      if (calibrationStatus != null) 'calibration_status': calibrationStatus,
    };
  }
}

class ReportSummaryOut {
  final String period;
  final String fromDate;
  final String toDate;
  final String prevFromDate;
  final String prevToDate;
  final IncomeSplitTotals income;
  final int spendTotalPaise;
  final int netProfitPaise;
  final int contributionsTotalPaise;
  final int ordersCount;
  final String hoursWorked;
  final int? perOrderPaise;
  final int? perHourPaise;
  final BestDayOut? bestDay;
  final TopSpendCategoryOut? topSpendCategory;
  final PeriodChangeOut changeVsPrevious;
  final List<SmartInsightOut> insights;
  final ReportFuelSummary? fuel;

  const ReportSummaryOut({
    required this.period,
    required this.fromDate,
    required this.toDate,
    required this.prevFromDate,
    required this.prevToDate,
    required this.income,
    required this.spendTotalPaise,
    required this.netProfitPaise,
    required this.contributionsTotalPaise,
    required this.ordersCount,
    required this.hoursWorked,
    this.perOrderPaise,
    this.perHourPaise,
    this.bestDay,
    this.topSpendCategory,
    required this.changeVsPrevious,
    required this.insights,
    this.fuel,
  });

  factory ReportSummaryOut.fromJson(Map<String, dynamic> json) {
    return ReportSummaryOut(
      period: (json['period'] ?? '').toString(),
      fromDate: (json['from_date'] ?? '').toString(),
      toDate: (json['to_date'] ?? '').toString(),
      prevFromDate: (json['prev_from_date'] ?? '').toString(),
      prevToDate: (json['prev_to_date'] ?? '').toString(),
      income: IncomeSplitTotals.fromJson(json['income'] as Map<String, dynamic>),
      spendTotalPaise: MoneyFormatter.parsePaise(json['spend_total']),
      netProfitPaise: MoneyFormatter.parsePaise(json['net_profit']),
      contributionsTotalPaise: MoneyFormatter.parsePaise(json['contributions_total']),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursWorked: (json['hours_worked'] ?? '').toString(),
      perOrderPaise: json['per_order'] == null ? null : MoneyFormatter.parsePaise(json['per_order']),
      perHourPaise: json['per_hour'] == null ? null : MoneyFormatter.parsePaise(json['per_hour']),
      bestDay: json['best_day'] == null ? null : BestDayOut.fromJson(json['best_day'] as Map<String, dynamic>),
      topSpendCategory: json['top_spend_category'] == null ? null : TopSpendCategoryOut.fromJson(json['top_spend_category'] as Map<String, dynamic>),
      changeVsPrevious: PeriodChangeOut.fromJson(json['change_vs_previous'] as Map<String, dynamic>),
      insights: json['insights'] == null ? const [] : (json['insights'] as List<dynamic>).map((e) => SmartInsightOut.fromJson(e as Map<String, dynamic>)).toList(),
      fuel: json['fuel'] == null ? null : ReportFuelSummary.fromJson(json['fuel'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'period': period,
      'from_date': fromDate,
      'to_date': toDate,
      'prev_from_date': prevFromDate,
      'prev_to_date': prevToDate,
      'income': income.toJson(),
      'spend_total': MoneyFormatter.paiseToApiString(spendTotalPaise),
      'net_profit': MoneyFormatter.paiseToApiString(netProfitPaise),
      'contributions_total': MoneyFormatter.paiseToApiString(contributionsTotalPaise),
      'orders_count': ordersCount,
      'hours_worked': hoursWorked,
      if (perOrderPaise != null) 'per_order': MoneyFormatter.paiseToApiString(perOrderPaise!),
      if (perHourPaise != null) 'per_hour': MoneyFormatter.paiseToApiString(perHourPaise!),
      if (bestDay != null) 'best_day': bestDay!.toJson(),
      if (topSpendCategory != null) 'top_spend_category': topSpendCategory!.toJson(),
      'change_vs_previous': changeVsPrevious.toJson(),
      'insights': insights.map((e) => e.toJson()).toList(),
      if (fuel != null) 'fuel': fuel!.toJson(),
    };
  }
}

class SmartInsightOut {
  final String code;
  final String title;
  final String tone;

  const SmartInsightOut({
    required this.code,
    required this.title,
    required this.tone,
  });

  factory SmartInsightOut.fromJson(Map<String, dynamic> json) {
    return SmartInsightOut(
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      tone: (json['tone'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'title': title,
      'tone': tone,
    };
  }
}

class SpendAnalysisOut {
  final String period;
  final String fromDate;
  final String toDate;
  final int totalPaise;
  final List<SpendCategoryBreakdownItem> categories;
  final List<DailySpendPoint> dailySeries;
  final int previousSpendTotalPaise;
  final String? changePercent;

  const SpendAnalysisOut({
    required this.period,
    required this.fromDate,
    required this.toDate,
    required this.totalPaise,
    required this.categories,
    required this.dailySeries,
    required this.previousSpendTotalPaise,
    this.changePercent,
  });

  factory SpendAnalysisOut.fromJson(Map<String, dynamic> json) {
    return SpendAnalysisOut(
      period: (json['period'] ?? '').toString(),
      fromDate: (json['from_date'] ?? '').toString(),
      toDate: (json['to_date'] ?? '').toString(),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
      categories: json['categories'] == null ? const [] : (json['categories'] as List<dynamic>).map((e) => SpendCategoryBreakdownItem.fromJson(e as Map<String, dynamic>)).toList(),
      dailySeries: json['daily_series'] == null ? const [] : (json['daily_series'] as List<dynamic>).map((e) => DailySpendPoint.fromJson(e as Map<String, dynamic>)).toList(),
      previousSpendTotalPaise: MoneyFormatter.parsePaise(json['previous_spend_total']),
      changePercent: json['change_percent']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'period': period,
      'from_date': fromDate,
      'to_date': toDate,
      'total': MoneyFormatter.paiseToApiString(totalPaise),
      'categories': categories.map((e) => e.toJson()).toList(),
      'daily_series': dailySeries.map((e) => e.toJson()).toList(),
      'previous_spend_total': MoneyFormatter.paiseToApiString(previousSpendTotalPaise),
      if (changePercent != null) 'change_percent': changePercent,
    };
  }
}

class SpendCategoryBreakdownItem {
  final String category;
  final String? categoryId;
  final String? categoryName;
  final String? color;
  final String? icon;
  final int amountPaise;
  final String percent;

  const SpendCategoryBreakdownItem({
    required this.category,
    this.categoryId,
    this.categoryName,
    this.color,
    this.icon,
    required this.amountPaise,
    required this.percent,
  });

  factory SpendCategoryBreakdownItem.fromJson(Map<String, dynamic> json) {
    return SpendCategoryBreakdownItem(
      category: (json['category'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      categoryName: json['category_name']?.toString(),
      color: json['color']?.toString(),
      icon: json['icon']?.toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      percent: (json['percent'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (categoryName != null) 'category_name': categoryName,
      if (color != null) 'color': color,
      if (icon != null) 'icon': icon,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'percent': percent,
    };
  }
}

class SpendCreate {
  final String? entryDate;
  final int amountPaise;
  final String category;
  final String? categoryId;
  final String? note;
  final String? clientId;

  const SpendCreate({
    this.entryDate,
    required this.amountPaise,
    required this.category,
    this.categoryId,
    this.note,
    this.clientId,
  });

  factory SpendCreate.fromJson(Map<String, dynamic> json) {
    return SpendCreate(
      entryDate: json['entry_date']?.toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
    };
  }
}

class SpendListOut {
  final List<SpendOut> items;
  final int total;
  final int limit;
  final int offset;

  const SpendListOut({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  factory SpendListOut.fromJson(Map<String, dynamic> json) {
    return SpendListOut(
      items: json['items'] == null ? const [] : (json['items'] as List<dynamic>).map((e) => SpendOut.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toInt(),
      limit: (json['limit'] as num).toInt(),
      offset: (json['offset'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((e) => e.toJson()).toList(),
      'total': total,
      'limit': limit,
      'offset': offset,
    };
  }
}

class SpendOut {
  final String id;
  final String entryDate;
  final int amountPaise;
  final String category;
  final String? categoryId;
  final String? categoryName;
  final String? categoryColor;
  final String? categoryIcon;
  final String? note;
  final String? clientId;
  final String? fuelLogId;
  final String createdAt;
  final String updatedAt;

  const SpendOut({
    required this.id,
    required this.entryDate,
    required this.amountPaise,
    required this.category,
    this.categoryId,
    this.categoryName,
    this.categoryColor,
    this.categoryIcon,
    this.note,
    this.clientId,
    this.fuelLogId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SpendOut.fromJson(Map<String, dynamic> json) {
    return SpendOut(
      id: (json['id'] ?? '').toString(),
      entryDate: (json['entry_date'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      categoryName: json['category_name']?.toString(),
      categoryColor: json['category_color']?.toString(),
      categoryIcon: json['category_icon']?.toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
      fuelLogId: json['fuel_log_id']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'entry_date': entryDate,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (categoryName != null) 'category_name': categoryName,
      if (categoryColor != null) 'category_color': categoryColor,
      if (categoryIcon != null) 'category_icon': categoryIcon,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
      if (fuelLogId != null) 'fuel_log_id': fuelLogId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class SpendUpdate {
  final String? entryDate;
  final int? amountPaise;
  final String? category;
  final String? categoryId;
  final String? note;

  const SpendUpdate({
    this.entryDate,
    this.amountPaise,
    this.category,
    this.categoryId,
    this.note,
  });

  factory SpendUpdate.fromJson(Map<String, dynamic> json) {
    return SpendUpdate(
      entryDate: json['entry_date']?.toString(),
      amountPaise: json['amount'] == null ? null : MoneyFormatter.parsePaise(json['amount']),
      category: json['category']?.toString(),
      categoryId: json['category_id']?.toString(),
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      if (amountPaise != null) 'amount': MoneyFormatter.paiseToApiString(amountPaise!),
      if (category != null) 'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (note != null) 'note': note,
    };
  }
}

class SuggestedCategoryOut {
  final String slug;
  final String? systemKey;
  final String name;
  final String icon;
  final String color;

  const SuggestedCategoryOut({
    required this.slug,
    this.systemKey,
    required this.name,
    required this.icon,
    required this.color,
  });

  factory SuggestedCategoryOut.fromJson(Map<String, dynamic> json) {
    return SuggestedCategoryOut(
      slug: (json['slug'] ?? '').toString(),
      systemKey: json['system_key']?.toString(),
      name: (json['name'] ?? '').toString(),
      icon: (json['icon'] ?? '').toString(),
      color: (json['color'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'slug': slug,
      if (systemKey != null) 'system_key': systemKey,
      'name': name,
      'icon': icon,
      'color': color,
    };
  }
}

class TargetCreate {
  final String name;
  final String type;
  final int totalAmountPaise;
  final String? deadline;
  final int priority;
  final String iconKey;
  final String recurrence;
  final int? recurrenceDay;
  final String? nextDueDate;

  const TargetCreate({
    required this.name,
    required this.type,
    required this.totalAmountPaise,
    this.deadline,
    this.priority = 0,
    this.iconKey = 'flag',
    this.recurrence = 'none',
    this.recurrenceDay,
    this.nextDueDate,
  });

  factory TargetCreate.fromJson(Map<String, dynamic> json) {
    return TargetCreate(
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      totalAmountPaise: MoneyFormatter.parsePaise(json['total_amount']),
      deadline: json['deadline']?.toString(),
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      iconKey: (json['icon_key'] ?? 'flag').toString(),
      recurrence: (json['recurrence'] ?? 'none').toString(),
      recurrenceDay: (json['recurrence_day'] as num?)?.toInt(),
      nextDueDate: json['next_due_date']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'type': type,
      'total_amount': MoneyFormatter.paiseToApiString(totalAmountPaise),
      if (deadline != null) 'deadline': deadline,
      'priority': priority,
      'icon_key': iconKey,
      'recurrence': recurrence,
      if (recurrenceDay != null) 'recurrence_day': recurrenceDay,
      if (nextDueDate != null) 'next_due_date': nextDueDate,
    };
  }
}

class TargetOut {
  final String id;
  final String name;
  final String type;
  final int totalAmountPaise;
  final int paidPaise;
  final int remainingPaise;
  final String progressPercent;
  final int? dailyNeededPaise;
  final String? estimatedFinishDate;
  final String? deadline;
  final String status;
  final int priority;
  final String? pausedAt;
  final String? archivedAt;
  final String iconKey;
  final String recurrence;
  final int? recurrenceDay;
  final String? nextDueDate;
  final String paceStatus;
  final int? dueDaysRemaining;
  final String createdAt;
  final String updatedAt;

  const TargetOut({
    required this.id,
    required this.name,
    required this.type,
    required this.totalAmountPaise,
    required this.paidPaise,
    required this.remainingPaise,
    required this.progressPercent,
    this.dailyNeededPaise,
    this.estimatedFinishDate,
    this.deadline,
    required this.status,
    this.priority = 0,
    this.pausedAt,
    this.archivedAt,
    this.iconKey = 'flag',
    this.recurrence = 'none',
    this.recurrenceDay,
    this.nextDueDate,
    this.paceStatus = 'on_track',
    this.dueDaysRemaining,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPaused => pausedAt != null && pausedAt!.isNotEmpty;
  bool get isRecurringMonthly => recurrence == 'monthly';
  String? get effectiveDueDate =>
      isRecurringMonthly && nextDueDate != null ? nextDueDate : deadline;

  factory TargetOut.fromJson(Map<String, dynamic> json) {
    return TargetOut(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      totalAmountPaise: MoneyFormatter.parsePaise(json['total_amount']),
      paidPaise: MoneyFormatter.parsePaise(json['paid']),
      remainingPaise: MoneyFormatter.parsePaise(json['remaining']),
      progressPercent: (json['progress_percent'] ?? '').toString(),
      dailyNeededPaise: json['daily_needed'] == null ? null : MoneyFormatter.parsePaise(json['daily_needed']),
      estimatedFinishDate: json['estimated_finish_date']?.toString(),
      deadline: json['deadline']?.toString(),
      status: (json['status'] ?? '').toString(),
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      pausedAt: json['paused_at']?.toString(),
      archivedAt: json['archived_at']?.toString(),
      iconKey: (json['icon_key'] ?? 'flag').toString(),
      recurrence: (json['recurrence'] ?? 'none').toString(),
      recurrenceDay: (json['recurrence_day'] as num?)?.toInt(),
      nextDueDate: json['next_due_date']?.toString(),
      paceStatus: (json['pace_status'] ?? 'on_track').toString(),
      dueDaysRemaining: (json['due_days_remaining'] as num?)?.toInt(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'type': type,
      'total_amount': MoneyFormatter.paiseToApiString(totalAmountPaise),
      'paid': MoneyFormatter.paiseToApiString(paidPaise),
      'remaining': MoneyFormatter.paiseToApiString(remainingPaise),
      'progress_percent': progressPercent,
      if (dailyNeededPaise != null) 'daily_needed': MoneyFormatter.paiseToApiString(dailyNeededPaise!),
      if (estimatedFinishDate != null) 'estimated_finish_date': estimatedFinishDate,
      if (deadline != null) 'deadline': deadline,
      'status': status,
      'priority': priority,
      if (pausedAt != null) 'paused_at': pausedAt,
      if (archivedAt != null) 'archived_at': archivedAt,
      'icon_key': iconKey,
      'recurrence': recurrence,
      if (recurrenceDay != null) 'recurrence_day': recurrenceDay,
      if (nextDueDate != null) 'next_due_date': nextDueDate,
      'pace_status': paceStatus,
      if (dueDaysRemaining != null) 'due_days_remaining': dueDaysRemaining,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class TargetTypeOut {
  final String slug;
  final String name;

  const TargetTypeOut({
    required this.slug,
    required this.name,
  });

  factory TargetTypeOut.fromJson(Map<String, dynamic> json) {
    return TargetTypeOut(
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'slug': slug,
      'name': name,
    };
  }
}

class TargetUpdate {
  final String? name;
  final String? type;
  final int? totalAmountPaise;
  final String? deadline;
  final int? priority;
  final String? iconKey;
  final String? recurrence;
  final int? recurrenceDay;
  final String? nextDueDate;

  const TargetUpdate({
    this.name,
    this.type,
    this.totalAmountPaise,
    this.deadline,
    this.priority,
    this.iconKey,
    this.recurrence,
    this.recurrenceDay,
    this.nextDueDate,
  });

  factory TargetUpdate.fromJson(Map<String, dynamic> json) {
    return TargetUpdate(
      name: json['name']?.toString(),
      type: json['type']?.toString(),
      totalAmountPaise: json['total_amount'] == null ? null : MoneyFormatter.parsePaise(json['total_amount']),
      deadline: json['deadline']?.toString(),
      priority: (json['priority'] as num?)?.toInt(),
      iconKey: json['icon_key']?.toString(),
      recurrence: json['recurrence']?.toString(),
      recurrenceDay: (json['recurrence_day'] as num?)?.toInt(),
      nextDueDate: json['next_due_date']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (totalAmountPaise != null) 'total_amount': MoneyFormatter.paiseToApiString(totalAmountPaise!),
      if (deadline != null) 'deadline': deadline,
      if (priority != null) 'priority': priority,
      if (iconKey != null) 'icon_key': iconKey,
      if (recurrence != null) 'recurrence': recurrence,
      if (recurrenceDay != null) 'recurrence_day': recurrenceDay,
      if (nextDueDate != null) 'next_due_date': nextDueDate,
    };
  }
}

class SmartSetAsideItem {
  final String targetId;
  final String targetName;
  final int amountPaise;
  final int remainingAfterPaise;
  final String reason;

  const SmartSetAsideItem({
    required this.targetId,
    required this.targetName,
    required this.amountPaise,
    required this.remainingAfterPaise,
    required this.reason,
  });

  factory SmartSetAsideItem.fromJson(Map<String, dynamic> json) {
    return SmartSetAsideItem(
      targetId: (json['target_id'] ?? '').toString(),
      targetName: (json['target_name'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      remainingAfterPaise: MoneyFormatter.parsePaise(json['remaining_after']),
      reason: (json['reason'] ?? '').toString(),
    );
  }
}

class SmartSetAsidePreviewOut {
  final int totalAmountPaise;
  final int allocatedTotalPaise;
  final int unallocatedAmountPaise;
  final List<SmartSetAsideItem> allocations;

  const SmartSetAsidePreviewOut({
    required this.totalAmountPaise,
    required this.allocatedTotalPaise,
    required this.unallocatedAmountPaise,
    required this.allocations,
  });

  factory SmartSetAsidePreviewOut.fromJson(Map<String, dynamic> json) {
    final raw = json['allocations'] as List<dynamic>? ?? const [];
    return SmartSetAsidePreviewOut(
      totalAmountPaise: MoneyFormatter.parsePaise(json['total_amount']),
      allocatedTotalPaise: MoneyFormatter.parsePaise(json['allocated_total']),
      unallocatedAmountPaise: MoneyFormatter.parsePaise(json['unallocated_amount']),
      allocations: raw
          .whereType<Map<String, dynamic>>()
          .map(SmartSetAsideItem.fromJson)
          .toList(),
    );
  }
}

class TodayIncomeSummary {
  final int orderEarningsPaise;
  final int incentivePaise;
  final int tipsPaise;
  final int totalPaise;
  final int ordersCount;
  final String hoursWorked;

  const TodayIncomeSummary({
    required this.orderEarningsPaise,
    required this.incentivePaise,
    required this.tipsPaise,
    required this.totalPaise,
    required this.ordersCount,
    required this.hoursWorked,
  });

  factory TodayIncomeSummary.fromJson(Map<String, dynamic> json) {
    return TodayIncomeSummary(
      orderEarningsPaise: MoneyFormatter.parsePaise(json['order_earnings']),
      incentivePaise: MoneyFormatter.parsePaise(json['incentive']),
      tipsPaise: MoneyFormatter.parsePaise(json['tips']),
      totalPaise: MoneyFormatter.parsePaise(json['total']),
      ordersCount: (json['orders_count'] as num).toInt(),
      hoursWorked: (json['hours_worked'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'order_earnings': MoneyFormatter.paiseToApiString(orderEarningsPaise),
      'incentive': MoneyFormatter.paiseToApiString(incentivePaise),
      'tips': MoneyFormatter.paiseToApiString(tipsPaise),
      'total': MoneyFormatter.paiseToApiString(totalPaise),
      'orders_count': ordersCount,
      'hours_worked': hoursWorked,
    };
  }
}

class TopSpendCategoryOut {
  final String category;
  final String? categoryId;
  final String? categoryName;
  final String? color;
  final String? icon;
  final int amountPaise;
  final String percent;

  const TopSpendCategoryOut({
    required this.category,
    this.categoryId,
    this.categoryName,
    this.color,
    this.icon,
    required this.amountPaise,
    required this.percent,
  });

  factory TopSpendCategoryOut.fromJson(Map<String, dynamic> json) {
    return TopSpendCategoryOut(
      category: (json['category'] ?? '').toString(),
      categoryId: json['category_id']?.toString(),
      categoryName: json['category_name']?.toString(),
      color: json['color']?.toString(),
      icon: json['icon']?.toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      percent: (json['percent'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'category': category,
      if (categoryId != null) 'category_id': categoryId,
      if (categoryName != null) 'category_name': categoryName,
      if (color != null) 'color': color,
      if (icon != null) 'icon': icon,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'percent': percent,
    };
  }
}

class UnlinkedPetrolSpendListOut {
  final List<UnlinkedPetrolSpendOut> items;
  final int total;
  final int? totalAmountPaise;

  const UnlinkedPetrolSpendListOut({
    required this.items,
    required this.total,
    this.totalAmountPaise,
  });

  factory UnlinkedPetrolSpendListOut.fromJson(Map<String, dynamic> json) {
    return UnlinkedPetrolSpendListOut(
      items: json['items'] == null ? const [] : (json['items'] as List<dynamic>).map((e) => UnlinkedPetrolSpendOut.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toInt(),
      totalAmountPaise: json['total_amount'] == null ? null : MoneyFormatter.parsePaise(json['total_amount']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'items': items.map((e) => e.toJson()).toList(),
      'total': total,
      if (totalAmountPaise != null) 'total_amount': MoneyFormatter.paiseToApiString(totalAmountPaise!),
    };
  }
}

class UnlinkedPetrolSpendOut {
  final String id;
  final String entryDate;
  final int amountPaise;
  final String category;
  final String? categoryName;
  final String? note;
  final String createdAt;

  const UnlinkedPetrolSpendOut({
    required this.id,
    required this.entryDate,
    required this.amountPaise,
    required this.category,
    this.categoryName,
    this.note,
    required this.createdAt,
  });

  factory UnlinkedPetrolSpendOut.fromJson(Map<String, dynamic> json) {
    return UnlinkedPetrolSpendOut(
      id: (json['id'] ?? '').toString(),
      entryDate: (json['entry_date'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      categoryName: json['category_name']?.toString(),
      note: json['note']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'entry_date': entryDate,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (categoryName != null) 'category_name': categoryName,
      if (note != null) 'note': note,
      'created_at': createdAt,
    };
  }
}

class UpdateMeRequest {
  final String? name;
  final String? zomatoId;
  final int? dailyGoalPaise;
  final bool? reminderEnabled;
  final String? reminderTime;
  final Map<String, dynamic>? preferences;

  const UpdateMeRequest({
    this.name,
    this.zomatoId,
    this.dailyGoalPaise,
    this.reminderEnabled,
    this.reminderTime,
    this.preferences,
  });

  factory UpdateMeRequest.fromJson(Map<String, dynamic> json) {
    return UpdateMeRequest(
      name: json['name']?.toString(),
      zomatoId: json['zomato_id']?.toString(),
      dailyGoalPaise: json['daily_goal'] == null ? null : MoneyFormatter.parsePaise(json['daily_goal']),
      reminderEnabled: json['reminder_enabled'] as bool?,
      reminderTime: json['reminder_time']?.toString(),
      preferences: json['preferences'] == null ? null : Map<String, dynamic>.from(json['preferences'] as Map),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (zomatoId != null) 'zomato_id': zomatoId,
      if (dailyGoalPaise != null) 'daily_goal': MoneyFormatter.paiseToApiString(dailyGoalPaise!),
      if (reminderEnabled != null) 'reminder_enabled': reminderEnabled,
      if (reminderTime != null) 'reminder_time': reminderTime,
      if (preferences != null) 'preferences': preferences,
    };
  }
}

class UserOut {
  final String id;
  final String name;
  final String phone;
  final String zomatoId;
  final int dailyGoalPaise;
  final bool reminderEnabled;
  final String reminderTime;
  final Map<String, dynamic>? preferences;
  final String createdAt;
  final String updatedAt;

  const UserOut({
    required this.id,
    required this.name,
    required this.phone,
    required this.zomatoId,
    required this.dailyGoalPaise,
    required this.reminderEnabled,
    required this.reminderTime,
    this.preferences,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserOut.fromJson(Map<String, dynamic> json) {
    return UserOut(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      zomatoId: (json['zomato_id'] ?? '').toString(),
      dailyGoalPaise: MoneyFormatter.parsePaise(json['daily_goal']),
      reminderEnabled: json['reminder_enabled'] as bool,
      reminderTime: (json['reminder_time'] ?? '').toString(),
      preferences: json['preferences'] == null ? null : Map<String, dynamic>.from(json['preferences'] as Map),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'phone': phone,
      'zomato_id': zomatoId,
      'daily_goal': MoneyFormatter.paiseToApiString(dailyGoalPaise),
      'reminder_enabled': reminderEnabled,
      'reminder_time': reminderTime,
      if (preferences != null) 'preferences': preferences,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class VehicleOut {
  final String id;
  final String name;
  final String fuelType;
  final String? tankCapacityL;
  final String? initialOdometerKm;
  final String? archivedAt;
  final String createdAt;
  final String updatedAt;

  const VehicleOut({
    required this.id,
    required this.name,
    required this.fuelType,
    this.tankCapacityL,
    this.initialOdometerKm,
    this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VehicleOut.fromJson(Map<String, dynamic> json) {
    return VehicleOut(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      fuelType: (json['fuel_type'] ?? '').toString(),
      tankCapacityL: json['tank_capacity_l']?.toString(),
      initialOdometerKm: json['initial_odometer_km']?.toString(),
      archivedAt: json['archived_at']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'fuel_type': fuelType,
      if (tankCapacityL != null) 'tank_capacity_l': tankCapacityL,
      if (initialOdometerKm != null) 'initial_odometer_km': initialOdometerKm,
      if (archivedAt != null) 'archived_at': archivedAt,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class VehicleUpdate {
  final String? name;
  final String? fuelType;
  final String? tankCapacityL;
  final String? initialOdometerKm;

  const VehicleUpdate({
    this.name,
    this.fuelType,
    this.tankCapacityL,
    this.initialOdometerKm,
  });

  factory VehicleUpdate.fromJson(Map<String, dynamic> json) {
    return VehicleUpdate(
      name: json['name']?.toString(),
      fuelType: json['fuel_type']?.toString(),
      tankCapacityL: json['tank_capacity_l']?.toString(),
      initialOdometerKm: json['initial_odometer_km']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (fuelType != null) 'fuel_type': fuelType,
      if (tankCapacityL != null) 'tank_capacity_l': tankCapacityL,
      if (initialOdometerKm != null) 'initial_odometer_km': initialOdometerKm,
    };
  }
}
