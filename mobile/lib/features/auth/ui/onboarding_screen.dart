import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rider_khata/core/notifications/notification_service.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/design.dart';

const _onboardingSeenKey = 'rk_onboarding_seen_v2';

/// Three-slide first-run Onboarding showcasing order logging, End-Duty tally,
/// targets, and calm notification permissions.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  static const _slides = <(IconData, String, String, String)>[
    (
      AppIcons.parcel,
      'Log single or multi-order trips in under 10s',
      'Tap 1, 2, or 3 Orders, enter payout and km (even 2.1+1.4), and see live per-order and per-km earnings.',
      'Fast road entry',
    ),
    (
      AppIcons.bike,
      'Close your day & match Zomato totals',
      'Use End Duty with your ending odometer to compute real fuel cost per km, dead km, and compare against Zomato.',
      'One source of truth',
    ),
    (
      AppIcons.targets,
      'Hit loans, EMIs & daily goals calmly',
      'Set money aside after shifts, watch targets advance, and allow a gentle evening reminder so no day goes unlogged.',
      'Optional gentle reminders',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _markSeenAndClose({bool askNotifications = false}) async {
    if (askNotifications) {
      try {
        await ref
            .read(notificationServiceProvider)
            .requestPermissionWithRationale(context);
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboardingSeenKey, true);
    } catch (_) {}
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;
    final m = context.rkMotion;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isLast = _page == _slides.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.onboardingTourTitle),
        actions: [
          TextButton(
            onPressed: () => _markSeenAndClose(),
            child: const Text(AppStrings.onboardingSkip),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(s.lg, s.sm, s.lg, s.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (idx) => setState(() => _page = idx),
                  itemBuilder: (_, idx) {
                    final slide = _slides[idx];
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HeroGradientCard(
                            padding: EdgeInsets.all(s.xl),
                            child: Row(
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: c.heroScrim,
                                    borderRadius: context.rkRadii.mdRadius,
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    slide.$1,
                                    size: 30,
                                    color: c.heroText,
                                  ),
                                ),
                                SizedBox(width: s.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'STEP ${idx + 1} OF ${_slides.length}',
                                        style: t.caption.copyWith(
                                          color: c.heroText,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        slide.$4,
                                        style: t.subtitle.copyWith(
                                          color: c.heroText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: s.xl),
                          Text(slide.$2, style: t.title),
                          SizedBox(height: s.sm),
                          Text(
                            slide.$3,
                            style: t.body.copyWith(color: c.textMuted),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _page;
                  return AnimatedContainer(
                    duration: m.resolve(m.quick, reduceMotion: reduce),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? c.violet : c.outline,
                      borderRadius: context.rkRadii.pillRadius,
                    ),
                  );
                }),
              ),
              SizedBox(height: s.lg),
              if (isLast) ...[
                RkButton(
                  label: AppStrings.onboardingEnableNotifications,
                  variant: RkButtonVariant.calm,
                  icon: AppIcons.bell,
                  onPressed: () => _markSeenAndClose(askNotifications: true),
                ),
                SizedBox(height: s.xs),
                RkButton(
                  label: AppStrings.onboardingFinish,
                  icon: AppIcons.check,
                  onPressed: () => _markSeenAndClose(),
                ),
              ] else
                RkButton(
                  label: AppStrings.onboardingNext,
                  icon: AppIcons.chevronRight,
                  onPressed: () => _pageController.nextPage(
                    duration: reduce
                        ? Duration.zero
                        : m.standard,
                    curve: m.enterCurve,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
