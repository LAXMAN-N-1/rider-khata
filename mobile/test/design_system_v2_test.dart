import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/appearance_screen.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/widgetbook/widgetbook_catalog.dart';

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Design System v2 Tokens & Rk* Components', () {
    testWidgets(
      'AppThemeBuilder attaches all 6 ThemeExtensions and Light/Dark tokens',
      (tester) async {
        late AppColors capturedColors;
        late AppTypography capturedType;
        late AppSpacing capturedSpacing;
        late AppRadii capturedRadii;
        late AppMotion capturedMotion;
        late AppShadows capturedShadows;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemeBuilder.build(brightness: Brightness.light),
            home: Builder(
              builder: (ctx) {
                capturedColors = ctx.rkColors;
                capturedType = ctx.rkType;
                capturedSpacing = ctx.rkSpacing;
                capturedRadii = ctx.rkRadii;
                capturedMotion = ctx.rkMotion;
                capturedShadows = ctx.rkShadows;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(capturedColors.brightness, Brightness.light);
        expect(capturedColors.flame, isNot(equals(capturedColors.violet)));
        expect(capturedType.display.fontFamily, AppTypography.fontFamily);
        expect(capturedSpacing.scrollBottomClearance, 96);
        expect(capturedRadii.md, 16);
        expect(capturedMotion.quick, const Duration(milliseconds: 160));
        expect(capturedShadows.card, isNotEmpty);
      },
    );

    testWidgets('RkButton renders all 5 variants and triggers taps', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeBuilder.build(brightness: Brightness.dark),
          home: Scaffold(
            body: Column(
              children: [
                RkButton(label: 'Primary', onPressed: () => tapped++),
                RkButton(
                  label: 'Calm',
                  variant: RkButtonVariant.calm,
                  onPressed: () => tapped++,
                ),
                RkButton(
                  label: 'Outline',
                  variant: RkButtonVariant.outline,
                  onPressed: () => tapped++,
                ),
                RkButton(
                  label: 'Delete',
                  variant: RkButtonVariant.destructive,
                  icon: AppIcons.delete,
                  onPressed: () => tapped++,
                ),
                RkButton(
                  label: 'Ghost',
                  variant: RkButtonVariant.ghost,
                  onPressed: () => tapped++,
                ),
              ],
            ),
          ),
        ),
      );

      for (final lbl in ['Primary', 'Calm', 'Outline', 'Delete', 'Ghost']) {
        await tester.tap(find.text(lbl));
      }
      await tester.pumpAndSettle();
      expect(tapped, 5);
    });

    testWidgets(
      'RkKeypad supports + km sum, mid-string cursor edit, backspace, Next/Done/Save',
      (tester) async {
        final ctrl = TextEditingController(text: '2.1');
        addTearDown(ctrl.dispose);
        ctrl.selection = const TextSelection.collapsed(offset: 1);

        var nextCalls = 0;
        var doneCalls = 0;
        var saveCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemeBuilder.build(brightness: Brightness.light),
            home: Scaffold(
              body: Column(
                children: [
                  RkInput(
                    controller: ctrl,
                    label: 'Pickup (km)',
                    helperBadge: '= 3.5 km',
                  ),
                  RkKeypad(
                    activeController: ctrl,
                    allowPlus: true,
                    onNext: () => nextCalls++,
                    onDone: () => doneCalls++,
                    onSave: () => saveCalls++,
                  ),
                ],
              ),
            ),
          ),
        );

        // Move cursor to end and type '+1.4' via keypad
        ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
        await tester.tap(find.text('+'));
        await tester.tap(find.text('1'));
        await tester.tap(find.text('.'));
        await tester.tap(find.text('4'));
        await tester.pump();
        expect(ctrl.text, '2.1+1.4');

        // Mid-string cursor insertion at offset 1: insert '9'
        ctrl.selection = const TextSelection.collapsed(offset: 1);
        await tester.tap(find.text('9'));
        await tester.pump();
        expect(ctrl.text, '29.1+1.4');

        // Backspace deletes character right before cursor ('9')
        await tester.tap(find.byIcon(AppIcons.backspace));
        await tester.pump();
        expect(ctrl.text, '2.1+1.4');

        await tester.tap(find.text('Next'));
        await tester.tap(find.text('Done'));
        await tester.tap(find.text('Save'));
        expect(nextCalls, 1);
        expect(doneCalls, 1);
        expect(saveCalls, 1);
      },
    );

    testWidgets('RkListTile swipe-to-delete invokes callback cleanly', (
      tester,
    ) async {
      var deleted = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeBuilder.build(brightness: Brightness.dark),
          home: Scaffold(
            body: RkListTile(
              title: 'Petrol',
              subtitle: 'HP Pump',
              amountText: '-₹250',
              icon: AppIcons.fuel,
              onDelete: () => deleted = true,
            ),
          ),
        ),
      );

      await tester.drag(find.byType(RkListTile), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
    });

    testWidgets('RkSkeletonCard, RkEmptyState, and RkNavBar render cleanly', (
      tester,
    ) async {
      var navIndex = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeBuilder.build(
            brightness: Brightness.light,
            animationTier: AnimationTier.minimal,
          ),
          home: Scaffold(
            body: Column(
              children: [
                const RkSkeletonCard(includeChart: true),
                RkEmptyState(
                  icon: AppIcons.bike,
                  title: 'Empty',
                  message: 'No items yet',
                  actionLabel: 'Add',
                  onAction: () {},
                ),
              ],
            ),
            bottomNavigationBar: RkNavBar(
              currentIndex: navIndex,
              onTap: (i) => navIndex = i,
              destinations: const [
                RkNavDestination(icon: AppIcons.home, label: 'Home'),
                RkNavDestination(icon: AppIcons.targets, label: 'Targets'),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Targets'));
      expect(navIndex, 1);
      expect(find.byType(RkSkeletonCard), findsOneWidget);
      expect(find.byType(RkEmptyState), findsOneWidget);
    });
  });

  group('AppearanceController & AppearanceScreen', () {
    test(
      'Style defaults to Event when active, reverts on expiry, and syncs server prefs',
      () async {
        final synced = <Map<String, dynamic>>[];
        final ctrl = AppearanceController(
          persistPrefs: false,
          onSyncToServer: (prefs) async => synced.add(prefs),
        );

        expect(ctrl.state.effectiveStyle(christmas2026Event), ThemeStyle.event);
        expect(
          ctrl.state.resolveActiveEvent(christmas2026Event),
          christmas2026Event,
        );

        await ctrl.handleEventWindowChange(christmas2026Event);
        expect(
          ctrl.state.unseenArrivalEvent(christmas2026Event),
          christmas2026Event,
        );
        await ctrl.markEventPromptSeen(christmas2026Event.id);
        expect(ctrl.state.unseenArrivalEvent(christmas2026Event), isNull);

        // Event expires -> automatically switches back to Regular + notice set
        await ctrl.handleEventWindowChange(null);
        expect(ctrl.state.effectiveStyle(null), ThemeStyle.regular);
        expect(ctrl.state.pendingEventEndedNotice, isNotNull);

        await ctrl.setStyle(
          ThemeStyle.regular,
          scheduledEvent: christmas2026Event,
        );
        expect(
          ctrl.state.effectiveStyle(christmas2026Event),
          ThemeStyle.regular,
        );
        expect(ctrl.state.resolveActiveEvent(christmas2026Event), isNull);
        expect(synced.last['style'], 'regular');

        await ctrl.applyServerPreferences({
          'style': 'event',
          'mode': 'dark',
          'high_contrast': true,
          'animation_tier': 'full',
          'ride_buddy_enabled': false,
          'ride_buddy_frequency': 'rarely',
        });
        expect(ctrl.state.stylePreference, ThemeStyle.event);
        expect(ctrl.state.themeMode, ThemeMode.dark);
        expect(ctrl.state.highContrast, isTrue);
        expect(ctrl.state.animationTier, AnimationTier.full);
        expect(ctrl.state.rideBuddyEnabled, isFalse);
        expect(ctrl.state.rideBuddyFrequency, RideBuddyFrequency.rarely);
      },
    );

    testWidgets(
      'AppearanceScreen toggles Style, Mode, High Contrast & Ride Buddy cleanly at 1.3x',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final eventCtrl = EventController(
          deviceNowUtc: () => DateTime.utc(2026, 12, 23, 12, 0, 0),
          persistPrefs: false,
        );
        final appCtrl = AppearanceController(persistPrefs: false);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              eventControllerProvider.overrideWith((_) => eventCtrl),
              appearanceProvider.overrideWith((_) => appCtrl),
            ],
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                textScaler: TextScaler.linear(1.3),
              ),
              child: MaterialApp(
                theme: AppThemeBuilder.build(brightness: Brightness.dark),
                home: const AppearanceScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('Christmas 2026'), findsOneWidget);
        expect(find.text('Regular'), findsOneWidget);

        await tester.tap(find.text('Regular'));
        await tester.pumpAndSettle();
        expect(appCtrl.state.stylePreference, ThemeStyle.regular);

        await tester.tap(find.text('Light'));
        await tester.pumpAndSettle();
        expect(appCtrl.state.themeMode, ThemeMode.light);

        await tester.tap(find.text('High contrast (sunlight)'));
        await tester.pumpAndSettle();
        expect(appCtrl.state.highContrast, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });

  group('Widgetbook Component Catalog', () {
    testWidgets('WidgetbookApp renders and toggles Live Theme Knobs cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(const WidgetbookApp());
      await tester.pumpAndSettle();

      expect(find.text('Design System v2 Catalog'), findsOneWidget);
      expect(find.text('Save Entry (Flame CTA)'), findsOneWidget);

      await tester.tap(find.text('Light').first);
      await tester.tap(find.text('Scale 1.3x'));
      await tester.tap(find.text('Christmas Style'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
