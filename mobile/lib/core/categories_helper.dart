import 'package:flutter/material.dart';

import 'package:rider_khata/core/api/generated_models.dart';

class CategoryStyle {
  final String slug;
  final String name;
  final IconData icon;
  final Color color;

  const CategoryStyle({
    required this.slug,
    required this.name,
    required this.icon,
    required this.color,
  });
}

class CategoriesHelper {
  CategoriesHelper._();

  static const List<CategoryOut> fallbackCategories = [
    CategoryOut(
      id: 'default-petrol',
      slug: 'petrol',
      name: 'Petrol',
      icon: 'local_gas_station',
      color: '#E23744',
      sortOrder: 0,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-food',
      slug: 'food',
      name: 'Food',
      icon: 'restaurant',
      color: '#F59E0B',
      sortOrder: 1,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-bike-repair',
      slug: 'bike_repair',
      name: 'Bike Repair',
      icon: 'build',
      color: '#3B82F6',
      sortOrder: 2,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-recharge',
      slug: 'recharge',
      name: 'Recharge',
      icon: 'phone_android',
      color: '#8B5CF6',
      sortOrder: 3,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-rent',
      slug: 'rent',
      name: 'Rent',
      icon: 'home',
      color: '#14B8A6',
      sortOrder: 4,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-emi',
      slug: 'emi',
      name: 'EMI',
      icon: 'account_balance',
      color: '#EC4899',
      sortOrder: 5,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-other',
      slug: 'other',
      name: 'Other',
      icon: 'category',
      color: '#6B7280',
      sortOrder: 6,
      isDefault: true,
      createdAt: '',
    ),
  ];

  static List<CategoryOut> effectiveCategories(AppConfigOut? config) {
    if (config != null && config.categories.isNotEmpty) {
      return config.categories;
    }
    return fallbackCategories;
  }

  static CategoryStyle styleFor(String slug, AppConfigOut? config) {
    final list = effectiveCategories(config);
    final match = list.where((c) => c.slug == slug).firstOrNull;
    if (match != null) {
      return CategoryStyle(
        slug: match.slug,
        name: match.name,
        icon: iconForName(match.icon),
        color: parseHexColor(match.color),
      );
    }
    return CategoryStyle(
      slug: slug,
      name: slug.replaceAll('_', ' '),
      icon: Icons.category_outlined,
      color: const Color(0xFF6B7280),
    );
  }

  static IconData iconForName(String iconName) {
    return switch (iconName) {
      'local_gas_station' => Icons.local_gas_station_outlined,
      'restaurant' => Icons.restaurant_outlined,
      'build' => Icons.build_outlined,
      'phone_android' => Icons.phone_android_outlined,
      'home' => Icons.home_outlined,
      'account_balance' => Icons.account_balance_outlined,
      'local_parking' => Icons.local_parking_outlined,
      _ => Icons.category_outlined,
    };
  }

  static Color parseHexColor(String hex) {
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    }
    return const Color(0xFF6B7280);
  }
}
