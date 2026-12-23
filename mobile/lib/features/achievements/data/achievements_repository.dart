import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

enum AchievementTier {
  small('small'),
  medium('medium'),
  big('big');

  final String slug;
  const AchievementTier(this.slug);

  static AchievementTier fromSlug(String? slug) {
    return AchievementTier.values.firstWhere(
      (v) => v.slug == slug,
      orElse: () => AchievementTier.small,
    );
  }
}

class AchievementItem {
  final String? id;
  final String key;
  final String title;
  final String description;
  final AchievementTier tier;
  final String category;
  final String iconKey;
  final bool unlocked;
  final String? earnedAt;
  final String? seenAt;
  final int currentValue;
  final int targetValue;
  final int progressPercent;
  final String unit;
  final Map<String, dynamic> metadata;

  const AchievementItem({
    this.id,
    required this.key,
    required this.title,
    required this.description,
    required this.tier,
    required this.category,
    required this.iconKey,
    required this.unlocked,
    this.earnedAt,
    this.seenAt,
    required this.currentValue,
    required this.targetValue,
    required this.progressPercent,
    this.unit = '',
    this.metadata = const {},
  });

  factory AchievementItem.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    return AchievementItem(
      id: json['id']?.toString(),
      key: json['key']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      tier: AchievementTier.fromSlug(json['tier']?.toString()),
      category: json['category']?.toString() ?? 'general',
      iconKey: json['icon_key']?.toString() ?? 'trophy',
      unlocked: json['unlocked'] as bool? ?? false,
      earnedAt: json['earned_at']?.toString(),
      seenAt: json['seen_at']?.toString(),
      currentValue: (json['current_value'] as num?)?.toInt() ?? 0,
      targetValue: (json['target_value'] as num?)?.toInt() ?? 1,
      progressPercent: (json['progress_percent'] as num?)?.toInt() ?? 0,
      unit: json['unit']?.toString() ?? '',
      metadata: rawMeta is Map<String, dynamic> ? rawMeta : const {},
    );
  }
}

class AchievementsRepository {
  final ApiClient _client;
  AchievementsRepository(this._client);

  Future<List<AchievementItem>> listAll() async {
    try {
      final res = await _client.dio.get<List<dynamic>>(ApiPaths.achievements);
      final rows = res.data ?? const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(AchievementItem.fromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<AchievementItem>> listPending() async {
    try {
      final res = await _client.dio.get<List<dynamic>>(
        '${ApiPaths.achievements}/pending',
      );
      final rows = res.data ?? const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(AchievementItem.fromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AchievementItem> markSeen(String achievementId) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.achievements}/$achievementId/seen',
      );
      return AchievementItem.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final achievementsRepositoryProvider = Provider<AchievementsRepository>((ref) {
  return AchievementsRepository(ref.read(apiClientProvider));
});
