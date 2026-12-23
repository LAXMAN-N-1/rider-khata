import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/design/preview/v2_preview_fixture.dart';
import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/event_theme.dart';

/// Self-contained interactive component catalog so every Design System v2 token,
/// `Rk*` widget, keypad state, and motion preset can be reviewed on-device.
class WidgetbookApp extends StatefulWidget {
  const WidgetbookApp({super.key});

  @override
  State<WidgetbookApp> createState() => _WidgetbookAppState();
}

class _WidgetbookAppState extends State<WidgetbookApp> {
  Brightness _brightness = Brightness.dark;
  bool _useEventStyle = false;
  bool _highContrast = false;
  bool _largeScale = false;
  AnimationTier _tier = AnimationTier.balanced;
  int _selectedNav = 0;
  int _chipPeriod = 0;
  int _heroCounterPaise = V2PreviewFixture.todayNetPaise;

  final _payoutCtrl = TextEditingController(text: '118');
  final _kmCtrl = TextEditingController(
    text: V2PreviewFixture.addOrderPickupExpr,
  );
  final _payoutFocus = FocusNode();
  final _kmFocus = FocusNode();
  bool _focusKm = true;
  String? _lastKeypadAction;

  @override
  void dispose() {
    _payoutCtrl.dispose();
    _kmCtrl.dispose();
    _payoutFocus.dispose();
    _kmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final EventTheme? event = _useEventStyle ? christmas2026Event : null;
    final theme = AppThemeBuilder.build(
      brightness: _brightness,
      event: event,
      highContrast: _highContrast,
      animationTier: _tier,
    );

    return MaterialApp(
      title: 'Rider Khata Widgetbook',
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(_largeScale ? 1.3 : 1.0),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: _WidgetbookCatalogBody(
        brightness: _brightness,
        useEventStyle: _useEventStyle,
        highContrast: _highContrast,
        largeScale: _largeScale,
        tier: _tier,
        selectedNav: _selectedNav,
        chipPeriod: _chipPeriod,
        heroCounterPaise: _heroCounterPaise,
        payoutCtrl: _payoutCtrl,
        kmCtrl: _kmCtrl,
        payoutFocus: _payoutFocus,
        kmFocus: _kmFocus,
        focusKm: _focusKm,
        lastKeypadAction: _lastKeypadAction,
        onToggleBrightness: (b) => setState(() => _brightness = b),
        onToggleEvent: (v) => setState(() => _useEventStyle = v),
        onToggleHighContrast: (v) => setState(() => _highContrast = v),
        onToggleLargeScale: (v) => setState(() => _largeScale = v),
        onTierChanged: (t) => setState(() => _tier = t),
        onNavTap: (i) => setState(() => _selectedNav = i),
        onPeriodChanged: (p) => setState(() {
          _chipPeriod = p;
          _heroCounterPaise = p == 0
              ? V2PreviewFixture.todayNetPaise
              : V2PreviewFixture.weekTotalPaise;
        }),
        onFocusField: (isKm) => setState(() => _focusKm = isKm),
        onKeypadAction: (msg) => setState(() => _lastKeypadAction = msg),
      ),
    );
  }
}

class _WidgetbookCatalogBody extends StatelessWidget {
  final Brightness brightness;
  final bool useEventStyle;
  final bool highContrast;
  final bool largeScale;
  final AnimationTier tier;
  final int selectedNav;
  final int chipPeriod;
  final int heroCounterPaise;
  final TextEditingController payoutCtrl;
  final TextEditingController kmCtrl;
  final FocusNode payoutFocus;
  final FocusNode kmFocus;
  final bool focusKm;
  final String? lastKeypadAction;
  final ValueChanged<Brightness> onToggleBrightness;
  final ValueChanged<bool> onToggleEvent;
  final ValueChanged<bool> onToggleHighContrast;
  final ValueChanged<bool> onToggleLargeScale;
  final ValueChanged<AnimationTier> onTierChanged;
  final ValueChanged<int> onNavTap;
  final ValueChanged<int> onPeriodChanged;
  final ValueChanged<bool> onFocusField;
  final ValueChanged<String> onKeypadAction;

