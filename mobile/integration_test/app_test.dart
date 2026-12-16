import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/main.dart';

class _MemTokenStore implements TokenStore {
  String? _token;

  @override
  Future<void> clearToken() async => _token = null;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async => _token = token;
}

class _InMemoryBackendAdapter implements HttpClientAdapter {
  Map<String, dynamic>? _user;
  final List<Map<String, dynamic>> _incomes = [];
  final List<Map<String, dynamic>> _spends = [];

  ResponseBody _json(Object body, int status) {
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final method = options.method;
    final today = IstDateHelper.todayIstString();

    if (method == 'GET' && path == ApiPaths.appConfig) {
      return _json({
        'version': {'latest_version': '1.0.0', 'min_version': '1.0.0', 'apk_url': ''},
        'categories': [
          {
            'id': 'c1',
            'slug': 'petrol',
            'name': 'Petrol',
            'icon': 'local_gas_station',
            'color': '#E23744',
            'sort_order': 0,
            'is_default': true,
          },
          {
            'id': 'c2',
            'slug': 'food',
            'name': 'Food',
            'icon': 'restaurant',
            'color': '#F59E0B',
            'sort_order': 1,
            'is_default': true,
          },
        ],
        'archived_categories': [],
        'category_palette': ['#E23744', '#F59E0B'],
        'category_icons': ['local_gas_station', 'restaurant'],
        'target_types': [
          {'slug': 'loan', 'name': 'Loan'},
          {'slug': 'savings', 'name': 'Savings'},
        ],
        'limits': {
          'income_max': '99999.00',
          'spend_min': '1.00',
          'spend_max': '99999.00',
          'target_min': '1.00',
          'target_max': '5000000.00',
          'max_quick_adds': 8,
        },
        'timezone': 'Asia/Kolkata',
        'currency': {'code': 'INR', 'symbol': '₹', 'locale': 'en_IN'},
      }, 200);
    }

    if (method == 'POST' && path == ApiPaths.authRegister) {
      final body = options.data as Map<String, dynamic>;
      _user = {
        'id': '00000000-0000-0000-0000-000000000001',
        'name': body['name'],
        'phone': body['phone'],
        'zomato_id': body['zomato_id'],
        'daily_goal': '1000.00',
        'reminder_enabled': true,
        'reminder_time': '22:00:00',
        'created_at': '2026-12-15T10:00:00Z',
        'updated_at': '2026-12-15T10:00:00Z',
      };
      return _json({'access_token': 'jwt-int-1', 'token_type': 'bearer', 'user': _user}, 201);
    }

    if (method == 'GET' && path == ApiPaths.me) {
      if (_user == null) {
        return _json({'detail': 'Unauthorized', 'code': 'unauthorized'}, 401);
      }
      return _json(_user!, 200);
    }

    if (method == 'POST' && path == ApiPaths.income) {
      final body = options.data as Map<String, dynamic>;
      final oe = MoneyFormatter.parsePaise(body['order_earnings'] ?? 0);
      final inc = MoneyFormatter.parsePaise(body['incentive'] ?? 0);
      final tips = MoneyFormatter.parsePaise(body['tips'] ?? 0);
      final row = {
        'id': 'inc-${_incomes.length + 1}',
        'entry_date': body['entry_date'] ?? today,
        'order_earnings': MoneyFormatter.paiseToApiString(oe),
        'incentive': MoneyFormatter.paiseToApiString(inc),
        'tips': MoneyFormatter.paiseToApiString(tips),
        'total': MoneyFormatter.paiseToApiString(oe + inc + tips),
        'orders_count': body['orders_count'] ?? 0,
        'hours_worked': body['hours_worked'] ?? '0.00',
        'note': body['note'],
        'client_id': body['client_id'],
        'created_at': '2026-12-15T12:00:00Z',
        'updated_at': '2026-12-15T12:00:00Z',
      };
      _incomes.insert(0, row);
      return _json(row, 201);
    }

    if (method == 'GET' && path == ApiPaths.income) {
      return _json({'items': _incomes, 'total': _incomes.length, 'limit': 100, 'offset': 0}, 200);
    }

    if (method == 'POST' && path == ApiPaths.spends) {
      final body = options.data as Map<String, dynamic>;
      final amt = MoneyFormatter.parsePaise(body['amount'] ?? 0);
      final row = {
        'id': 'spd-${_spends.length + 1}',
        'entry_date': body['entry_date'] ?? today,
        'amount': MoneyFormatter.paiseToApiString(amt),
        'category': body['category'],
        'note': body['note'],
        'client_id': body['client_id'],
        'created_at': '2026-12-15T12:30:00Z',
        'updated_at': '2026-12-15T12:30:00Z',
      };
      _spends.insert(0, row);
      return _json(row, 201);
    }

    if (method == 'GET' && path == ApiPaths.spends) {
      return _json({'items': _spends, 'total': _spends.length, 'limit': 100, 'offset': 0}, 200);
    }

    if (method == 'GET' && path == ApiPaths.quickAdds) {
      return _json([
        {'id': 'qa-1', 'label': 'Petrol ₹250', 'amount': '250.00', 'category': 'petrol', 'sort_order': 1},
      ], 200);
    }

    if (method == 'GET' && path == ApiPaths.targets) {
      return _json([], 200);
    }

    if (method == 'GET' && path == ApiPaths.reportsSummary) {
      final incomeSum = _incomes.fold<int>(0, (s, e) => s + MoneyFormatter.parsePaise(e['total']));
      final spendSum = _spends.fold<int>(0, (s, e) => s + MoneyFormatter.parsePaise(e['amount']));
      return _json({
        'period': 'week',
        'from_date': today,
        'to_date': today,
        'prev_from_date': today,
        'prev_to_date': today,
        'income': {
          'order_earnings': MoneyFormatter.paiseToApiString(incomeSum),
          'incentive': '0.00',
          'tips': '0.00',
          'total': MoneyFormatter.paiseToApiString(incomeSum),
        },
        'spend_total': MoneyFormatter.paiseToApiString(spendSum),
        'net_profit': MoneyFormatter.paiseToApiString(incomeSum - spendSum),
        'contributions_total': '0.00',
        'orders_count': 0,
        'hours_worked': '0.00',
        'change_vs_previous': {},
        'insights': [],
      }, 200);
    }

    if (method == 'GET' && path == ApiPaths.reportsIncomeAnalysis) {
      return _json({
        'period': 'week',
        'from_date': today,
        'to_date': today,
        'total_income': '0.00',
        'daily_series': [],
        'split_percentages': {
          'order_earnings': '0.00',
          'incentive': '0.00',
          'tips': '0.00',
        },
        'previous_income_total': '0.00',
      }, 200);
    }

    if (method == 'GET' && path == ApiPaths.reportsSpendAnalysis) {
      return _json({
        'period': 'week',
        'from_date': today,
        'to_date': today,
        'total': '0.00',
        'categories': [],
        'daily_series': [],
        'previous_spend_total': '0.00',
      }, 200);
    }

    if (method == 'GET' && path == ApiPaths.dashboardToday) {
      final incomeSum = _incomes.fold<int>(0, (s, e) => s + MoneyFormatter.parsePaise(e['total']));
      final spendSum = _spends.fold<int>(0, (s, e) => s + MoneyFormatter.parsePaise(e['amount']));
      final net = incomeSum - spendSum;
      final goal = 100000;
      final pct = incomeSum <= 0 ? '0.00' : (incomeSum * 100 / goal).clamp(0, 100).toStringAsFixed(2);
      final keepPct = incomeSum <= 0 ? '0.00' : (net * 100 / incomeSum).toStringAsFixed(2);
      return _json({
        'date': today,
        'today_income': {
          'order_earnings': MoneyFormatter.paiseToApiString(incomeSum),
          'incentive': '0.00',
          'tips': '0.00',
          'total': MoneyFormatter.paiseToApiString(incomeSum),
          'orders_count': 0,
          'hours_worked': '0.00',
        },
        'today_spend': MoneyFormatter.paiseToApiString(spendSum),
        'net_profit': MoneyFormatter.paiseToApiString(net),
        'keep_percent': keepPct,
        'daily_goal': MoneyFormatter.paiseToApiString(goal),
        'goal_progress_percent': pct,
        'goal_reached': incomeSum >= goal,
        'last_7_days': {
          'from_date': today,
          'to_date': today,
          'income': MoneyFormatter.paiseToApiString(incomeSum),
          'spend': MoneyFormatter.paiseToApiString(spendSum),
          'saved': '0.00',
        },
        'top_targets': [],
        'recent_spends': _spends.take(5).toList(),
      }, 200);
    }

    return _json({'detail': 'Not found: $path', 'code': 'not_found'}, 404);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('full rider onboarding flow: register -> add income -> add spend -> Home updates', (
    tester,
  ) async {
    final tokenStore = _MemTokenStore();
    final backend = _InMemoryBackendAdapter();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(tokenStore),
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(NativeDatabase.memory());
            ref.onDispose(db.close);
            return db;
          }),
          apiClientProvider.overrideWith((ref) {
            final events = ref.read(unauthorizedEventsProvider);
            final client = ApiClient(
              readToken: tokenStore.readToken,
              onUnauthorized: () async {
                await tokenStore.clearToken();
                events.add(null);
              },
            );
            client.dio.httpClientAdapter = backend;
            return client;
          }),
        ],
        child: const RiderKhataApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Go to Register and create an account
    await tester.tap(find.text(AppStrings.createAccountLink));
    await tester.pumpAndSettle();

