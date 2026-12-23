import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/auth_animations.dart';
import 'package:rider_khata/features/auth/ui/login_screen.dart';
import 'package:rider_khata/features/auth/ui/register_screen.dart';
import 'package:rider_khata/features/auth/ui/reset_access_sheet.dart';

class _MemToken implements TokenStore {
  String? _token;
  @override
  Future<void> clearToken() async => _token = null;
  @override
  Future<String?> readToken() async => _token;
  @override
  Future<void> writeToken(String token) async => _token = token;
}

class _FakeAuthRepo extends AuthRepository {
  String? lastPhone;
  String? lastPassword;
  final bool failLogin;

  _FakeAuthRepo({this.failLogin = false})
      : super(
          ApiClient(readToken: () async => null, onUnauthorized: () async {}),
        );

  @override
  Future<AuthResponse> login({
    required String phone,
    required String password,
  }) async {
    lastPhone = phone;
    lastPassword = password;
    if (failLogin) {
      throw const ApiException(
        statusCode: 401,
        detail: 'Invalid phone number or password',
        code: 'invalid_credentials',
      );
    }
    return const AuthResponse(
      accessToken: 'jwt-ok',
      tokenType: 'bearer',
      user: UserOut(
        id: 'u1',
        name: 'Ramesh',
        phone: '9876543210',
        zomatoId: 'ZOM123',
        dailyGoalPaise: 100000,
        reminderEnabled: true,
        reminderTime: '22:00:00',
        createdAt: '2026-12-15T10:00:00Z',
        updatedAt: '2026-12-15T10:00:00Z',
      ),
    );
  }
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('AnimatedPinBoxes shows digits or masked dots and triggers onCompleted', (
    tester,
  ) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    String? completed;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: AnimatedPinBoxes(
              controller: ctrl,
              onCompleted: (v) => completed = v,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '482910');
    await tester.pumpAndSettle();

    expect(completed, '482910');
    expect(find.text('4'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: AnimatedPinBoxes(
              controller: ctrl,
              obscureText: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4'), findsNothing);
  });

  testWidgets('LoginScreen toggles 6-Box PIN mode and auto-submits 6-digit PIN', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    final eventCtrl = EventController(
      deviceNowUtc: () => DateTime.utc(2026, 12, 1, 14, 0, 0),
      persistPrefs: false,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemToken()),
          authRepositoryProvider.overrideWithValue(repo),
          eventControllerProvider.overrideWith((_) => eventCtrl),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.pumpAndSettle();
    expect(find.text('10/10 ✓'), findsOneWidget);

    await tester.tap(find.text(AppStrings.pinModeLabel).last);
    await tester.pumpAndSettle();
    expect(find.byType(AnimatedPinBoxes), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AnimatedPinBoxes),
        matching: find.byType(TextField),
      ),
      '654321',
    );
    await tester.pumpAndSettle();

    expect(repo.lastPhone, '9876543210');
    expect(repo.lastPassword, '654321');
  });

  testWidgets('Forgot password sheet opens 6-box reset flow and surfaces server errors', (
    tester,
  ) async {
    final repo = _FakeAuthRepo(failLogin: true);
    final eventCtrl = EventController(
      deviceNowUtc: () => DateTime.utc(2026, 12, 1, 14, 0, 0),
      persistPrefs: false,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemToken()),
          authRepositoryProvider.overrideWithValue(repo),
          eventControllerProvider.overrideWith((_) => eventCtrl),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.pumpAndSettle();

    final forgotBtn = find.text(AppStrings.forgotPasswordAction);
    await tester.ensureVisible(forgotBtn);
    await tester.tap(forgotBtn);
    await tester.pumpAndSettle();

    expect(find.byType(ResetAccessSheet), findsOneWidget);
    await tester.tap(find.text('I already have a 6-digit code'));
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedPinBoxes), findsOneWidget);
    expect(find.textContaining('Request again in'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AnimatedPinBoxes),
        matching: find.byType(TextField),
      ),
      '111222',
    );
    await tester.pumpAndSettle();

    expect(find.text('Invalid phone number or password'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('RegisterScreen updates 4-step progress and match indicator live', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemToken()),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0/4'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Arjun Rao');
    await tester.enterText(fields.at(1), '9876543210');
    await tester.enterText(fields.at(2), 'ZOM909');
    await tester.enterText(fields.at(3), 'secret123');
    await tester.enterText(fields.at(4), 'secret123');
    await tester.pumpAndSettle();

    expect(find.text('4/4'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
