// GENERATED FILE — DO NOT EDIT BY HAND.
// Run: cd backend && .venv/bin/python scripts/generate_dart_client.py

import 'package:rider_khata/core/formatters.dart';

class ApiPaths {
  ApiPaths._();

  static const String health = '/health';
  static const String authRegister = '/api/v1/auth/register';
  static const String authLogin = '/api/v1/auth/login';
  static const String authLogoutAll = '/api/v1/auth/logout-all';
  static const String me = '/api/v1/me';
  static const String mePassword = '/api/v1/me/password';
  static const String income = '/api/v1/income';
  static const String spends = '/api/v1/spends';
  static const String quickAdds = '/api/v1/quick-adds';
  static const String categories = '/api/v1/categories';
  static const String dashboardToday = '/api/v1/dashboard/today';
  static const String appVersion = '/api/v1/app/version';
  static const String appConfig = '/api/v1/app/config';
}

class AppConfigOut {
  final AppVersionOut version;
  final List<CategoryOut> categories;
  final List<TargetTypeOut> targetTypes;
  final AppLimitsOut limits;
  final String timezone;
  final CurrencyConfigOut currency;

  const AppConfigOut({
    required this.version,
    required this.categories,
    required this.targetTypes,
    required this.limits,
    required this.timezone,
    required this.currency,
  });

