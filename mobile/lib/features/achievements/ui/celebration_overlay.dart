import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/events/christmas/festive_feedback.dart';
import 'package:rider_khata/features/achievements/data/achievements_repository.dart';
import 'package:rider_khata/features/achievements/providers/achievements_provider.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

/// Captures a crisp PNG milestone card via [RenderRepaintBoundary] and invokes
/// offline-safe native sharing without requiring network connectivity.
typedef MilestoneShareCallback =
    Future<void> Function(Uint8List pngBytes, AchievementItem item);

/// Global overlay mounted inside [AppShell] presenting Small/Medium/Big
/// achievement celebrations cleanly one at a time.
class CelebrationHostOverlay extends ConsumerWidget {
  final MilestoneShareCallback? onSharePng;

  const CelebrationHostOverlay({super.key, this.onSharePng});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(celebrationQueueProvider).active;
    if (active == null) return const SizedBox.shrink();

    final appearance = ref.watch(appearanceProvider);
    if (!appearance.celebrationsEnabled) return const SizedBox.shrink();

    final reduce =
        MediaQuery.disableAnimationsOf(context) ||
        appearance.animationTier == AnimationTier.minimal;

    switch (active.tier) {
      case AchievementTier.small:
        return _SmallCelebrationToast(
          key: ValueKey('cel_small_${active.key}'),
          item: active,
          reduceMotion: reduce,
          hapticsEnabled: appearance.hapticsEnabled,
          onDone: () =>
              ref.read(celebrationQueueProvider.notifier).dismissActive(),
        );
      case AchievementTier.medium:
        return _MediumCheerModal(
          key: ValueKey('cel_med_${active.key}'),
          item: active,
          reduceMotion: reduce,
          hapticsEnabled: appearance.hapticsEnabled,
          soundsEnabled: appearance.soundsEnabled,
          onDismiss: () =>
              ref.read(celebrationQueueProvider.notifier).dismissActive(),
        );
      case AchievementTier.big:
        final riderName = ref.read(authProvider).user?.name ?? 'Rider';
        final zomatoId = ref.read(authProvider).user?.zomatoId ?? '';
        return _BigCelebrationOverlay(
          key: ValueKey('cel_big_${active.key}'),
          item: active,
          riderName: riderName,
          zomatoId: zomatoId,
          reduceMotion: reduce,
          hapticsEnabled: appearance.hapticsEnabled,
          soundsEnabled: appearance.soundsEnabled,
          onSharePng: onSharePng,
          onDismiss: () =>
              ref.read(celebrationQueueProvider.notifier).dismissActive(),
        );
    }
  }
}

class _SmallCelebrationToast extends StatefulWidget {
  final AchievementItem item;
  final bool reduceMotion;
  final bool hapticsEnabled;
  final VoidCallback onDone;

  const _SmallCelebrationToast({
    super.key,
    required this.item,
    required this.reduceMotion,
    required this.hapticsEnabled,
    required this.onDone,
  });

  @override
  State<_SmallCelebrationToast> createState() => _SmallCelebrationToastState();
}

