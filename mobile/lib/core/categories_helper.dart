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
    '#2563EB',
    '#8B5CF6',
    '#0D9488',
    '#EC4899',
    '#16A34A',
    '#EA580C',
    '#0284C7',
    '#4F46E5',
    '#65A30D',
    '#C026D3',
    '#D97706',
    '#059669',
    '#DC2626',
    '#7C3AED',
    '#0891B2',
    '#BE185D',
    '#78716C',
    '#475569',
  ];

  static const List<String> fallbackIcons = [
    'local_gas_station',
    'restaurant',
    'local_cafe',
    'shopping_cart',
    'build',
    'phone_android',
    'wifi',
    'home',
    'lightbulb',
    'account_balance',
    'shield',
    'medical_services',
    'content_cut',
    'shopping_bag',
    'volunteer_activism',
    'handshake',
    'movie',
    'directions_bus',
    'confirmation_number',
    'smoking_rooms',
    'card_giftcard',
    'menu_book',
    'local_florist',
    'category',
    'more_horiz',
    'local_parking',
    'two_wheeler',
    'fastfood',
    'flash_on',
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
    'sports_motorsports',
    'umbrella',
  ];

  static const List<SuggestedCategoryOut> fallbackSuggestedCategories = [
    SuggestedCategoryOut(slug: 'petrol', systemKey: 'petrol', name: 'Petrol', icon: 'local_gas_station', color: '#E23744'),
    SuggestedCategoryOut(slug: 'food', systemKey: 'food', name: 'Food', icon: 'restaurant', color: '#F59E0B'),
    SuggestedCategoryOut(slug: 'tea_snacks', name: 'Tea & Snacks', icon: 'local_cafe', color: '#D97706'),
    SuggestedCategoryOut(slug: 'groceries', name: 'Groceries', icon: 'shopping_cart', color: '#16A34A'),
    SuggestedCategoryOut(slug: 'bike_repair', systemKey: 'bike_repair', name: 'Bike Repair', icon: 'build', color: '#2563EB'),
    SuggestedCategoryOut(slug: 'recharge', systemKey: 'recharge', name: 'Recharge', icon: 'phone_android', color: '#8B5CF6'),
    SuggestedCategoryOut(slug: 'internet', name: 'Internet', icon: 'wifi', color: '#0284C7'),
    SuggestedCategoryOut(slug: 'rent', systemKey: 'rent', name: 'Rent', icon: 'home', color: '#0D9488'),
    SuggestedCategoryOut(slug: 'bills', name: 'Bills (Electricity & Water)', icon: 'lightbulb', color: '#EA580C'),
    SuggestedCategoryOut(slug: 'emi', systemKey: 'emi', name: 'EMI & Loans', icon: 'account_balance', color: '#EC4899'),
    SuggestedCategoryOut(slug: 'insurance_puc', name: 'Insurance & PUC', icon: 'shield', color: '#059669'),
    SuggestedCategoryOut(slug: 'medical', name: 'Medical', icon: 'medical_services', color: '#DC2626'),
    SuggestedCategoryOut(slug: 'haircut_care', name: 'Haircut & Care', icon: 'content_cut', color: '#7C3AED'),
    SuggestedCategoryOut(slug: 'shopping', name: 'Clothes & Shopping', icon: 'shopping_bag', color: '#C026D3'),
    SuggestedCategoryOut(slug: 'family_home', name: 'Family & Home', icon: 'volunteer_activism', color: '#BE185D'),
    SuggestedCategoryOut(slug: 'friends', name: 'Given to Friends', icon: 'handshake', color: '#4F46E5'),
    SuggestedCategoryOut(slug: 'movies_fun', name: 'Movies & Fun', icon: 'movie', color: '#0891B2'),
    SuggestedCategoryOut(slug: 'travel_bus', name: 'Travel & Bus', icon: 'directions_bus', color: '#65A30D'),
    SuggestedCategoryOut(slug: 'parking_challan', name: 'Parking & Challan', icon: 'confirmation_number', color: '#78716C'),
    SuggestedCategoryOut(slug: 'cigarette', name: 'Cigarette & Tobacco', icon: 'smoking_rooms', color: '#475569'),
    SuggestedCategoryOut(slug: 'gifts', name: 'Gifts', icon: 'card_giftcard', color: '#E23744'),
    SuggestedCategoryOut(slug: 'education', name: 'Education', icon: 'menu_book', color: '#2563EB'),
    SuggestedCategoryOut(slug: 'temple_donations', name: 'Temple & Donations', icon: 'local_florist', color: '#F59E0B'),
    SuggestedCategoryOut(slug: 'other', systemKey: 'other', name: 'Other', icon: 'more_horiz', color: '#475569'),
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

  static List<CategoryOut> effectiveCategories(
    AppConfigOut? config, {
    Map<String, int>? usageCounts,
  }) {
    final active = (config != null && config.categories.isNotEmpty)
        ? List<CategoryOut>.from(config.categories)
        : List<CategoryOut>.from(fallbackCategories);
    // Petrol always first, Other always last; otherwise sort by usage frequency then sortOrder.
    active.sort((a, b) {
      final aPetrol = a.systemKey == 'petrol' || a.slug == 'petrol';
      final bPetrol = b.systemKey == 'petrol' || b.slug == 'petrol';
      if (aPetrol != bPetrol) return aPetrol ? -1 : 1;

      final aOther = a.systemKey == 'other' || a.slug == 'other';
      final bOther = b.systemKey == 'other' || b.slug == 'other';
      if (aOther != bOther) return aOther ? 1 : -1;

      if (usageCounts != null && usageCounts.isNotEmpty) {
        final ua = usageCounts[a.slug] ?? 0;
        final ub = usageCounts[b.slug] ?? 0;
        if (ua != ub) return ub.compareTo(ua);
      }
      return a.sortOrder.compareTo(b.sortOrder);
    });
    return active;
  }

  static List<SuggestedCategoryOut> effectiveSuggestedCategories(AppConfigOut? config) {
    final suggested = config?.suggestedCategories;
    if (suggested != null && suggested.isNotEmpty) {
      return suggested;
    }
    return fallbackSuggestedCategories;
  }

  static String firstUnusedColor(AppConfigOut? config, {String? preferredHex}) {
    final palette = effectivePalette(config);
    final used = (config?.categories ?? const <CategoryOut>[])
        .map((c) => c.color.toUpperCase())
        .toSet();
    if (preferredHex != null && !used.contains(preferredHex.toUpperCase())) {
      return preferredHex.toUpperCase();
    }
    for (final hex in palette) {
      if (!used.contains(hex.toUpperCase())) {
        return hex;
      }
    }
    return preferredHex ?? palette.first;
  }

  static ({String icon, String color})? autoSuggestForName(
    String rawName,
    AppConfigOut? config,
  ) {
    final q = rawName.trim().toLowerCase();
    if (q.length < 2) return null;

    String? icon;
    String? color;
    if (q.contains('petrol') || q.contains('fuel') || q.contains('diesel')) {
      icon = 'local_gas_station';
      color = '#E23744';
    } else if (q.contains('hair') || q.contains('cut') || q.contains('salon') || q.contains('barber')) {
      icon = 'content_cut';
      color = '#7C3AED';
    } else if (q.contains('movie') || q.contains('film') || q.contains('cinema')) {
      icon = 'movie';
      color = '#0891B2';
    } else if (q.contains('med') || q.contains('tablet') || q.contains('doctor') || q.contains('clinic')) {
      icon = 'medical_services';
      color = '#DC2626';
    } else if (q.contains('tea') || q.contains('chai') || q.contains('coffee') || q.contains('snack')) {
      icon = 'local_cafe';
      color = '#D97706';
    } else if (q.contains('food') || q.contains('lunch') || q.contains('dinner') || q.contains('meal')) {
      icon = 'restaurant';
      color = '#F59E0B';
    } else if (q.contains('grocer') || q.contains('milk') || q.contains('veg') || q.contains('kirana')) {
      icon = 'shopping_cart';
      color = '#16A34A';
    } else if (q.contains('wifi') || q.contains('internet') || q.contains('net') || q.contains('fiber')) {
      icon = 'wifi';
      color = '#0284C7';
    } else if (q.contains('bill') || q.contains('electric') || q.contains('power') || q.contains('water')) {
      icon = 'lightbulb';
      color = '#EA580C';
    } else if (q.contains('insur') || q.contains('puc') || q.contains('policy')) {
      icon = 'shield';
      color = '#059669';
    } else if (q.contains('park') || q.contains('challan') || q.contains('fine') || q.contains('toll')) {
      icon = 'confirmation_number';
      color = '#78716C';
    } else if (q.contains('bus') || q.contains('train') || q.contains('auto') || q.contains('travel')) {
      icon = 'directions_bus';
      color = '#65A30D';
    } else if (q.contains('friend') || q.contains('lend') || q.contains('loan given')) {
      icon = 'handshake';
      color = '#4F46E5';
    } else if (q.contains('family') || q.contains('parents') || q.contains('wife') || q.contains('mom')) {
      icon = 'volunteer_activism';
      color = '#BE185D';
    } else if (q.contains('cloth') || q.contains('shop') || q.contains('shoe')) {
      icon = 'shopping_bag';
      color = '#C026D3';
    } else if (q.contains('gift') || q.contains('bday') || q.contains('birthday')) {
      icon = 'card_giftcard';
      color = '#E23744';
    } else if (q.contains('book') || q.contains('study') || q.contains('exam') || q.contains('fee')) {
      icon = 'menu_book';
      color = '#2563EB';
    } else if (q.contains('temple') || q.contains('puja') || q.contains('donat') || q.contains('church')) {
      icon = 'local_florist';
      color = '#F59E0B';
    } else if (q.contains('cig') || q.contains('smoke') || q.contains('tobacco') || q.contains('paan')) {
      icon = 'smoking_rooms';
      color = '#475569';
    } else if (q.contains('repair') || q.contains('service') || q.contains('oil') || q.contains('tyre') || q.contains('puncture')) {
      icon = 'build';
      color = '#2563EB';
    } else if (q.contains('recharge') || q.contains('mobile') || q.contains('sim')) {
      icon = 'phone_android';
      color = '#8B5CF6';
    }

    if (icon == null) return null;
    final resolvedColor = firstUnusedColor(config, preferredHex: color);
    return (icon: icon, color: resolvedColor);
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
      'local_cafe' => Icons.local_cafe_outlined,
      'shopping_cart' => Icons.shopping_cart_outlined,
      'build' => Icons.build_outlined,
      'phone_android' => Icons.phone_android_outlined,
      'wifi' => Icons.wifi_outlined,
      'home' => Icons.home_outlined,
      'lightbulb' => Icons.lightbulb_outlined,
      'account_balance' => Icons.account_balance_outlined,
      'shield' => Icons.shield_outlined,
      'medical_services' => Icons.medical_services_outlined,
      'content_cut' => Icons.content_cut_outlined,
      'shopping_bag' => Icons.shopping_bag_outlined,
      'volunteer_activism' => Icons.volunteer_activism_outlined,
      'handshake' => Icons.handshake_outlined,
      'movie' => Icons.movie_outlined,
      'directions_bus' => Icons.directions_bus_outlined,
      'confirmation_number' => Icons.confirmation_number_outlined,
      'smoking_rooms' => Icons.smoking_rooms_outlined,
      'card_giftcard' => Icons.card_giftcard_outlined,
      'menu_book' => Icons.menu_book_outlined,
      'local_florist' => Icons.local_florist_outlined,
      'more_horiz' => Icons.more_horiz_outlined,
      'local_parking' => Icons.local_parking_outlined,
      'two_wheeler' => Icons.two_wheeler_outlined,
      'fastfood' => Icons.fastfood_outlined,
      'flash_on' => Icons.flash_on_outlined,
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
      'sports_motorsports' => Icons.sports_motorsports_outlined,
      'umbrella' => Icons.umbrella_outlined,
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
