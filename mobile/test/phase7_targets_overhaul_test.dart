import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/targets/data/targets_repository.dart';
import 'package:rider_khata/features/targets/providers/targets_provider.dart';
import 'package:rider_khata/features/targets/ui/targets_screen.dart';

const bool _capturePhase7Shots = bool.fromEnvironment('CAPTURE_PHASE7_SHOTS');
const String _shotDir =
    '/Users/murari/.gemini/antigravity/brain/61bfee3a-5b44-4daf-bb64-64f8de0f5fa3';

ApiClient _dummyClient() =>
    ApiClient(readToken: () async => null, onUnauthorized: () async {});

class _MemToken implements TokenStore {
  @override
  Future<void> clearToken() async {}
  @override
  Future<String?> readToken() async => 'jwt-p7';
  @override
  Future<void> writeToken(String token) async {}
}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo() : super(_dummyClient());

  @override
  Future<AppConfigOut> fetchAppConfig() async => const AppConfigOut(
        version: AppVersionOut(
          latestVersion: '1.4.0',
          minVersion: '1.0.0',
          apkUrl: '',
        ),
        categories: [],
        archivedCategories: [],
        categoryPalette: ['#FF4F5E'],
        categoryIcons: ['local_gas_station'],
        targetTypes: [
          TargetTypeOut(slug: 'emi', name: 'EMI'),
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
        serverTime: '2026-12-23T11:00:00Z',
      );
}

class _InteractiveTargetsRepo extends TargetsRepository {
  List<TargetOut> items;
  final Map<String, List<ContributionOut>> contribsByTarget;
  final List<String> pausedIds = [];
  final List<String> paidIds = [];
  List<({String targetId, int amountPaise})>? lastSplitCommit;

  _InteractiveTargetsRepo(this.items, this.contribsByTarget)
      : super(_dummyClient());

  @override
  Future<List<TargetOut>> listTargets() async => items;

  @override
  Future<List<ContributionOut>> listContributions(String targetId) async =>
      contribsByTarget[targetId] ?? const [];

  @override
  Future<TargetOut> pauseTarget(String id) async {
    pausedIds.add(id);
    items = items
        .map(
          (t) => t.id == id
              ? TargetOut(
                  id: t.id,
                  name: t.name,
                  type: t.type,
                  totalAmountPaise: t.totalAmountPaise,
                  paidPaise: t.paidPaise,
                  remainingPaise: t.remainingPaise,
                  progressPercent: t.progressPercent,
                  dailyNeededPaise: null,
                  estimatedFinishDate: t.estimatedFinishDate,
                  deadline: t.deadline,
                  status: t.status,
                  priority: t.priority,
                  pausedAt: '2026-12-23T11:00:00+05:30',
                  iconKey: t.iconKey,
                  recurrence: t.recurrence,
                  recurrenceDay: t.recurrenceDay,
                  nextDueDate: t.nextDueDate,
                  paceStatus: 'paused',
                  dueDaysRemaining: t.dueDaysRemaining,
                  createdAt: t.createdAt,
                  updatedAt: t.updatedAt,
                )
              : t,
        )
        .toList();
    return items.firstWhere((t) => t.id == id);
  }

  @override
  Future<TargetOut> markTargetPaid(String id) async {
    paidIds.add(id);
    return items.firstWhere((t) => t.id == id);
  }

  @override
  Future<SmartSetAsidePreviewOut> previewSmartSetAside({
    required int totalAmountPaise,
    String? contributionDate,
  }) async {
    return SmartSetAsidePreviewOut(
      totalAmountPaise: totalAmountPaise,
      allocatedTotalPaise: totalAmountPaise,
      unallocatedAmountPaise: 0,
      allocations: [
        SmartSetAsideItem(
          targetId: 't-emi',
          targetName: 'Bike Monthly EMI',
          amountPaise: totalAmountPaise,
          remainingAfterPaise: 100000,
          reason: 'Due in 3d',
        ),
      ],
    );
  }

  @override
  Future<List<ContributionOut>> commitSmartSetAside({
    required int totalAmountPaise,
    String? contributionDate,
    String? incomeEntryId,
    List<({String targetId, int amountPaise})>? allocations,
  }) async {
    lastSplitCommit =
        allocations ?? [(targetId: 't-emi', amountPaise: totalAmountPaise)];
    return const [];
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final loader = FontLoader('PlusJakartaSans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await loader.load();
  });

