import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/design/app_colors.dart';
import 'package:rider_khata/design/app_icons.dart';
import 'package:rider_khata/design/app_motion.dart';
import 'package:rider_khata/design/app_theme_builder.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/widgets/rk_badge.dart';
import 'package:rider_khata/design/widgets/rk_card.dart';
import 'package:rider_khata/design/widgets/rk_chip.dart';
import 'package:rider_khata/events/event_controller.dart';

/// Dedicated `Profile > Appearance` screen allowing independent selection of
/// Style (`Regular` vs active `Event` with live preview & circular reveal),
/// Mode (`System`/`Light`/`Dark`), High Contrast, Animation tier, Ride Buddy,
/// and Sound/Haptics toggles.
class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key});

  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  final _regularCardKey = GlobalKey();
  final _eventCardKey = GlobalKey();

  void _triggerRevealFromKey(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    ref.read(styleCircularRevealProvider).value = center;
  }

  String _formatEventEnd(DateTime endsAtUtc) {
    final ist = endsAtUtc.add(const Duration(hours: 5, minutes: 30));
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return 'Until ${ist.day} ${months[ist.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;
    final appearance = ref.watch(appearanceProvider);
    final ctrl = ref.read(appearanceProvider.notifier);
    final scheduledEvent = ref.watch(eventControllerProvider).scheduledEvent;
    final effectiveStyle = appearance.effectiveStyle(scheduledEvent);

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            s.md,
            s.xs,
            s.md,
            s.scrollBottomClearance,
          ),
          children: [
            Text('APP STYLE', style: t.caption),
            SizedBox(height: s.xs),
            Row(
              children: [
                Expanded(
                  child: _StylePreviewCard(
                    key: _regularCardKey,
                    title: 'Regular',
                    subtitle: 'Flame & Violet',
                    previewLabel: '₹1,170',
                    previewSub: '95% goal',
                    gradientStart: AppColors.regularDark.heroStart,
                    gradientEnd: AppColors.regularDark.heroEnd,
                    selected: effectiveStyle == ThemeStyle.regular,
                    enabled: true,
                    onTap: () {
                      _triggerRevealFromKey(_regularCardKey);
                      ctrl.setStyle(
                        ThemeStyle.regular,
                        scheduledEvent: scheduledEvent,
                      );
                    },
                  ),
                ),
                SizedBox(width: s.sm),
                Expanded(
                  child: scheduledEvent != null
                      ? _StylePreviewCard(
                          key: _eventCardKey,
                          title: scheduledEvent.name,
                          subtitle: _formatEventEnd(scheduledEvent.endsAtUtc),
                          previewLabel: scheduledEvent.greetingTitle,
                          previewSub: 'Seasonal effects',
                          gradientStart: scheduledEvent
                              .paletteFor(c.brightness)
                              .accentPrimary,
                          gradientEnd: scheduledEvent
                              .paletteFor(c.brightness)
                              .accentSecondary,
                          selected: effectiveStyle == ThemeStyle.event,
                          enabled: true,
                          onTap: () {
                            _triggerRevealFromKey(_eventCardKey);
                            ctrl.setStyle(
                              ThemeStyle.event,
                              scheduledEvent: scheduledEvent,
                            );
                          },
                        )
                      : _StylePreviewCard(
                          key: _eventCardKey,
                          title: 'Event Theme',
                          subtitle: 'Next event: coming soon',
                          previewLabel: 'Seasonal',
                          previewSub: 'Unlocks automatically',
                          gradientStart: c.surfaceRaised,
                          gradientEnd: c.outline,
                          selected: false,
                          enabled: false,
                          onTap: null,
                        ),
                ),
              ],
            ),
            SizedBox(height: s.lg),
            Text('COLOUR MODE', style: t.caption),
            SizedBox(height: s.xs),
            RkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RkSegmentedBar<ThemeMode>(
                    expanded: true,
                    selected: appearance.themeMode,
                    onChanged: ctrl.setThemeMode,
                    options: const [
                      RkSegmentOption(
                        value: ThemeMode.system,
                        label: 'System',
                        icon: AppIcons.systemMode,
                      ),
                      RkSegmentOption(
                        value: ThemeMode.light,
                        label: 'Light',
                        icon: AppIcons.sun,
                      ),
                      RkSegmentOption(
                        value: ThemeMode.dark,
                        label: 'Dark',
                        icon: AppIcons.moon,
                      ),
                    ],
                  ),
                  SizedBox(height: s.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(AppIcons.sun, color: c.warningInk),
                    title: Text('High contrast (sunlight)', style: t.body),
                    subtitle: Text(
                      'Stronger borders and dark text for bright midday rides',
                      style: t.caption,
                    ),
                    value: appearance.highContrast,
                    onChanged: ctrl.setHighContrast,
                  ),
                ],
              ),
            ),
            SizedBox(height: s.lg),
            Text('ANIMATIONS & RIDE BUDDY', style: t.caption),
            SizedBox(height: s.xs),
            RkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Animation level', style: t.label),
                  SizedBox(height: s.xs),
                  RkSegmentedBar<AnimationTier>(
                    expanded: true,
                    selected: appearance.animationTier,
                    onChanged: ctrl.setAnimationTier,
                    options: const [
                      RkSegmentOption(value: AnimationTier.full, label: 'Full'),
                      RkSegmentOption(
                        value: AnimationTier.balanced,
                        label: 'Balanced',
                      ),
                      RkSegmentOption(
                        value: AnimationTier.minimal,
                        label: 'Minimal',
                      ),
                    ],
                  ),
                  SizedBox(height: s.sm),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(AppIcons.bike, color: c.violet),
                    title: Text('Ride buddy on Home', style: t.body),
                    subtitle: Text(
                      'Small bike rider pops in at calm moments to say hi',
                      style: t.caption,
                    ),
                    value: appearance.rideBuddyEnabled,
                    onChanged: ctrl.setRideBuddyEnabled,
                  ),
                  if (appearance.rideBuddyEnabled) ...[
                    SizedBox(height: s.xxs),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Buddy frequency', style: t.label),
                        SizedBox(height: s.xs),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: RideBuddyFrequency.values.map((freq) {
                            return RkChip(
                              label: freq.label,
                              selected: appearance.rideBuddyFrequency == freq,
                              onTap: () => ctrl.setRideBuddyFrequency(freq),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                    SizedBox(height: s.xs),
                  ],
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      appearance.soundsEnabled
                          ? AppIcons.soundOn
                          : AppIcons.soundOff,
                      color: c.aquaInk,
                    ),
                    title: Text('Festive & celebration sounds', style: t.body),
                    subtitle: Text(
                      'Off by default; plays softly when unmuted',
                      style: t.caption,
                    ),
                    value: appearance.soundsEnabled,
                    onChanged: (v) => ctrl.setSoundsEnabled(
                      v,
                      scheduledEvent: scheduledEvent,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(AppIcons.haptics, color: c.flameInk),
                    title: Text('Haptic feedback', style: t.body),
                    subtitle: Text(
                      'Light tap feedback on keypad, saves, and goals',
                      style: t.caption,
                    ),
                    value: appearance.hapticsEnabled,
                    onChanged: ctrl.setHapticsEnabled,
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(AppIcons.trophy, color: c.goldInk),
                    title: Text('Celebration popups', style: t.body),
                    subtitle: Text(
                      'Show milestone confetti (max 1 big popup/day)',
                      style: t.caption,
                    ),
                    value: appearance.celebrationsEnabled,
                    onChanged: ctrl.setCelebrationsEnabled,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StylePreviewCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String previewLabel;
  final String previewSub;
  final Color gradientStart;
  final Color gradientEnd;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  const _StylePreviewCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.previewLabel,
    required this.previewSub,
    required this.gradientStart,
    required this.gradientEnd,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    return Semantics(
      button: enabled,
      selected: selected,
      label: '$title style, $subtitle',
      child: Opacity(
        opacity: enabled ? 1.0 : 0.65,
        child: RkCard(
          padding: const EdgeInsets.all(11),
          borderColor: selected ? c.violet : c.outline,
          onTap: enabled ? onTap : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 64,
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: r.smRadius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [gradientStart, gradientEnd],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      previewLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(
                        color: enabled ? c.heroText : c.textPrimary,
                      ),
                    ),
                    Text(
                      previewSub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(
                        color: enabled ? c.heroText : c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.label,
                  ),
                  if (selected)
                    const RkBadge(label: 'Active', tone: RkBadgeTone.violet),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