    final regFields = find.byType(TextFormField);
    await tester.enterText(regFields.at(0), 'Arjun Rao');
    await tester.enterText(regFields.at(1), '9876543210');
    await tester.enterText(regFields.at(2), 'ZOM909');
    await tester.enterText(regFields.at(3), 'secret123');
    await tester.enterText(regFields.at(4), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.registerButton));
    await tester.pumpAndSettle();

    expect(find.text('Hi, Arjun'), findsOneWidget);
    expect(find.text('₹0 of ₹1,000'), findsOneWidget);

    // Step 2: Add ₹1,000 income via FAB Add Sheet
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '1000');
    final saveIncomeBtn = find.widgetWithText(FilledButton, AppStrings.save);
    await tester.ensureVisible(saveIncomeBtn);
    await tester.tap(saveIncomeBtn);
    await tester.pumpAndSettle();

    expect(find.text('₹1,000 of ₹1,000'), findsOneWidget);
    expect(find.text(AppStrings.goalDone), findsOneWidget);

    // Step 3: Add ₹250 Petrol spend via FAB Add Sheet
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.addSpendTab));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '250');
    final petrolChip = find.widgetWithText(ChoiceChip, 'Petrol');
    await tester.ensureVisible(petrolChip);
    await tester.tap(petrolChip);
    await tester.pumpAndSettle();
    final saveSpendBtn = find.widgetWithText(FilledButton, AppStrings.save);
    await tester.ensureVisible(saveSpendBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveSpendBtn);
    await tester.pumpAndSettle();

    // Net profit = ₹1,000 earned - ₹250 spent = +₹750
    expect(find.text('+₹750'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  });
}
