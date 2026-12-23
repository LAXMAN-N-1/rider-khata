import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/appearance_controller.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/achievements/data/achievements_repository.dart';
import 'package:rider_khata/features/achievements/providers/achievements_provider.dart';
import 'package:rider_khata/features/achievements/ui/celebration_overlay.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

class AchievementsScreen extends ConsumerStatefulWidget {
  final MilestoneShareCallback? onSharePng;

  const AchievementsScreen({super.key, this.onSharePng});

  @override
  ConsumerState<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  String _selectedCategory = 'all';

  static const _categories = <(String slug, String label)>[
    ('all', 'All'),
    ('goals', 'Goals'),
    ('records', 'Records'),
    ('efficiency', 'Efficiency'),
    ('consistency', 'Streaks'),
    ('volume', 'Volume'),
    ('targets', 'Targets'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final s = context.rkSpacing;
    final r = context.rkRadii;

    final listAsync = ref.watch(achievementsListProvider);
    final appearance = ref.watch(appearanceProvider);

    return Scaffold(
      appBar: AppBar(title: Text('Achievements & Badges', style: t.title)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(achievementsListProvider.future),
          child: listAsync.when(
            loading: () => ListView(
              padding: EdgeInsets.all(s.md),
              children: const [
                RkSkeletonCard(),
                SizedBox(height: 12),
                RkSkeletonCard(),
              ],
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: EdgeInsets.all(s.lg),
                child: RkEmptyState(
                  icon: AppIcons.alert,
                  isError: true,
                  title: 'Could not load badges',
                  message: err.toString(),
                  actionLabel: AppStrings.retry,
                  onAction: () => ref.invalidate(achievementsListProvider),
                ),
              ),
            ),
            data: (items) {
              final unlockedCount = items.where((i) => i.unlocked).length;
              final filtered = _selectedCategory == 'all'
                  ? items
                  : items
                        .where((i) => i.category == _selectedCategory)
                        .toList();

              return ListView(
                padding: EdgeInsets.fromLTRB(s.md, s.xs, s.md, s.xl),
                children: [
                  RkCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: c.gold.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                AppIcons.trophy,
                                color: c.goldInk,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$unlockedCount of ${items.length} unlocked',
                                    style: t.subtitle,
                                  ),
                                  Text(
                                    unlockedCount == items.length
                                        ? 'Every milestone unlocked!'
                                        : 'Server-verified from your shifts & goals',
                                    style: t.caption,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: r.pillRadius,
                          child: LinearProgressIndicator(
                            minHeight: 8,
                            value: items.isEmpty
                                ? 0
                                : unlockedCount / items.length,
                            backgroundColor: c.surfaceRaised,
                            color: c.gold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text('Celebration popups', style: t.body),
                          subtitle: Text(
                            'Capped at 1 big celebration per day',
                            style: t.caption,
                          ),
                          value: appearance.celebrationsEnabled,
                          onChanged: (v) => ref
                              .read(appearanceProvider.notifier)
                              .setCelebrationsEnabled(v),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: s.md),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: RkChip(
                            label: cat.$2,
                            selected: _selectedCategory == cat.$1,
                            onTap: () =>
                                setState(() => _selectedCategory = cat.$1),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  SizedBox(height: s.md),
                  if (filtered.isEmpty)
                    const RkEmptyState(
                      icon: AppIcons.trophy,
                      title: 'No badges in this category',
                      message:
                          'Pick another category to inspect your progress.',
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth > 540 ? 3 : 2;
                        const gap = 10.0;
                        final cardW =
                            (constraints.maxWidth - gap * (cols - 1)) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: filtered.map((item) {
                            return SizedBox(
                              width: cardW,
                              child: _BadgeGridCard(
                                item: item,
                                onTap: () => _openBadgeDetail(context, item),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _openBadgeDetail(
    BuildContext context,
    AchievementItem item,
  ) async {
    final user = ref.read(authProvider).user;
    final shareKey = GlobalKey();
    await showRkSheet<void>(
      context: context,
      builder: (ctx) {
        final c = ctx.rkColors;
        final t = ctx.rkType;
        return RkSheet(
          title: item.title,
          subtitle: item.unlocked ? 'Unlocked' : 'In progress',
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (item.unlocked) ...[
                  RepaintBoundary(
                    key: shareKey,
                    child: MilestoneShareCard(
                      item: item,
                      riderName: user?.name ?? 'Rider',
                      zomatoId: user?.zomatoId ?? '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  RkButton(
                    label: 'Share Milestone Card',
                    icon: AppIcons.share,
                    onPressed: () => shareMilestoneCard(
                      boundaryKey: shareKey,
                      item: item,
                      customShareHandler: widget.onSharePng,
                    ),
                  ),
                ] else ...[
                  Text(item.description, style: t.body),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    minHeight: 8,
                    value: (item.progressPercent / 100.0).clamp(0.0, 1.0),
                    backgroundColor: c.surfaceRaised,
                    color: c.violet,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${item.currentValue} / ${item.targetValue} ${item.unit}'
                        .trim(),
                    style: t.label.copyWith(color: c.textMuted),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BadgeGridCard extends StatelessWidget {
  final AchievementItem item;
  final VoidCallback onTap;

  const _BadgeGridCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.rkColors;
    final t = context.rkType;
    final r = context.rkRadii;

    return RkCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: item.unlocked ? c.gold.withValues(alpha: 0.65) : c.outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: item.unlocked
                      ? c.gold.withValues(alpha: 0.16)
                      : c.surfaceRaised,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AppIcons.forAchievement(item.iconKey),
                  size: 19,
                  color: item.unlocked ? c.goldInk : c.textMuted,
                ),
              ),
              const Spacer(),
              RkBadge(
                label: item.unlocked
                    ? item.tier.slug.toUpperCase()
                    : '${item.progressPercent}%',
                tone: item.unlocked ? RkBadgeTone.warning : RkBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.title,
            style: t.label.copyWith(
              color: item.unlocked ? c.textPrimary : c.textMuted,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            item.description,
            style: t.caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (!item.unlocked) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: r.pillRadius,
              child: LinearProgressIndicator(
                minHeight: 5,
                value: (item.progressPercent / 100.0).clamp(0.0, 1.0),
                backgroundColor: c.surfaceRaised,
                color: c.violet,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