  const _WidgetbookCatalogBody({
    required this.brightness,
    required this.useEventStyle,
    required this.highContrast,
    required this.largeScale,
    required this.tier,
    required this.selectedNav,
    required this.chipPeriod,
    required this.heroCounterPaise,
    required this.payoutCtrl,
    required this.kmCtrl,
    required this.payoutFocus,
    required this.kmFocus,
    required this.focusKm,
    required this.lastKeypadAction,
    required this.onToggleBrightness,
    required this.onToggleEvent,
    required this.onToggleHighContrast,
    required this.onToggleLargeScale,
    required this.onTierChanged,
    required this.onNavTap,
    required this.onPeriodChanged,
    required this.onFocusField,
    required this.onKeypadAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;

    return Scaffold(
      appBar: AppBar(title: const Text('Design System v2 Catalog')),
      bottomNavigationBar: RkNavBar(
        currentIndex: selectedNav,
        onTap: onNavTap,
        destinations: const [
          RkNavDestination(icon: AppIcons.home, label: 'Home'),
          RkNavDestination(icon: AppIcons.earnings, label: 'Earnings'),
          RkNavDestination(icon: AppIcons.spends, label: 'Spends'),
          RkNavDestination(icon: AppIcons.targets, label: 'Targets'),
          RkNavDestination(icon: AppIcons.profile, label: 'Profile'),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(s.md, s.xs, s.md, s.scrollBottomClearance),
        children: [
          RkCard(
            raised: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('LIVE THEME KNOBS', style: t.caption),
                SizedBox(height: s.xs),
                RkSegmentedBar<Brightness>(
                  expanded: true,
                  selected: brightness,
                  onChanged: onToggleBrightness,
                  options: const [
                    RkSegmentOption(
                      value: Brightness.light,
                      label: 'Light',
                      icon: AppIcons.sun,
                    ),
                    RkSegmentOption(
                      value: Brightness.dark,
                      label: 'Dark',
                      icon: AppIcons.moon,
                    ),
                  ],
                ),
                SizedBox(height: s.xs),
                RkSegmentedBar<AnimationTier>(
                  expanded: true,
                  selected: tier,
                  onChanged: onTierChanged,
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
                SizedBox(height: s.xs),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    RkChip(
                      label: 'Christmas Style',
                      icon: AppIcons.sparkles,
                      selected: useEventStyle,
                      onTap: () => onToggleEvent(!useEventStyle),
                    ),
                    RkChip(
                      label: 'High Contrast',
                      icon: AppIcons.sun,
                      selected: highContrast,
                      onTap: () => onToggleHighContrast(!highContrast),
                    ),
                    RkChip(
                      label: 'Scale 1.3x',
                      icon: AppIcons.show,
                      selected: largeScale,
                      onTap: () => onToggleLargeScale(!largeScale),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: s.md),
          HeroGradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RkSegmentedBar<int>(
                  onHeroGradient: true,
                  selected: chipPeriod,
                  onChanged: onPeriodChanged,
                  options: const [
                    RkSegmentOption(value: 0, label: 'Today'),
                    RkSegmentOption(value: 1, label: 'Week'),
                  ],
                ),
                SizedBox(height: s.sm),
                Text(
                  chipPeriod == 0
                      ? 'Net Profit Today'
                      : V2PreviewFixture.weekPeriodLabel,
                  style: t.label.copyWith(color: c.heroText),
                ),
                RkAnimatedNumber(
                  value: heroCounterPaise,
                  formatter: MoneyFormatter.formatInr,
                  style: t.tabularHero.copyWith(color: c.heroText),
                ),
              ],
            ),
          ),
          SizedBox(height: s.md),
          Text('BUTTON SEMANTICS', style: t.caption),
          SizedBox(height: s.xs),
          RkCard(
            child: Column(
              children: [
                RkButton(
                  label: 'Save Entry (Flame CTA)',
                  icon: AppIcons.check,
                  onPressed: () => onKeypadAction('Saved'),
                ),
                SizedBox(height: s.xs),
                RkButton(
                  label: 'End Duty (Calm Violet)',
                  variant: RkButtonVariant.calm,
                  icon: AppIcons.bike,
                  onPressed: () => onKeypadAction('End duty tapped'),
                ),
                SizedBox(height: s.xs),
                RkButton(
                  label: 'Same as last (Outline)',
                  variant: RkButtonVariant.outline,
                  icon: AppIcons.repeat,
                  onPressed: () => onKeypadAction('Same as last tapped'),
                ),
                SizedBox(height: s.xs),
                RkButton(
                  label: 'Delete account (Crimson Outline)',
                  variant: RkButtonVariant.destructive,
                  icon: AppIcons.delete,
                  onPressed: () => onKeypadAction('Delete confirm'),
                ),
              ],
            ),
          ),
          SizedBox(height: s.md),
          Text('BADGES, CHART & SWIPE ROW', style: t.caption),
          SizedBox(height: s.xs),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              RkBadge(
                label: 'Matched',
                tone: RkBadgeTone.income,
                icon: AppIcons.check,
              ),
              RkBadge(
                label: '3-day streak',
                tone: RkBadgeTone.flame,
                icon: AppIcons.flame,
              ),
              RkBadge(
                label: '4/8 road milestones',
                tone: RkBadgeTone.gold,
                icon: AppIcons.award,
              ),
              RkBadge(
                label: 'Behind',
                tone: RkBadgeTone.warning,
                icon: AppIcons.alert,
              ),
            ],
          ),
          SizedBox(height: s.sm),
          RkCard(
            child: SizedBox(
              height: 150,
              child: BarChart(
                BarChartData(
                  gridData: RkChartTheme.grid(c),
                  borderData: RkChartTheme.border(),
                  barTouchData: BarTouchData(
                    touchTooltipData: RkChartTheme.tooltip(c, t),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (idx, _) {
                          final i = idx.toInt();
                          if (i < 0 || i >= V2PreviewFixture.weekDays.length) {
                            return const SizedBox.shrink();
                          }
                          final day = V2PreviewFixture.weekDays[i];
                          return Text(
                            day.shortDay,
                            style: t.caption.copyWith(
                              color: day.isToday ? c.violet : c.textMuted,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(V2PreviewFixture.weekDays.length, (
                    i,
                  ) {
                    final d = V2PreviewFixture.weekDays[i];
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        RkChartTheme.dayBarRod(
                          c: c,
                          y: (d.earningsPaise ?? 0) / 100.0,
                          isToday: d.isToday,
                          isFuture: d.isFuture,
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
          SizedBox(height: s.sm),
          RkListTile(
            title: 'Double Trip',
            subtitle: '7.4 km · ₹59/ord · ₹15.9/km',
            amountText: '+₹118',
            secondaryRightText: '+₹10 tip',
            amountColor: c.incomeInk,
            icon: AppIcons.parcel,
            iconColor: c.violet,
            badge: const RkBadge(label: 'x2', tone: RkBadgeTone.violet),
            onEdit: () => onKeypadAction('Edit tile'),
            onDelete: () => onKeypadAction('Delete tile'),
          ),
          SizedBox(height: s.md),
          Text(
            'CUSTOM RIDER KEYPAD (HARDWARE + TAP + CURSOR)',
            style: t.caption,
          ),
          SizedBox(height: s.xs),
          RkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RkInput(
                  controller: payoutCtrl,
                  focusNode: payoutFocus,
                  label: 'Trip payout (₹)',
                  prefixText: '₹ ',
                  onTap: () => onFocusField(false),
                ),
                SizedBox(height: s.xs),
                RkInput(
                  controller: kmCtrl,
                  focusNode: kmFocus,
                  label: 'Pickup (km)',
                  helperBadge: '= 3.5 km',
                  onTap: () => onFocusField(true),
                ),
                if (lastKeypadAction != null) ...[
                  SizedBox(height: s.xs),
                  Text('Action: $lastKeypadAction', style: t.caption),
                ],
                SizedBox(height: s.sm),
                RkKeypad(
                  activeController: focusKm ? kmCtrl : payoutCtrl,
                  allowPlus: focusKm,
                  onNext: () => onFocusField(!focusKm),
                  onDone: () => onKeypadAction('Done pressed'),
                  onSave: () => onKeypadAction(
                    'Saved ₹${payoutCtrl.text} / ${kmCtrl.text} km',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: s.md),
          const RkSkeletonCard(),
          SizedBox(height: s.sm),
          RkEmptyState(
            icon: AppIcons.bike,
            title: 'No orders logged yet',
            message: 'Log your first trip or tap Start Duty when you ride.',
            actionLabel: '+ Add First Order',
            onAction: () => onKeypadAction('Add order CTA'),
          ),
        ],
      ),
    );
  }
}
