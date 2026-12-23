import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/achievements/data/achievements_repository.dart';
import 'package:rider_khata/features/achievements/providers/achievements_provider.dart';
import 'package:rider_khata/features/achievements/ui/achievements_screen.dart';
import 'package:rider_khata/features/achievements/ui/celebration_overlay.dart';

const bool _capturePhase6Shots = bool.fromEnvironment('CAPTURE_PHASE6_SHOTS');
const String _shotDir =
    '/Users/murari/.gemini/antigravity/brain/61bfee3a-5b44-4daf-bb64-64f8de0f5fa3';

ApiClient _dummyClient() =>
    ApiClient(readToken: () async => null, onUnauthorized: () async {});

class _FakeAchievementsRepo extends AchievementsRepository {
  final List<AchievementItem> catalog;
  final List<AchievementItem> pending;
  final List<String> seenCalls = [];

  _FakeAchievementsRepo({
    required this.catalog,
    required this.pending,
  }) : super(_dummyClient());

  @override
  Future<List<AchievementItem>> listAll() async => catalog;

  @override
  Future<List<AchievementItem>> listPending() async => pending;

  @override
  Future<AchievementItem> markSeen(String achievementId) async {
    seenCalls.add(achievementId);
    final found = pending.firstWhere(
      (p) => p.id == achievementId,
      orElse: () => catalog.first,
    );
    return AchievementItem(
      id: found.id,
      key: found.key,
      title: found.title,
      description: found.description,
      tier: found.tier,
      category: found.category,
      iconKey: found.iconKey,
      unlocked: true,
      earnedAt: found.earnedAt,
      seenAt: '2026-12-23T12:00:00+05:30',
      currentValue: found.currentValue,
      targetValue: found.targetValue,
      progressPercent: 100,
      unit: found.unit,
      metadata: found.metadata,
    );
  }
}

class _TestAppearanceController extends AppearanceController {
  _TestAppearanceController(AppearanceState initial)
      : super(persistPrefs: false) {
    state = initial;
  }
}