  testWidgets(
    'Phase 7 TargetsScreen renders calm Overview Strip, Road-to-Goal track, Split Plan, Pause & Mark Paid at 1.3x scale',
    (tester) async {
      addTearDown(tester.view.reset);
      const ratio = _capturePhase7Shots ? 2.0 : 1.0;
      tester.view.physicalSize = const Size(390 * ratio, 844 * ratio);
      tester.view.devicePixelRatio = ratio;

      final repo = _InteractiveTargetsRepo(
        [
          const TargetOut(
            id: 't-emi',
            name: 'Bike Monthly EMI',
            type: 'emi',
            totalAmountPaise: 400000,
            paidPaise: 240000,
            remainingPaise: 160000,
            progressPercent: '60.00',
            dailyNeededPaise: 53300,
            estimatedFinishDate: '2026-12-27',
            deadline: '2026-12-26',
            status: 'active',
            priority: 0,
            iconKey: 'bike',
            recurrence: 'monthly',
            recurrenceDay: 5,
            nextDueDate: '2026-12-26',
            paceStatus: 'tight',
            dueDaysRemaining: 3,
            createdAt: '',
            updatedAt: '',
          ),
          const TargetOut(
            id: 't-sav',
            name: 'Rain Jacket & Boots',
            type: 'savings',
            totalAmountPaise: 250000,
            paidPaise: 100000,
            remainingPaise: 150000,
            progressPercent: '40.00',
            dailyNeededPaise: 12500,
            estimatedFinishDate: '2027-01-05',
            deadline: '2027-01-12',
            status: 'active',
            priority: 1,
            iconKey: 'shield_check',
            paceStatus: 'ahead',
            dueDaysRemaining: 20,
            createdAt: '',
            updatedAt: '',
          ),
        ],
        const {
          't-emi': [
            ContributionOut(
              id: 'c1',
              targetId: 't-emi',
              contributionDate: '2026-12-22',
              amountPaise: 40000,
              createdAt: '',
            ),
          ],
        },
      );

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStoreProvider.overrideWithValue(_MemToken()),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
            effectiveStyleEventProvider.overrideWith((_) => null),
            targetsRepositoryProvider.overrideWithValue(repo),
            targetsListProvider.overrideWith((_) async => repo.items),
          ],
          child: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              devicePixelRatio: ratio,
              textScaler: TextScaler.linear(_capturePhase7Shots ? 1.0 : 1.3),
            ),
            child: RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppThemeBuilder.build(brightness: Brightness.dark),
                home: const TargetsScreen(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Calm Overview Strip + Road-to-Goal milestone labels visible
      expect(find.text('Remaining across 2 active'), findsOneWidget);
      expect(find.text('₹3,100'), findsOneWidget);
      expect(find.text('Tight'), findsOneWidget);
      expect(find.text('Adjust deadline'), findsOneWidget);
      expect(find.text('Split the plan'), findsOneWidget);
      expect(find.text('Monthly • 5th'), findsOneWidget);
      expect(find.text('25%'), findsWidgets);

      // Expand Bike Monthly EMI card -> Pause & Mark Paid controls appear
      await tester.tap(find.text('Bike Monthly EMI'));
      await tester.pumpAndSettle();
      expect(find.text('Mark paid'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('History (1)'), findsOneWidget);

      if (_capturePhase7Shots) {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: ratio);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          img.dispose();
          if (bytes != null) {
            await File('$_shotDir/phase7_targets_overhaul.png')
                .writeAsBytes(bytes.buffer.asUint8List());
          }
        });
      }

      // Test Pause + Mark Paid callbacks
      await tester.tap(find.text('Mark paid'));
      await tester.pumpAndSettle();
      expect(repo.paidIds, contains('t-emi'));

      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(repo.pausedIds, contains('t-emi'));

      // Open Split the plan sheet -> preview loads & Accept commits
      await tester.tap(find.text('Split the plan'));
      await tester.pumpAndSettle();
      expect(find.text('Due in 3d'), findsOneWidget);
      await tester.tap(find.text('Accept & Save'));
      await tester.pumpAndSettle();
      expect(repo.lastSplitCommit, isNotNull);
    },
  );
}
