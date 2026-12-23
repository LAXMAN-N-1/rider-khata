import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/cold_start_retry.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/rider_launch_scene.dart';
import 'package:rider_khata/features/auth/ui/splash_screen.dart';

const bool _captureLaunchShots = bool.fromEnvironment('CAPTURE_PHASE4_SHOTS');
const String _shotDir =
    '/Users/murari/.gemini/antigravity/brain/61bfee3a-5b44-4daf-bb64-64f8de0f5fa3';

ApiClient _dummyClient() =>
    ApiClient(readToken: () async => null, onUnauthorized: () async {});

class _MemToken implements TokenStore {
  String? _token = 'jwt-phase4';
  @override
  Future<void> clearToken() async => _token = null;
  @override
  Future<String?> readToken() async => _token;
  @override
  Future<void> writeToken(String token) async => _token = token;
}

class _SequencedAuthRepo extends AuthRepository {
  int configFailuresRemaining;
  int meFailuresRemaining;
  final int failureStatus;
  int configCalls = 0;
  int meCalls = 0;

  _SequencedAuthRepo({
    this.configFailuresRemaining = 0,
    this.meFailuresRemaining = 0,
    this.failureStatus = 503,
  }) : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async {
    configCalls += 1;
    if (configFailuresRemaining > 0) {
      configFailuresRemaining -= 1;
      throw ApiException(
        statusCode: failureStatus,
        detail: 'Service unavailable',
        code: 'server_error',
      );
    }
    return const AppConfigOut(
      version: AppVersionOut(
        latestVersion: '1.4.0',
        minVersion: '1.0.0',
        apkUrl: '',
      ),
      categories: [],
      archivedCategories: [],
      categoryPalette: ['#FF4F5E'],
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
      serverTime: '2026-12-23T14:00:00Z',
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
    meCalls += 1;
    if (meFailuresRemaining > 0) {
      meFailuresRemaining -= 1;
      throw ApiException(
        statusCode: failureStatus,
        detail: 'Gateway timeout',
        code: 'server_error',
      );
    }
    return const UserOut(
      id: 'u-launch',
      name: 'Kiran Kumar',
      phone: '9876543210',
      zomatoId: 'ZOM404',
      dailyGoalPaise: 150000,
      reminderEnabled: true,
      reminderTime: '22:00:00',
      createdAt: '',
      updatedAt: '',
    );
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final loader = FontLoader('PlusJakartaSans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await loader.load();
  });

  group('Time-of-day & MascotRenderer', () {
    test('resolveLaunchTimeSlot maps morning, day, evening, and night accurately', () {
      expect(
        resolveLaunchTimeSlot(DateTime(2026, 12, 23, 7, 30)),
        LaunchTimeOfDay.morning,
      );
      expect(
        resolveLaunchTimeSlot(DateTime(2026, 12, 23, 13, 0)),
        LaunchTimeOfDay.day,
      );
      expect(
        resolveLaunchTimeSlot(DateTime(2026, 12, 23, 18, 15)),
        LaunchTimeOfDay.evening,
      );
      expect(
        resolveLaunchTimeSlot(DateTime(2026, 12, 23, 22, 0)),
        LaunchTimeOfDay.night,
      );
      expect(
        resolveLaunchTimeSlot(DateTime(2026, 12, 23, 3, 45)),
        LaunchTimeOfDay.night,
      );
    });

    testWidgets('resolveMascotRenderer swaps Regular vs Event skins seamlessly', (
      tester,
    ) async {
      expect(resolveMascotRenderer(null), isA<VectorScooterMascotRenderer>());
      expect(
        resolveMascotRenderer(christmas2026Event),
        isA<FestiveSantaMascotRenderer>(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeBuilder.build(brightness: Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  const VectorScooterMascotRenderer().build(
                    ctx,
                    state: const MascotState(
                      pose: MascotPose.waving,
                      headlightOn: true,
                    ),
                  ),
                  const FestiveSantaMascotRenderer().build(
                    ctx,
                    state: const MascotState(pose: MascotPose.riding),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Cold-Start 90s Backoff & Retry', () {
    test('uses capped exponential backoff 2s -> 4s -> 6s -> 8s -> 10s up to 90s', () async {
      final sleeps = <Duration>[];
      var fakeNow = DateTime.utc(2026, 12, 23, 12, 0, 0);
      var attempts = 0;

      final cfg = ColdStartRetryConfig(
        maxTotalDuration: const Duration(seconds: 90),
        nowUtc: () => fakeNow,
        sleep: (d) async {
          sleeps.add(d);
          fakeNow = fakeNow.add(d);
        },
      );

      await expectLater(
        runWithColdStartRetry<String>(
          config: cfg,
          operation: () async {
            attempts += 1;
            throw const ApiException(
              statusCode: 503,
              detail: '503 Service Unavailable',
              code: 'server_error',
            );
          },
        ),
        throwsA(isA<ApiException>()),
      );

      expect(attempts, greaterThanOrEqualTo(10));
      expect(sleeps.take(5).toList(), const [
        Duration(seconds: 2),
        Duration(seconds: 4),
        Duration(seconds: 6),
        Duration(seconds: 8),
        Duration(seconds: 10),
      ]);
      // Total elapsed capped at 90 seconds
      final totalSlept = sleeps.fold<Duration>(Duration.zero, (a, b) => a + b);
      expect(totalSlept, const Duration(seconds: 90));
    });

    test('immediately rethrows 401 without waiting for backoff', () async {
      var slept = false;
      final cfg = ColdStartRetryConfig(
        sleep: (_) async => slept = true,
      );

      await expectLater(
        runWithColdStartRetry<void>(
          config: cfg,
          operation: () async => throw const ApiException(
            statusCode: 401,
            detail: 'Unauthorized',
            code: 'unauthorized',
          ),
        ),
        throwsA(isA<ApiException>()),
      );
      expect(slept, isFalse);
    });

    testWidgets(
      'SplashScreen wakes on 503 without showing raw error and recovers when server responds',
      (tester) async {
        final repo = _SequencedAuthRepo(
          configFailuresRemaining: 2,
          meFailuresRemaining: 1,
          failureStatus: 503,
        );
        final tokenStore = _MemToken();
        final seenWake = <bool>[];

        var fakeNow = DateTime.utc(2026, 12, 23, 12, 0, 0);
        final fastColdConfig = ColdStartRetryConfig(
          backoffDelays: const [
            Duration(milliseconds: 25),
            Duration(milliseconds: 50),
          ],
          maxTotalDuration: const Duration(seconds: 10),
          nowUtc: () => fakeNow,
          sleep: (d) async {
            fakeNow = fakeNow.add(d);
            await Future<void>.delayed(d);
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStoreProvider.overrideWithValue(tokenStore),
              authRepositoryProvider.overrideWithValue(repo),
              coldStartRetryConfigProvider.overrideWithValue(fastColdConfig),
              effectiveStyleEventProvider.overrideWith((_) => null),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                final st = ref.watch(authProvider);
                seenWake.add(st.isWakingServer);
                return MaterialApp(
                  theme: AppThemeBuilder.build(brightness: Brightness.dark),
                  home: const SplashScreen(),
                );
              },
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 10));
        expect(find.textContaining('503'), findsNothing);
        expect(find.textContaining('DioException'), findsNothing);

        await tester.pumpAndSettle();
        expect(seenWake, contains(true));
        expect(repo.configCalls, greaterThanOrEqualTo(3));
        expect(repo.meCalls, greaterThanOrEqualTo(2));
      },
    );

    testWidgets(
      'SplashScreen shows calm Try Again card after exhausting 90s wakeup window',
      (tester) async {
        final repo = _SequencedAuthRepo(
          configFailuresRemaining: 0,
          meFailuresRemaining: 20,
          failureStatus: 504,
        );
        final tokenStore = _MemToken();
        var fakeNow = DateTime.utc(2026, 12, 23, 12, 0, 0);

        final exhaustConfig = ColdStartRetryConfig(
          backoffDelays: const [Duration(seconds: 30)],
          maxTotalDuration: const Duration(seconds: 90),
          nowUtc: () => fakeNow,
          sleep: (d) async {
            fakeNow = fakeNow.add(d);
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStoreProvider.overrideWithValue(tokenStore),
              authRepositoryProvider.overrideWithValue(repo),
              coldStartRetryConfigProvider.overrideWithValue(exhaustConfig),
              effectiveStyleEventProvider.overrideWith((_) => null),
            ],
            child: MaterialApp(
              theme: AppThemeBuilder.build(brightness: Brightness.dark),
              home: const SplashScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text(AppStrings.serverWakeFailed), findsOneWidget);
        expect(find.text(AppStrings.tryAgain), findsOneWidget);
        expect(find.textContaining('504'), findsNothing);

        // Server comes back up and user taps Try Again
        repo.meFailuresRemaining = 0;
        await tester.tap(find.text(AppStrings.tryAgain));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.tryAgain), findsNothing);
      },
    );
  });

  group('Launch Timing, Accessibility & Time-of-Day Storyboard', () {
    testWidgets('Launch completes on 1.4s minReady, 0.8s quickResume, and tap-to-skip', (
      tester,
    ) async {
      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeBuilder.build(brightness: Brightness.dark),
          home: RiderLaunchScene(
            mascotRenderer: const VectorScooterMascotRenderer(),
            isAuthReady: true,
            isWakingServer: false,
            onRetry: () {},
            onCompleted: () => completed = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(completed, isFalse);

      // Tap anywhere skips cleanly once auth is ready
      await tester.tap(find.byType(RiderLaunchScene));
      await tester.pump();
      expect(completed, isTrue);

      // Quick resume finishes in 800ms automatically
      var quickDone = false;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('quick_resume_app'),
          theme: AppThemeBuilder.build(brightness: Brightness.light),
          home: RiderLaunchScene(
            key: const ValueKey('quick_resume_scene'),
            mascotRenderer: const VectorScooterMascotRenderer(),
            isAuthReady: true,
            isWakingServer: false,
            isQuickResume: true,
            onRetry: () {},
            onCompleted: () => quickDone = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 850));
      expect(quickDone, isTrue);
    });

    testWidgets(
      'Morning, Day, Evening, Night & Waking screens pass 1.3x scale with 0 overflows',
      (tester) async {
        addTearDown(tester.view.reset);

        final scenarios = <(String name, DateTime time, Brightness mode, bool waking)>[
          (
            'phase4_launch_morning.png',
            DateTime(2026, 12, 23, 8, 30),
            Brightness.light,
            false,
          ),
          (
            'phase4_launch_day.png',
            DateTime(2026, 12, 23, 14, 0),
            Brightness.light,
            false,
          ),
          (
            'phase4_launch_evening.png',
            DateTime(2026, 12, 23, 18, 30),
            Brightness.dark,
            false,
          ),
          (
            'phase4_launch_night.png',
            DateTime(2026, 12, 23, 22, 15),
            Brightness.dark,
            false,
          ),
          (
            'phase4_launch_waking.png',
            DateTime(2026, 12, 23, 21, 0),
            Brightness.dark,
            true,
          ),
        ];

        for (final item in scenarios) {
          final boundaryKey = GlobalKey();
          const ratio = _captureLaunchShots ? 2.0 : 1.0;
          tester.view.physicalSize = const Size(390 * ratio, 844 * ratio);
          tester.view.devicePixelRatio = ratio;

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            MediaQuery(
              key: ValueKey('mq_${item.$1}'),
              data: MediaQueryData(
                size: const Size(390, 844),
                devicePixelRatio: ratio,
                disableAnimations: true,
                textScaler: TextScaler.linear(_captureLaunchShots ? 1.0 : 1.3),
              ),
              child: RepaintBoundary(
                key: boundaryKey,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppThemeBuilder.build(
                    brightness: item.$3,
                    animationTier: AnimationTier.minimal,
                  ),
                  home: RiderLaunchScene(
                    mascotRenderer: const VectorScooterMascotRenderer(),
                    isAuthReady: !item.$4,
                    isWakingServer: item.$4,
                    localNowOverride: item.$2,
                    onRetry: () {},
                    onCompleted: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester.takeException(),
            isNull,
            reason: '${item.$1} threw layout/overflow exception',
          );

          if (_captureLaunchShots) {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final img = await boundary.toImage(pixelRatio: ratio);
              final bytes = await img.toByteData(
                format: ui.ImageByteFormat.png,
              );
              img.dispose();
              if (bytes != null) {
                await File(
                  '$_shotDir/${item.$1}',
                ).writeAsBytes(bytes.buffer.asUint8List());
              }
            });
          }

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 20));
        }
      },
    );
  });
}
