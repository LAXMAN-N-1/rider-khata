import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified single-family Lucide icon registry used across Rider Khata v2.
/// Avoids mixed Material/Cupertino icon strokes or UI-chrome emojis.
class AppIcons {
  AppIcons._();

  // Navigation
  static const IconData home = LucideIcons.house;
  static const IconData earnings = LucideIcons.trendingUp;
  static const IconData spends = LucideIcons.receiptText;
  static const IconData targets = LucideIcons.flag;
  static const IconData profile = LucideIcons.user;

  // Rider / Actions
  static const IconData bike = LucideIcons.bike;
  static const IconData parcel = LucideIcons.package;
  static const IconData flame = LucideIcons.flame;
  static const IconData add = LucideIcons.plus;
  static const IconData minus = LucideIcons.minus;
  static const IconData edit = LucideIcons.pencil;
  static const IconData delete = LucideIcons.trash2;
  static const IconData logout = LucideIcons.logOut;
  static const IconData repeat = LucideIcons.repeat;
  static const IconData check = LucideIcons.check;
  static const IconData close = LucideIcons.x;
  static const IconData chevronRight = LucideIcons.chevronRight;
  static const IconData back = LucideIcons.arrowLeft;
  static const IconData alert = LucideIcons.circleAlert;
  static const IconData info = LucideIcons.circleHelp;
  static const IconData backspace = LucideIcons.delete;
  static const IconData next = LucideIcons.cornerDownRight;
  static const IconData pdf = LucideIcons.fileText;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData speed = LucideIcons.gauge;
  static const IconData clock = LucideIcons.clock;
  static const IconData chevronLeft = LucideIcons.chevronLeft;
  static const IconData refresh = LucideIcons.refreshCw;
  static const IconData magic = LucideIcons.wandSparkles;
  static const IconData arrowUp = LucideIcons.arrowUp;
  static const IconData arrowDown = LucideIcons.arrowDown;
  static const IconData list = LucideIcons.list;
  static const IconData keyboard = LucideIcons.keyboard;
  static const IconData stop = LucideIcons.circleStop;
  static const IconData savings = LucideIcons.piggyBank;

  // Appearance & Companion
  static const IconData appearance = LucideIcons.palette;
  static const IconData sun = LucideIcons.sun;
  static const IconData moon = LucideIcons.moon;
  static const IconData systemMode = LucideIcons.monitor;
  static const IconData sparkles = LucideIcons.sparkles;
  static const IconData trophy = LucideIcons.trophy;
  static const IconData award = LucideIcons.award;
  static const IconData route = LucideIcons.route;
  static const IconData share = LucideIcons.share2;
  static const IconData bell = LucideIcons.bell;
  static const IconData soundOn = LucideIcons.volume2;
  static const IconData soundOff = LucideIcons.volumeX;
  static const IconData haptics = LucideIcons.vibrate;
  static const IconData show = LucideIcons.eye;
  static const IconData hide = LucideIcons.eyeOff;

  // Categories
  static const IconData fuel = LucideIcons.fuel;
  static const IconData food = LucideIcons.utensils;
  static const IconData coffee = LucideIcons.coffee;
  static const IconData repair = LucideIcons.wrench;
  static const IconData phone = LucideIcons.smartphone;
  static const IconData wifi = LucideIcons.wifi;
  static const IconData utilities = LucideIcons.lightbulb;
  static const IconData emi = LucideIcons.landmark;
  static const IconData shield = LucideIcons.shieldCheck;
  static const IconData medical = LucideIcons.heartPulse;
  static const IconData care = LucideIcons.scissors;
  static const IconData shopping = LucideIcons.shoppingBag;
  static const IconData family = LucideIcons.heartHandshake;
  static const IconData fun = LucideIcons.film;
  static const IconData travel = LucideIcons.bus;
  static const IconData challan = LucideIcons.ticket;
  static const IconData gift = LucideIcons.gift;
  static const IconData education = LucideIcons.bookOpen;

  /// Map backend category `icon_key` slugs cleanly to unified Lucide icons.
  static IconData forCategory(String? key) {
    switch (key) {
      case 'local_gas_station':
        return fuel;
      case 'restaurant':
      case 'fastfood':
        return food;
      case 'local_cafe':
        return coffee;
      case 'shopping_cart':
      case 'shopping_bag':
      case 'storefront':
        return shopping;
      case 'build':
      case 'tire_repair':
        return repair;
      case 'phone_android':
        return phone;
      case 'wifi':
        return wifi;
      case 'home':
        return home;
      case 'lightbulb':
      case 'flash_on':
        return utilities;
      case 'account_balance':
      case 'credit_card':
      case 'payments':
      case 'savings':
        return emi;
      case 'shield':
      case 'umbrella':
        return shield;
      case 'medical_services':
        return medical;
      case 'content_cut':
        return care;
      case 'volunteer_activism':
      case 'handshake':
        return family;
      case 'movie':
        return fun;
      case 'directions_bus':
      case 'directions_car':
      case 'local_parking':
        return travel;
      case 'confirmation_number':
      case 'receipt_long':
        return challan;
      case 'card_giftcard':
        return gift;
      case 'menu_book':
        return education;
      case 'two_wheeler':
      case 'sports_motorsports':
        return bike;
      case 'local_florist':
        return sparkles;
      case 'water_drop':
      case 'cleaning_services':
        return utilities;
      case 'fitness_center':
      case 'smoking_rooms':
        return care;
      case 'work':
        return parcel;
      default:
        return spends;
    }
  }

  /// Map backend achievement `icon_key` cleanly to Lucide glyphs.
  static IconData forAchievement(String? key) {
    switch (key) {
      case 'trophy':
        return trophy;
      case 'award':
        return award;
      case 'sparkles':
        return sparkles;
      case 'trending_up':
        return earnings;
      case 'clock':
        return clock;
      case 'route':
        return route;
      case 'fuel':
        return fuel;
      case 'calendar':
        return calendar;
      case 'flame':
        return flame;
      case 'check':
        return check;
      case 'package':
        return parcel;
      case 'bike':
        return bike;
      case 'flag':
        return targets;
      case 'shield_check':
        return shield;
      default:
        return trophy;
    }
  }
}