const _sampleCatalog = <AchievementItem>[
  AchievementItem(
    id: 'a-big-1',
    key: 'daily_goal_reached',
    title: 'Daily Goal Hit',
    description: 'Earn 100% of your daily goal in a single shift.',
    tier: AchievementTier.big,
    category: 'goals',
    iconKey: 'trophy',
    unlocked: true,
    earnedAt: '2026-12-23T11:30:00+05:30',
    currentValue: 100,
    targetValue: 100,
    progressPercent: 100,
    unit: '%',
    metadata: {'earnings': '1580.00'},
  ),
  AchievementItem(
    id: 'a-big-2',
    key: 'best_day_ever',
    title: 'Best Day Ever',
    description: 'Set a new personal single-day earnings record.',
    tier: AchievementTier.big,
    category: 'records',
    iconKey: 'award',
    unlocked: true,
    earnedAt: '2026-12-23T11:35:00+05:30',
    currentValue: 1,
    targetValue: 1,
    progressPercent: 100,
    unit: 'record',
    metadata: {'earnings': '1580.00'},
  ),
  AchievementItem(
    id: 'a-small-1',
    key: 'streak_3_days',
    title: '3-Day Ride Streak',
    description: 'Log active shifts 3 days in a row.',
    tier: AchievementTier.small,
    category: 'consistency',
    iconKey: 'flame',
    unlocked: true,
    earnedAt: '2026-12-23T11:36:00+05:30',
    currentValue: 3,
    targetValue: 3,
    progressPercent: 100,
    unit: 'days',
    metadata: {'days': 3},
  ),
  AchievementItem(
    key: 'orders_100',
    title: '100 Orders Club',
    description: 'Complete and log 100 lifetime orders.',
    tier: AchievementTier.small,
    category: 'volume',
    iconKey: 'package',
    unlocked: false,
    currentValue: 64,
    targetValue: 100,
    progressPercent: 64,
    unit: 'orders',
  ),
];

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final loader = FontLoader('PlusJakartaSans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await loader.load();
  });

  group('Phase 6 Celebration Queue Pacing', () {
    test('Caps big celebrations to 1 per IST day and skips when celebrations disabled', () async {
      final repo = _FakeAchievementsRepo(
        catalog: _sampleCatalog,
        pending: _sampleCatalog.where((e) => e.unlocked).toList(),
      );
      var todayStr = '2026-12-23';

      final container = ProviderContainer(
        overrides: [
          achievementsRepositoryProvider.overrideWithValue(repo),
          appearanceProvider.overrideWith(
            (_) => _TestAppearanceController(
              const AppearanceState(celebrationsEnabled: true),
            ),
          ),
          celebrationQueueProvider.overrideWith(
            (ref) => CelebrationQueueController(
              repo,
              ref,
              todayIstFn: () => todayStr,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(celebrationQueueProvider.notifier).pollPending();

      // 1st big shows first
      expect(container.read(celebrationQueueProvider).active?.key, 'daily_goal_reached');
      await container.read(celebrationQueueProvider.notifier).dismissActive();
      expect(repo.seenCalls, contains('a-big-1'));

      // 2nd big is held for tomorrow; small shows today instead!
      expect(container.read(celebrationQueueProvider).active?.key, 'streak_3_days');
      expect(
        container.read(celebrationQueueProvider).queued.any((e) => e.key == 'best_day_ever'),
        isTrue,
      );

      // Turning celebrations off clears overlay & prevents queue popups
      await container.read(appearanceProvider.notifier).setCelebrationsEnabled(false);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(celebrationQueueProvider).active, isNull);
    });
  });

  group('Phase 6 Overlays, PNG Share Card & Badge Grid', () {
    testWidgets('Big celebration renders and shares non-empty PNG offline', (tester) async {
      addTearDown(tester.view.reset);
      const ratio = _capturePhase6Shots ? 2.0 : 1.0;
      tester.view.physicalSize = const Size(390 * ratio, 844 * ratio);
      tester.view.devicePixelRatio = ratio;

      final repo = _FakeAchievementsRepo(
        catalog: _sampleCatalog,
        pending: [_sampleCatalog.first],
      );
      Uint8List? sharedPng;
      final boundaryKey = GlobalKey();

      final container = ProviderContainer(
        overrides: [
          achievementsRepositoryProvider.overrideWithValue(repo),
          appearanceProvider.overrideWith(
            (_) => _TestAppearanceController(
              const AppearanceState(
                celebrationsEnabled: true,
                hapticsEnabled: false,
                soundsEnabled: false,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              devicePixelRatio: ratio,
              disableAnimations: true,
            ),
            child: RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppThemeBuilder.build(
                  brightness: Brightness.dark,
                  animationTier: AnimationTier.minimal,
                ),
                home: Scaffold(
                  body: Stack(
                    fit: StackFit.expand,
                    children: [
                      const SizedBox.shrink(),
                      Positioned.fill(
                        child: CelebrationHostOverlay(
                          onSharePng: (bytes, item) async {
                            sharedPng = bytes;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await container.read(celebrationQueueProvider.notifier).pollPending();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Daily Goal Hit'), findsOneWidget);
      expect(find.text('₹1,580 earned'), findsOneWidget);
      expect(find.text('Share Milestone Card'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Share Milestone Card'));
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pump();

      expect(sharedPng, isNotNull);
      expect(sharedPng!.length, greaterThan(500));

      if (_capturePhase6Shots) {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: ratio);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          img.dispose();
          if (bytes != null) {
            await File('$_shotDir/phase6_celebration_big.png')
                .writeAsBytes(bytes.buffer.asUint8List());
          }
        });
      }

      await tester.tap(find.text('Keep Riding'));
      await tester.pump();
      expect(container.read(celebrationQueueProvider).active, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('AchievementsScreen renders badges, filters & locked progress at 1.3x scale', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      const ratio = _capturePhase6Shots ? 2.0 : 1.0;
      tester.view.physicalSize = const Size(390 * ratio, 844 * ratio);
      tester.view.devicePixelRatio = ratio;

      final repo = _FakeAchievementsRepo(
        catalog: _sampleCatalog,
        pending: const [],
      );
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            achievementsRepositoryProvider.overrideWithValue(repo),
            achievementsListProvider.overrideWith((ref) async => _sampleCatalog),
            appearanceProvider.overrideWith(
              (_) => _TestAppearanceController(
                const AppearanceState(celebrationsEnabled: true),
              ),
            ),
          ],
          child: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              devicePixelRatio: ratio,
              textScaler: TextScaler.linear(_capturePhase6Shots ? 1.0 : 1.3),
            ),
            child: RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppThemeBuilder.build(brightness: Brightness.dark),
                home: const AchievementsScreen(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('3 of 4 unlocked'), findsOneWidget);
      expect(find.text('Daily Goal Hit'), findsOneWidget);
      expect(find.text('100 Orders Club'), findsOneWidget);

      if (_capturePhase6Shots) {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: ratio);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          img.dispose();
          if (bytes != null) {
            await File('$_shotDir/phase6_achievements_grid.png')
                .writeAsBytes(bytes.buffer.asUint8List());
          }
        });
      }

      // Filter by Volume -> shows locked 100 Orders Club only
      await tester.ensureVisible(find.text('Volume'));
      await tester.tap(find.text('Volume'));
      await tester.pumpAndSettle();
      expect(find.text('100 Orders Club'), findsOneWidget);
      expect(find.text('Daily Goal Hit'), findsNothing);
    });

    test('AchievementsRepository uses /api/v1/achievements prefix and maps DioException cleanly', () async {
      final client = _dummyClient();
      final seenPaths = <String>[];
      client.dio.interceptors.clear();
      client.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            seenPaths.add(options.path);
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: 404,
                  data: {'detail': 'Achievement not found', 'code': 'not_found'},
                ),
                type: DioExceptionType.badResponse,
              ),
            );
          },
        ),
      );

      final repo = AchievementsRepository(client);
      await expectLater(
        repo.listAll(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.detail, 'detail', 'Achievement not found'),
        ),
      );
      expect(seenPaths.single, ApiPaths.achievements);
      expect(ApiPaths.achievements, '/api/v1/achievements');
    });
  });
}
