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

  static const List<String> fallbackPalette = [
    '#E23744',
    '#F59E0B',
    '#3B82F6',
    '#8B5CF6',
    '#14B8A6',
    '#EC4899',
    '#6B7280',
    '#0EA5E9',
    '#1F9D55',
    '#F97316',
    '#6366F1',
    '#EF4444',
  ];

  static const List<String> fallbackIcons = [
    'local_gas_station',
    'restaurant',
    'build',
    'phone_android',
    'home',
    'account_balance',
    'category',
    'local_parking',
    'two_wheeler',
    'local_cafe',
    'fastfood',
    'shopping_bag',
    'medical_services',
    'flash_on',
    'wifi',
    'directions_car',
    'tire_repair',
    'water_drop',
    'cleaning_services',
    'receipt_long',
    'credit_card',
    'savings',
    'payments',
    'storefront',
    'work',
    'fitness_center',
    'smoking_rooms',
    'sports_motorsports',
    'umbrella',
    'volunteer_activism',
  ];

  static const List<CategoryOut> fallbackCategories = [
    CategoryOut(
      id: 'default-petrol',
      slug: 'petrol',
      systemKey: 'petrol',
      name: 'Petrol',
      icon: 'local_gas_station',
      iconKey: 'local_gas_station',
      color: '#E23744',
      sortOrder: 0,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-food',
      slug: 'food',
      systemKey: 'food',
      name: 'Food',
      icon: 'restaurant',
      iconKey: 'restaurant',
      color: '#F59E0B',
      sortOrder: 1,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-bike-repair',
      slug: 'bike_repair',
      systemKey: 'bike_repair',
      name: 'Bike Repair',
      icon: 'build',
      iconKey: 'build',
      color: '#3B82F6',
      sortOrder: 2,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-recharge',
      slug: 'recharge',
      systemKey: 'recharge',
      name: 'Recharge',
      icon: 'phone_android',
      iconKey: 'phone_android',
      color: '#8B5CF6',
      sortOrder: 3,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-rent',
      slug: 'rent',
      systemKey: 'rent',
      name: 'Rent',
      icon: 'home',
      iconKey: 'home',
      color: '#14B8A6',
      sortOrder: 4,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-emi',
      slug: 'emi',
      systemKey: 'emi',
      name: 'EMI',
      icon: 'account_balance',
      iconKey: 'account_balance',
      color: '#EC4899',
      sortOrder: 5,
      isDefault: true,
      createdAt: '',
    ),
    CategoryOut(
      id: 'default-other',
      slug: 'other',
      systemKey: 'other',
      name: 'Other',
      icon: 'category',
      iconKey: 'category',
      color: '#6B7280',
      sortOrder: 6,
      isDefault: true,
      createdAt: '',
    ),
  ];

  static List<CategoryOut> effectiveCategories(AppConfigOut? config) {
    final active = (config != null && config.categories.isNotEmpty)
        ? List<CategoryOut>.from(config.categories)
        : List<CategoryOut>.from(fallbackCategories);
    // Keep 'Other' at the end of picker chips while preserving custom sort order otherwise
    active.sort((a, b) {
      final aOther = a.systemKey == 'other' || a.slug == 'other';
      final bOther = b.systemKey == 'other' || b.slug == 'other';
      if (aOther != bOther) return aOther ? 1 : -1;
      return a.sortOrder.compareTo(b.sortOrder);
    });
    return active;
  }

  static List<String> effectivePalette(AppConfigOut? config) {
    if (config != null && config.categoryPalette.isNotEmpty) {
      return config.categoryPalette;
    }
    return fallbackPalette;
  }

  static List<String> effectiveIcons(AppConfigOut? config) {
    if (config != null && config.categoryIcons.isNotEmpty) {
      return config.categoryIcons;
    }
    return fallbackIcons;
  }

  static CategoryStyle styleFor(
    String slug,
    AppConfigOut? config, {
    String? categoryId,
    String? overrideName,
    String? overrideColor,
    String? overrideIcon,
  }) {
    final all = <CategoryOut>[
      ...(config?.categories ?? fallbackCategories),
      ...(config?.archivedCategories ?? const <CategoryOut>[]),
    ];
    CategoryOut? match;
    if (categoryId != null) {
      match = all.where((c) => c.id == categoryId).firstOrNull;
    }
    match ??= all.where((c) => c.slug == slug).firstOrNull;

    if (overrideName != null && overrideColor != null) {
      return CategoryStyle(
        slug: slug,
        name: overrideName,
        icon: iconForName(overrideIcon ?? match?.icon ?? 'category'),
        color: parseHexColor(overrideColor),
      );
    }

    if (match != null) {
      return CategoryStyle(
        slug: match.slug,
        name: overrideName ?? match.name,
        icon: iconForName(overrideIcon ?? match.icon),
        color: parseHexColor(overrideColor ?? match.color),
      );
    }

    return CategoryStyle(
      slug: slug,
      name: overrideName ?? slug.replaceAll('_', ' '),
      icon: iconForName(overrideIcon ?? 'category'),
      color: overrideColor != null ? parseHexColor(overrideColor) : const Color(0xFF6B7280),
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
      'two_wheeler' => Icons.two_wheeler_outlined,
      'local_cafe' => Icons.local_cafe_outlined,
      'fastfood' => Icons.fastfood_outlined,
      'shopping_bag' => Icons.shopping_bag_outlined,
      'medical_services' => Icons.medical_services_outlined,
      'flash_on' => Icons.flash_on_outlined,
      'wifi' => Icons.wifi_outlined,
      'directions_car' => Icons.directions_car_outlined,
      'tire_repair' => Icons.tire_repair_outlined,
      'water_drop' => Icons.water_drop_outlined,
      'cleaning_services' => Icons.cleaning_services_outlined,
      'receipt_long' => Icons.receipt_long_outlined,
      'credit_card' => Icons.credit_card_outlined,
      'savings' => Icons.savings_outlined,
      'payments' => Icons.payments_outlined,
      'storefront' => Icons.storefront_outlined,
      'work' => Icons.work_outlined,
      'fitness_center' => Icons.fitness_center_outlined,
      'smoking_rooms' => Icons.smoking_rooms_outlined,
      'sports_motorsports' => Icons.sports_motorsports_outlined,
      'umbrella' => Icons.umbrella_outlined,
      'volunteer_activism' => Icons.volunteer_activism_outlined,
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
