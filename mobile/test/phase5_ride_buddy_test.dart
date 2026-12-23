import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';

const bool _capturePhase5Shots = bool.fromEnvironment('CAPTURE_PHASE5_SHOTS');
const String _shotDir =
    '/Users/murari/.gemini/antigravity/brain/61bfee3a-5b44-4daf-bb64-64f8de0f5fa3';

class _TestAppearanceController extends AppearanceController {
  _TestAppearanceController(AppearanceState initial)
      : super(persistPrefs: false) {
    state = initial;
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final loader = FontLoader('PlusJakartaSans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await loader.load();
  });

  group('Phase 5 Message Library & Cooldown', () {
    test('AppStrings exposes >= 40 rider-to-rider lines across all 7 categories', () {
      final all = AppStrings.buddyCategoryAllMessages;
      expect(all.length, greaterThanOrEqualTo(40));
      expect(all.toSet().length, all.length);
      expect(AppStrings.buddyGreetingMessages, isNotEmpty);
      expect(AppStrings.buddyGoalPaceMessages, isNotEmpty);
      expect(AppStrings.buddyStreakMessages, isNotEmpty);
      expect(AppStrings.buddyEndDutyMessages, isNotEmpty);
      expect(AppStrings.buddyFuelCareMessages, isNotEmpty);
      expect(AppStrings.buddyMilestoneMessages, isNotEmpty);
      expect(AppStrings.buddyRoadSafetyMessages, isNotEmpty);
    });

    test('RideBuddyMessagePicker deduplicates within 10-min cooldown and interpolates name', () {
      var now = DateTime.utc(2026, 12, 23, 14, 0, 0);
      final picker = RideBuddyMessagePicker();
      const ctx = RideBuddyContext(firstName: 'Nagamalla', streakDays: 4);

      final seen = <String>[];
      final totalUnique = AppStrings.buddyCategoryAllMessages.length;
      for (var i = 0; i < totalUnique; i++) {
        final pick = picker.nextMessage(
          context: ctx,
          nowUtc: now,
          cooldown: const Duration(minutes: 10),
        );
        expect(seen.contains(pick.text), isFalse, reason: 'Duplicate inside 10m window: ${pick.text}');
        expect(pick.text.contains('{name}'), isFalse);
        seen.add(pick.text);
        now = now.add(const Duration(seconds: 5));
      }

      // Advance past 10 minutes -> cooldown expires cleanly
      now = now.add(const Duration(minutes: 11));
      final postCooldown = picker.nextMessage(
        context: ctx,
        nowUtc: now,
        cooldown: const Duration(minutes: 10),
      );
      expect(postCooldown.text, isNotEmpty);
    });
  });

  group('Phase 5 Path Geometry & Safety Bounds', () {
    test('CubicBezier path stays outside bottom 110dp FAB/nav zone on normal & 5.5" phones', () {
      for (final viewport in const [Size(390, 844), Size(320, 568)]) {
        for (var i = 0; i <= 100; i++) {
          final frame = RideBuddyPathEvaluator.evaluate(
            t: i / 100.0,
            viewport: viewport,
            topPadding: 24,
          );
          expect(
            frame.position.dy + RideBuddyPathEvaluator.mascotHeight,
            lessThanOrEqualTo(
              viewport.height - RideBuddyPathEvaluator.bottomForbiddenZone + 0.01,
            ),
            reason: 'Intruded bottom 110dp zone at t=${i / 100.0} on $viewport',
          );
        }

        // Perch greeting frame settles level & waving with visible bubble
        final perch = RideBuddyPathEvaluator.evaluate(
          t: 0.52,
          viewport: viewport,
          topPadding: 24,
        );
        expect(perch.pose, MascotPose.waving);
        expect(perch.rotationRadians, 0.0);
        expect(perch.bubbleOpacity, 1.0);
      }
    });
  });