class _SmallCelebrationToastState extends State<_SmallCelebrationToast> {
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    if (widget.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _autoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final shadows = context.rkShadows;

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: widget.onDone,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  borderRadius: r.mdRadius,
                  border: Border.all(
                    color: c.gold.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                  boxShadow: shadows.card,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c.gold.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        AppIcons.forAchievement(widget.item.iconKey),
                        size: 18,
                        color: c.goldInk,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.item.title, style: t.label),
                          Text(
                            widget.item.description,
                            style: t.caption,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: AppStrings.cancel,
                      onPressed: widget.onDone,
                      icon: Icon(AppIcons.close, size: 16, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MediumCheerModal extends StatefulWidget {
  final AchievementItem item;
  final bool reduceMotion;
  final bool hapticsEnabled;
  final bool soundsEnabled;
  final VoidCallback onDismiss;

  const _MediumCheerModal({
    super.key,
    required this.item,
    required this.reduceMotion,
    required this.hapticsEnabled,
    required this.soundsEnabled,
    required this.onDismiss,
  });

  @override
  State<_MediumCheerModal> createState() => _MediumCheerModalState();
}

class _MediumCheerModalState extends State<_MediumCheerModal> {
  @override
  void initState() {
    super.initState();
    if (widget.hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (widget.soundsEnabled) {
      unawaited(playGentleFestiveJingle(enabled: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    return ColoredBox(
      color: c.bg.withValues(alpha: 0.65),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: r.lgRadius,
              border: Border.all(color: c.gold.withValues(alpha: 0.55)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const VectorScooterMascotRenderer().build(
                      context,
                      state: const MascotState(pose: MascotPose.celebrating),
                      size: const Size(84, 62),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const RkBadge(
                            label: 'Milestone unlocked',
                            tone: RkBadgeTone.warning,
                            icon: AppIcons.award,
                          ),
                          const SizedBox(height: 6),
                          Text(widget.item.title, style: t.title),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.item.description,
                  style: t.body.copyWith(color: c.textMuted),
                ),
                const SizedBox(height: 16),
                RkButton(
                  label: 'Nice!',
                  icon: AppIcons.check,
                  onPressed: widget.onDismiss,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BigCelebrationOverlay extends StatefulWidget {
  final AchievementItem item;
  final String riderName;
  final String zomatoId;
  final bool reduceMotion;
  final bool hapticsEnabled;
  final bool soundsEnabled;
  final MilestoneShareCallback? onSharePng;
  final VoidCallback onDismiss;

  const _BigCelebrationOverlay({
    super.key,
    required this.item,
    required this.riderName,
    required this.zomatoId,
    required this.reduceMotion,
    required this.hapticsEnabled,
    required this.soundsEnabled,
    this.onSharePng,
    required this.onDismiss,
  });

  @override
  State<_BigCelebrationOverlay> createState() => _BigCelebrationOverlayState();
}

class _BigCelebrationOverlayState extends State<_BigCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confettiCtrl;
  final GlobalKey _shareCardKey = GlobalKey();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (!widget.reduceMotion) {
      _confettiCtrl.repeat();
    }
    if (widget.hapticsEnabled) {
      HapticFeedback.heavyImpact();
    }
    if (widget.soundsEnabled) {
      unawaited(playGentleFestiveJingle(enabled: true));
    }
  }

  @override
  void dispose() {
    _confettiCtrl.dispose();
    super.dispose();
  }

  Future<void> _shareMilestone() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await shareMilestoneCard(
        boundaryKey: _shareCardKey,
        item: widget.item,
        customShareHandler: widget.onSharePng,
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    return Material(
      color: c.bg.withValues(alpha: 0.92),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!widget.reduceMotion)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiCtrl,
                builder: (context, _) => CustomPaint(
                  painter: _ConfettiBurstPainter(
                    progress: _confettiCtrl.value,
                    colors: [c.gold, c.flame, c.violet, c.aqua, c.income],
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RepaintBoundary(
                      key: _shareCardKey,
                      child: MilestoneShareCard(
                        item: widget.item,
                        riderName: widget.riderName,
                        zomatoId: widget.zomatoId,
                      ),
                    ),
                    const SizedBox(height: 18),
                    RkButton(
                      label: _sharing
                          ? 'Preparing card...'
                          : 'Share Milestone Card',
                      icon: AppIcons.share,
                      variant: RkButtonVariant.calm,
                      onPressed: _sharing ? null : _shareMilestone,
                    ),
                    const SizedBox(height: 10),
                    RkButton(
                      label: 'Keep Riding',
                      icon: AppIcons.check,
                      onPressed: widget.onDismiss,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Works offline • Badges stay in Profile > Achievements',
                      textAlign: TextAlign.center,
                      style: t.caption.copyWith(color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            right: 12,
            child: IconButton(
              tooltip: AppStrings.cancel,
              style: IconButton.styleFrom(
                backgroundColor: c.surfaceRaised,
                shape: RoundedRectangleBorder(borderRadius: r.pillRadius),
              ),
              onPressed: widget.onDismiss,
              icon: Icon(AppIcons.close, color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp brand-token Share Card rendered cleanly to PNG via [RepaintBoundary].
class MilestoneShareCard extends StatelessWidget {
  final AchievementItem item;
  final String riderName;
  final String zomatoId;

  const MilestoneShareCard({
    super.key,
    required this.item,
    required this.riderName,
    required this.zomatoId,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;
    final first = riderName.trim().isEmpty
        ? 'Rider'
        : riderName.trim().split(RegExp(r'\s+')).first;
    final statBadge = _formatMetaStat(item);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.heroStart, c.heroEnd],
        ),
        borderRadius: r.xlRadius,
        border: Border.all(color: c.gold.withValues(alpha: 0.7), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: c.heroScrim,
                  borderRadius: r.pillRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(AppIcons.award, size: 14, color: c.gold),
                    const SizedBox(width: 6),
                    Text(
                      AppStrings.appName.toUpperCase(),
                      style: t.caption.copyWith(
                        color: c.heroText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.gold,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AppIcons.forAchievement(item.iconKey),
                  color: c.bg,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            item.title,
            style: t.display.copyWith(fontSize: 28, color: c.heroText),
          ),
          const SizedBox(height: 6),
          Text(
            item.description,
            style: t.body.copyWith(color: c.heroText.withValues(alpha: 0.9)),
          ),
          if (statBadge != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: c.heroScrim,
                borderRadius: r.mdRadius,
              ),
              child: Text(statBadge, style: t.subtitle.copyWith(color: c.gold)),
            ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.heroScrim,
              borderRadius: r.mdRadius,
            ),
            child: Row(
              children: [
                Icon(AppIcons.bike, size: 18, color: c.heroText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    zomatoId.isNotEmpty ? '$first • $zomatoId' : first,
                    style: t.label.copyWith(color: c.heroText),
                  ),
                ),
                Text('Milestone', style: t.caption.copyWith(color: c.gold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _formatMetaStat(AchievementItem item) {
    final m = item.metadata;
    if (m['earnings'] != null) {
      final paise = MoneyFormatter.parsePaise(m['earnings'].toString());
      return '${MoneyFormatter.formatInr(paise)} earned';
    }
    if (m['mileage'] != null) return '${m['mileage']} km/l';
    if (m['orders'] != null) return '${m['orders']} orders';
    if (m['km'] != null) return '${m['km']} km';
    if (m['days'] != null) return '${m['days']}-day streak';
    if (m['target_name'] != null) return '${m['target_name']}';
    return null;
  }
}

/// Captures [boundaryKey] into crisp PNG bytes and opens the system share sheet.
Future<Uint8List?> shareMilestoneCard({
  required GlobalKey boundaryKey,
  required AchievementItem item,
  MilestoneShareCallback? customShareHandler,
}) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) return null;

  final img = await boundary.toImage(pixelRatio: 2.5);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  if (data == null) return null;
  final pngBytes = data.buffer.asUint8List();

  if (customShareHandler != null) {
    await customShareHandler(pngBytes, item);
    return pngBytes;
  }

  final doc = pw.Document();
  final pwImg = pw.MemoryImage(pngBytes);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => pw.Center(child: pw.Image(pwImg)),
    ),
  );
  final pdfBytes = await doc.save();
  await Printing.sharePdf(
    bytes: pdfBytes,
    filename: 'rider-khata-${item.key}.pdf',
  );
  return pngBytes;
}

class _ConfettiBurstPainter extends CustomPainter {
  final double progress;
  final List<Color> colors;

  const _ConfettiBurstPainter({required this.progress, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 28; i++) {
      final seed = i * 37.0;
      final startX = ((seed * 23) % 100) / 100.0 * size.width;
      final speed = 0.65 + (i % 4) * 0.2;
      final y = ((progress * speed + (i * 0.09)) % 1.15) * size.height - 20;
      final x = startX + math.sin(progress * math.pi * 4 + i) * 18;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: 0.72);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * math.pi * 2 + i * 0.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -2.5, 8, 5),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiBurstPainter old) =>
      old.progress != progress;
}