  factory AppConfigOut.fromJson(Map<String, dynamic> json) {
    return AppConfigOut(
      version: AppVersionOut.fromJson(json['version'] as Map<String, dynamic>),
      categories: json['categories'] == null ? const [] : (json['categories'] as List<dynamic>).map((e) => CategoryOut.fromJson(e as Map<String, dynamic>)).toList(),
      targetTypes: json['target_types'] == null ? const [] : (json['target_types'] as List<dynamic>).map((e) => TargetTypeOut.fromJson(e as Map<String, dynamic>)).toList(),
      limits: AppLimitsOut.fromJson(json['limits'] as Map<String, dynamic>),
      timezone: (json['timezone'] ?? '').toString(),
      currency: CurrencyConfigOut.fromJson(json['currency'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': version.toJson(),
      'categories': categories.map((e) => e.toJson()).toList(),
      'target_types': targetTypes.map((e) => e.toJson()).toList(),
      'limits': limits.toJson(),
      'timezone': timezone,
      'currency': currency.toJson(),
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

  const AppVersionOut({
    required this.latestVersion,
    required this.minVersion,
    required this.apkUrl,
  });

  factory AppVersionOut.fromJson(Map<String, dynamic> json) {
    return AppVersionOut(
      latestVersion: (json['latest_version'] ?? '').toString(),
      minVersion: (json['min_version'] ?? '').toString(),
      apkUrl: (json['apk_url'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'latest_version': latestVersion,
      'min_version': minVersion,
      'apk_url': apkUrl,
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

class CategoryOut {
  final String id;
  final String slug;
  final String name;
  final String icon;
  final String color;
  final int sortOrder;
  final bool isDefault;
  final String createdAt;

  const CategoryOut({
    required this.id,
    required this.slug,
    required this.name,
    required this.icon,
    required this.color,
    required this.sortOrder,
    required this.isDefault,
    required this.createdAt,
  });

  factory CategoryOut.fromJson(Map<String, dynamic> json) {
    return CategoryOut(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      icon: (json['icon'] ?? '').toString(),
      color: (json['color'] ?? '').toString(),
      sortOrder: (json['sort_order'] as num).toInt(),
      isDefault: json['is_default'] as bool,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'slug': slug,
      'name': name,
      'icon': icon,
      'color': color,
      'sort_order': sortOrder,
      'is_default': isDefault,
      'created_at': createdAt,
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

class IncomeCreate {
  final String? entryDate;
  final int? orderEarningsPaise;
  final int? incentivePaise;
  final int? tipsPaise;
  final int? ordersCount;
  final String? hoursWorked;
  final String? note;
  final String? clientId;

  const IncomeCreate({
    this.entryDate,
    this.orderEarningsPaise,
    this.incentivePaise,
    this.tipsPaise,
    this.ordersCount,
    this.hoursWorked,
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
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
      'created_at': createdAt,
      'updated_at': updatedAt,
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
  final String? note;

  const IncomeUpdate({
    this.entryDate,
    this.orderEarningsPaise,
    this.incentivePaise,
    this.tipsPaise,
    this.ordersCount,
    this.hoursWorked,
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

class QuickAddCreate {
  final String label;
  final int amountPaise;
  final String category;
  final int? sortOrder;

  const QuickAddCreate({
    required this.label,
    required this.amountPaise,
    required this.category,
    this.sortOrder,
  });

  factory QuickAddCreate.fromJson(Map<String, dynamic> json) {
    return QuickAddCreate(
      label: (json['label'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      sortOrder: json['sort_order'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'label': label,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (sortOrder != null) 'sort_order': sortOrder,
    };
  }
}

class QuickAddOut {
  final String id;
  final String label;
  final int amountPaise;
  final String category;
  final int sortOrder;
  final String createdAt;
  final String updatedAt;

  const QuickAddOut({
    required this.id,
    required this.label,
    required this.amountPaise,
    required this.category,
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
  final int? sortOrder;

  const QuickAddUpdate({
    this.label,
    this.amountPaise,
    this.category,
    this.sortOrder,
  });

  factory QuickAddUpdate.fromJson(Map<String, dynamic> json) {
    return QuickAddUpdate(
      label: json['label']?.toString(),
      amountPaise: json['amount'] == null ? null : MoneyFormatter.parsePaise(json['amount']),
      category: json['category']?.toString(),
      sortOrder: json['sort_order'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (label != null) 'label': label,
      if (amountPaise != null) 'amount': MoneyFormatter.paiseToApiString(amountPaise!),
      if (category != null) 'category': category,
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

class SpendCreate {
  final String? entryDate;
  final int amountPaise;
  final String category;
  final String? note;
  final String? clientId;

  const SpendCreate({
    this.entryDate,
    required this.amountPaise,
    required this.category,
    this.note,
    this.clientId,
  });

  factory SpendCreate.fromJson(Map<String, dynamic> json) {
    return SpendCreate(
      entryDate: json['entry_date']?.toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
      note: json['note']?.toString(),
      clientId: json['client_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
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
  final String? note;
  final String? clientId;
  final String createdAt;
  final String updatedAt;

  const SpendOut({
    required this.id,
    required this.entryDate,
    required this.amountPaise,
    required this.category,
    this.note,
    this.clientId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SpendOut.fromJson(Map<String, dynamic> json) {
    return SpendOut(
      id: (json['id'] ?? '').toString(),
      entryDate: (json['entry_date'] ?? '').toString(),
      amountPaise: MoneyFormatter.parsePaise(json['amount']),
      category: (json['category'] ?? '').toString(),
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
      'amount': MoneyFormatter.paiseToApiString(amountPaise),
      'category': category,
      if (note != null) 'note': note,
      if (clientId != null) 'client_id': clientId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

class SpendUpdate {
  final String? entryDate;
  final int? amountPaise;
  final String? category;
  final String? note;

  const SpendUpdate({
    this.entryDate,
    this.amountPaise,
    this.category,
    this.note,
  });

  factory SpendUpdate.fromJson(Map<String, dynamic> json) {
    return SpendUpdate(
      entryDate: json['entry_date']?.toString(),
      amountPaise: json['amount'] == null ? null : MoneyFormatter.parsePaise(json['amount']),
      category: json['category']?.toString(),
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (entryDate != null) 'entry_date': entryDate,
      if (amountPaise != null) 'amount': MoneyFormatter.paiseToApiString(amountPaise!),
      if (category != null) 'category': category,
      if (note != null) 'note': note,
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

class UpdateMeRequest {
  final String? name;
  final String? zomatoId;
  final int? dailyGoalPaise;
  final bool? reminderEnabled;
  final String? reminderTime;

  const UpdateMeRequest({
    this.name,
    this.zomatoId,
    this.dailyGoalPaise,
    this.reminderEnabled,
    this.reminderTime,
  });

  factory UpdateMeRequest.fromJson(Map<String, dynamic> json) {
    return UpdateMeRequest(
      name: json['name']?.toString(),
      zomatoId: json['zomato_id']?.toString(),
      dailyGoalPaise: json['daily_goal'] == null ? null : MoneyFormatter.parsePaise(json['daily_goal']),
      reminderEnabled: json['reminder_enabled'] as bool?,
      reminderTime: json['reminder_time']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (name != null) 'name': name,
      if (zomatoId != null) 'zomato_id': zomatoId,
      if (dailyGoalPaise != null) 'daily_goal': MoneyFormatter.paiseToApiString(dailyGoalPaise!),
      if (reminderEnabled != null) 'reminder_enabled': reminderEnabled,
      if (reminderTime != null) 'reminder_time': reminderTime,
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
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