  group('Phase 5 Suppression & Cadence Controller', () {
    test('Suppresses cleanly for every required signal and triggers post-duty visit', () async {
      var now = DateTime.utc(2026, 12, 23, 18, 30);
      const fastCfg = RideBuddyConfig(
        initialSettleDelay: Duration(milliseconds: 20),
        cadenceOften: Duration(milliseconds: 40),
        tripDuration: Duration(milliseconds: 60),
      );
      final ctrl = RideBuddyController(
        config: RideBuddyConfig(
          initialSettleDelay: fastCfg.initialSettleDelay,
          cadenceOften: fastCfg.cadenceOften,
          tripDuration: fastCfg.tripDuration,
          nowUtc: () => now,
        ),
      );
      addTearDown(ctrl.dispose);

      ctrl.updateAppearance(
        const AppearanceState(
          rideBuddyEnabled: true,
          rideBuddyFrequency: RideBuddyFrequency.often,
        ),
      );
      ctrl.updateRiderContext(const RideBuddyContext(firstName: 'Nagamalla'));

      // Every suppression flag prevents flight
      ctrl.setSuppression(keyboardOpen: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(keyboardOpen: false, textFieldFocused: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(textFieldFocused: false, modalOpen: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(modalOpen: false, fastScrolling: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(fastScrolling: false, appBackgrounded: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(appBackgrounded: false, batterySaver: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(batterySaver: false, reduceMotion: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      ctrl.setSuppression(reduceMotion: false, disabledByPreference: true);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isFalse);

      // Clear all flags -> calm Home visit fires
      ctrl.setSuppression(disabledByPreference: false);
      ctrl.startVisit();
      expect(ctrl.state.isActive, isTrue);
      final firstMsg = ctrl.state.message;
      expect(firstMsg, isNotEmpty);

      // Switch to Spends (tab 2) -> auto-suppresses
      ctrl.setActiveTab(2);
      expect(ctrl.state.isActive, isFalse);

      // Switch to Earnings (tab 1) and trigger post-duty visit -> activates cleanly
      ctrl.setActiveTab(1);
      ctrl.triggerPostDutyVisit();
      expect(ctrl.state.isActive, isTrue);
      expect(ctrl.state.isPostDutyVisit, isTrue);

      // Minimal animation tier suppresses immediately
      ctrl.updateAppearance(
        const AppearanceState(animationTier: AnimationTier.minimal),
      );
      expect(ctrl.state.isActive, isFalse);
    });
  });

  group('Phase 5 Overlay Interaction, Skin Swapping & Storyboards', () {
    testWidgets(
      'Does not block underlying taps or bottom 110dp FAB; tap on bike cycles note',
      (tester) async {
        var behindTapped = 0;
        var fabTapped = 0;
        var buddyTapCount = 0;

        final fastCfg = RideBuddyConfig(
          initialSettleDelay: const Duration(milliseconds: 10),
          cadenceSometimes: const Duration(seconds: 30),
          tripDuration: const Duration(milliseconds: 1200),
          nowUtc: () => DateTime.utc(2026, 12, 23, 14, 0),
        );

        final container = ProviderContainer(
          overrides: [
            rideBuddyConfigProvider.overrideWithValue(fastCfg),
            effectiveStyleEventProvider.overrideWith((_) => null),
            appearanceProvider.overrideWith(
              (ref) => _TestAppearanceController(
                const AppearanceState(
                  rideBuddyEnabled: true,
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
            child: MaterialApp(
              theme: AppThemeBuilder.build(brightness: Brightness.dark),
              home: Scaffold(
                floatingActionButton: FloatingActionButton(
                  onPressed: () => fabTapped += 1,
                  child: const Icon(AppIcons.add),
                ),
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: RkButton(
                        label: 'Underneath Button',
                        onPressed: () => behindTapped += 1,
                      ),
                    ),
                    Positioned.fill(
                      child: RideBuddyOverlay(
                        nowOverride: DateTime.utc(2026, 12, 23, 14, 0),
                        onBuddyTapped: () => buddyTapCount += 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        container.read(rideBuddyProvider.notifier)
          ..updateRiderContext(const RideBuddyContext(firstName: 'Nagamalla'))
          ..startVisit();

        // Advance halfway into the flight so perch & speech bubble are visible
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));

        expect(find.byKey(const ValueKey('ride_buddy_hitbox')), findsOneWidget);
        final firstBubble = container.read(rideBuddyProvider).message;
        expect(firstBubble, isNotEmpty);

        // Underlying center button and bottom FAB still receive taps unobstructed
        await tester.tap(find.text('Underneath Button'));
        await tester.tap(find.byType(FloatingActionButton));
        expect(behindTapped, 1);
        expect(fabTapped, 1);

        // Tapping the bike itself increments tap burst & swaps to a new note
        await tester.tap(find.byKey(const ValueKey('ride_buddy_hitbox')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(buddyTapCount, 1);
        expect(container.read(rideBuddyProvider).message, isNot(firstBubble));

        // Let the tap celebrate timer & trip complete cleanly, then dispose container.
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
      },
    );

    testWidgets(
      'Renders Regular Vector & Christmas Santa buddy at 1.3x scale with 0 overflows',
      (tester) async {
        addTearDown(tester.view.reset);

        final scenarios = <({String filename, Brightness mode, bool isEvent, DateTime timeUtc})>[
          (
            filename: 'phase5_ride_buddy_regular.png',
            mode: Brightness.dark,
            isEvent: false,
            timeUtc: DateTime.utc(2026, 12, 23, 15, 0), // 20:30 IST headlight ON
          ),
          (
            filename: 'phase5_ride_buddy_event.png',
            mode: Brightness.light,
            isEvent: true,
            timeUtc: DateTime.utc(2026, 12, 23, 8, 30), // 14:00 IST
          ),
        ];

        for (final s in scenarios) {
          final boundaryKey = GlobalKey();
          const ratio = _capturePhase5Shots ? 2.0 : 1.0;
          tester.view.physicalSize = const Size(390 * ratio, 844 * ratio);
          tester.view.devicePixelRatio = ratio;

          final fastCfg = RideBuddyConfig(
            tripDuration: const Duration(milliseconds: 1000),
            nowUtc: () => s.timeUtc,
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey('p5_scope_${s.filename}'),
              overrides: [
                rideBuddyConfigProvider.overrideWithValue(fastCfg),
                effectiveStyleEventProvider.overrideWith(
                  (_) => s.isEvent ? christmas2026Event : null,
                ),
                appearanceProvider.overrideWith(
                  (ref) => _TestAppearanceController(
                    AppearanceState(
                      stylePreference:
                          s.isEvent ? ThemeStyle.event : ThemeStyle.regular,
                      themeMode: s.mode == Brightness.dark
                          ? ThemeMode.dark
                          : ThemeMode.light,
                      rideBuddyEnabled: true,
                    ),
                  ),
                ),
              ],
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(390, 844),
                  devicePixelRatio: ratio,
                  padding: const EdgeInsets.only(top: 24, bottom: 16),
                  textScaler: TextScaler.linear(_capturePhase5Shots ? 1.0 : 1.3),
                ),
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: AppThemeBuilder.build(
                      brightness: s.mode,
                      event: s.isEvent ? christmas2026Event : null,
                    ),
                    home: Consumer(
                      builder: (context, ref, _) {
                        return Scaffold(
                          appBar: AppBar(title: const Text('Home')),
                          body: Stack(
                            fit: StackFit.expand,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 118, 16, 16),
                                child: HeroGradientCard(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Net profit today',
                                        style: context.rkType.label.copyWith(
                                          color: context.rkColors.heroText,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '₹1,160',
                                        style: context.rkType.display.copyWith(
                                          color: context.rkColors.heroText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: RideBuddyOverlay(
                                  nowOverride: s.timeUtc,
                                ),
                              ),
                              Builder(
                                builder: (ctx) {
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    final ctrl = ref.read(rideBuddyProvider.notifier);
                                    if (ref.read(rideBuddyProvider).phase == RideBuddyPhase.idle) {
                                      ctrl
                                        ..updateRiderContext(
                                          const RideBuddyContext(firstName: 'Nagamalla'),
                                        )
                                        ..startVisit();
                                    }
                                  });
                                  return const SizedBox.shrink();
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 520));

          expect(
            tester.takeException(),
            isNull,
            reason: '${s.filename} threw layout/overflow exception',
          );

          expect(
            find.byKey(
              ValueKey(
                s.isEvent
                    ? 'mascot_santa_scooter'
                    : 'mascot_regular_scooter',
              ),
            ),
            findsOneWidget,
          );

          if (_capturePhase5Shots) {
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
                  '$_shotDir/${s.filename}',
                ).writeAsBytes(bytes.buffer.asUint8List());
              }
            });
          }

          await tester.pump(const Duration(milliseconds: 600));
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );
  });
}
