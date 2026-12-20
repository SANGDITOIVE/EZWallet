// Path: lib/core/theme/category_icon_resolver.dart
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Dữ liệu icon đã phân giải theo đúng phong cách Pro đang dùng.
/// - `ProStyle.okx`: dùng họ **Lucide** nét mảnh (đúng bản đang chạy).
/// - `ProStyle.pocketGlass`: dùng họ **Material Symbols Rounded Filled**
///   (glyph trắng đặt trong chip tròn đen / đảo màu ở Dark).
@immutable
class ResolvedCategoryIcon {
  const ResolvedCategoryIcon({
    required this.icon,
    this.fill = 0.0,
    this.weight = 400.0,
    this.fallbackInitial,
  });

  final IconData icon;
  final double fill;
  final double weight;
  final String? fallbackInitial;
}

/// Ánh xạ trung gian thống nhất cho mọi danh mục/hệ thống mà không sửa DB.
abstract final class CategoryIconResolver {
  static const Map<String, IconData> _pocketIcons = <String, IconData>{
    // Group IDs
    'food': Symbols.restaurant_rounded,
    'transport': Symbols.directions_car_rounded,
    'housing': Symbols.home_rounded,
    'shopping': Symbols.shopping_bag_rounded,
    'entertainment': Symbols.movie_rounded,
    'health': Symbols.favorite_rounded,
    'education': Symbols.school_rounded,
    'finance': Symbols.account_balance_rounded,
    'income': Symbols.payments_rounded,
    'loans': Symbols.handshake_rounded,
    'family': Symbols.groups_rounded,
    'travel': Symbols.flight_rounded,
    'gifts': Symbols.card_giftcard_rounded,
    'work': Symbols.work_rounded,
    'other': Symbols.category_rounded,

    // Food & Drink
    'restaurant': Symbols.restaurant_rounded,
    'local_cafe': Symbols.local_cafe_rounded,
    'coffee': Symbols.local_cafe_rounded,
    'local_bar': Symbols.local_bar_rounded,
    'liquor': Symbols.wine_bar_rounded,
    'fastfood': Symbols.fastfood_rounded,
    'local_pizza': Symbols.local_pizza_rounded,
    'ramen_dining': Symbols.ramen_dining_rounded,
    'bakery_dining': Symbols.bakery_dining_rounded,
    'cake': Symbols.cake_rounded,
    'icecream': Symbols.icecream_rounded,
    'local_grocery_store': Symbols.shopping_cart_rounded,
    'breakfast_dining': Symbols.breakfast_dining_rounded,
    'lunch_dining': Symbols.lunch_dining_rounded,
    'dinner_dining': Symbols.dinner_dining_rounded,

    // Transport
    'directions_car': Symbols.directions_car_rounded,
    'two_wheeler': Symbols.two_wheeler_rounded,
    'directions_bus': Symbols.directions_bus_rounded,
    'train': Symbols.train_rounded,
    'subway': Symbols.subway_rounded,
    'local_taxi': Symbols.local_taxi_rounded,
    'local_gas_station': Symbols.local_gas_station_rounded,
    'ev_station': Symbols.ev_station_rounded,
    'local_parking': Symbols.local_parking_rounded,
    'pedal_bike': Symbols.pedal_bike_rounded,
    'electric_scooter': Symbols.electric_scooter_rounded,
    'car_repair': Symbols.car_repair_rounded,
    'local_car_wash': Symbols.local_car_wash_rounded,
    'commute': Symbols.commute_rounded,

    // Housing & Utilities
    'home': Symbols.home_rounded,
    'apartment': Symbols.apartment_rounded,
    'bolt': Symbols.bolt_rounded,
    'water_drop': Symbols.water_drop_rounded,
    'wifi': Symbols.wifi_rounded,
    'phone_android': Symbols.smartphone_rounded,
    'receipt_long': Symbols.receipt_long_rounded,
    'local_fire_department': Symbols.local_fire_department_rounded,
    'cleaning_services': Symbols.cleaning_services_rounded,
    'weekend': Symbols.weekend_rounded,
    'chair': Symbols.chair_rounded,
    'bed': Symbols.bed_rounded,
    'kitchen': Symbols.kitchen_rounded,
    'build': Symbols.build_rounded,

    // Shopping
    'shopping_bag': Symbols.shopping_bag_rounded,
    'shopping_cart': Symbols.shopping_cart_rounded,
    'storefront': Symbols.storefront_rounded,
    'checkroom': Symbols.checkroom_rounded,
    'watch': Symbols.watch_rounded,
    'diamond': Symbols.diamond_rounded,
    'local_mall': Symbols.local_mall_rounded,
    'local_offer': Symbols.local_offer_rounded,
    'redeem': Symbols.redeem_rounded,
    'inventory_2': Symbols.inventory_2_rounded,
    'local_shipping': Symbols.local_shipping_rounded,
    'devices': Symbols.devices_rounded,

    // Entertainment
    'movie': Symbols.movie_rounded,
    'music_note': Symbols.music_note_rounded,
    'sports_esports': Symbols.sports_esports_rounded,
    'theater_comedy': Symbols.theater_comedy_rounded,
    'live_tv': Symbols.live_tv_rounded,
    'headphones': Symbols.headphones_rounded,
    'camera_alt': Symbols.photo_camera_rounded,
    'celebration': Symbols.celebration_rounded,
    'nightlife': Symbols.nightlife_rounded,
    'casino': Symbols.casino_rounded,
    'mic': Symbols.mic_rounded,
    'palette': Symbols.palette_rounded,
    'local_activity': Symbols.local_activity_rounded,

    // Health & Fitness
    'favorite': Symbols.favorite_rounded,
    'local_hospital': Symbols.local_hospital_rounded,
    'medical_services': Symbols.medical_services_rounded,
    'medication': Symbols.medication_rounded,
    'fitness_center': Symbols.fitness_center_rounded,
    'spa': Symbols.spa_rounded,
    'self_improvement': Symbols.self_improvement_rounded,
    'directions_run': Symbols.directions_run_rounded,
    'pool': Symbols.pool_rounded,
    'sports_soccer': Symbols.sports_soccer_rounded,
    'sports_tennis': Symbols.sports_tennis_rounded,
    'content_cut': Symbols.content_cut_rounded,
    'face_retouching_natural': Symbols.face_rounded,

    // Education
    'school': Symbols.school_rounded,
    'menu_book': Symbols.menu_book_rounded,
    'auto_stories': Symbols.auto_stories_rounded,
    'edit_note': Symbols.edit_note_rounded,
    'science': Symbols.science_rounded,
    'translate': Symbols.translate_rounded,
    'calculate': Symbols.calculate_rounded,
    'psychology': Symbols.psychology_rounded,
    'library_books': Symbols.library_books_rounded,

    // Finance & Banking
    'account_balance': Symbols.account_balance_rounded,
    'account_balance_wallet': Symbols.account_balance_wallet_rounded,
    'credit_card': Symbols.credit_card_rounded,
    'savings': Symbols.savings_rounded,
    'trending_up': Symbols.trending_up_rounded,
    'show_chart': Symbols.show_chart_rounded,
    'pie_chart': Symbols.pie_chart_rounded,
    'swap_horiz': Symbols.swap_horiz_rounded,
    'balance': Symbols.balance_rounded,
    'currency_exchange': Symbols.currency_exchange_rounded,
    'currency_bitcoin': Symbols.currency_bitcoin_rounded,
    'shield': Symbols.shield_rounded,
    'verified_user': Symbols.verified_user_rounded,
    'percent': Symbols.percent_rounded,

    // Income & Salary
    'payments': Symbols.payments_rounded,
    'attach_money': Symbols.attach_money_rounded,
    'paid': Symbols.paid_rounded,
    'monetization_on': Symbols.monetization_on_rounded,
    'price_check': Symbols.price_check_rounded,
    'point_of_sale': Symbols.point_of_sale_rounded,
    'store': Symbols.store_rounded,
    'emoji_events': Symbols.emoji_events_rounded,
    'workspace_premium': Symbols.workspace_premium_rounded,
    'sell': Symbols.sell_rounded,

    // Loans & Debt
    'handshake': Symbols.handshake_rounded,
    'request_quote': Symbols.request_quote_rounded,
    'credit_score': Symbols.credit_score_rounded,
    'receipt': Symbols.receipt_rounded,
    'real_estate_agent': Symbols.real_estate_agent_rounded,
    'gavel': Symbols.gavel_rounded,
    'schedule': Symbols.schedule_rounded,
    'event_repeat': Symbols.event_repeat_rounded,
    'sync_alt': Symbols.sync_alt_rounded,

    // Family & Pets
    'family_restroom': Symbols.family_restroom_rounded,
    'child_care': Symbols.child_care_rounded,
    'child_friendly': Symbols.child_friendly_rounded,
    'stroller': Symbols.stroller_rounded,
    'pets': Symbols.pets_rounded,
    'elderly': Symbols.elderly_rounded,
    'groups': Symbols.groups_rounded,
    'people': Symbols.groups_rounded,
    'person': Symbols.person_rounded,
    'toys': Symbols.toys_rounded,

    // Travel
    'flight': Symbols.flight_rounded,
    'hotel': Symbols.hotel_rounded,
    'luggage': Symbols.luggage_rounded,
    'beach_access': Symbols.beach_access_rounded,
    'landscape': Symbols.landscape_rounded,
    'explore': Symbols.explore_rounded,
    'map': Symbols.map_rounded,
    'directions_boat': Symbols.directions_boat_rounded,
    'hiking': Symbols.hiking_rounded,
    'attractions': Symbols.attractions_rounded,
    'public': Symbols.public_rounded,

    // Gifts & Charity
    'card_giftcard': Symbols.card_giftcard_rounded,
    'volunteer_activism': Symbols.volunteer_activism_rounded,
    'local_florist': Symbols.local_florist_rounded,
    'favorite_border': Symbols.favorite_rounded,
    'church': Symbols.church_rounded,
    'temple_buddhist': Symbols.temple_buddhist_rounded,
    'loyalty': Symbols.loyalty_rounded,
    'stars': Symbols.stars_rounded,

    // Work & Tech
    'business_center': Symbols.work_rounded,
    'laptop': Symbols.laptop_rounded,
    'computer': Symbols.computer_rounded,
    'smartphone': Symbols.smartphone_rounded,
    'cloud': Symbols.cloud_rounded,
    'code': Symbols.code_rounded,
    'print': Symbols.print_rounded,
    'mail': Symbols.mail_rounded,
    'headset_mic': Symbols.headset_mic_rounded,
    'memory': Symbols.memory_rounded,
    'subscriptions': Symbols.subscriptions_rounded,

    // Other
    'category': Symbols.category_rounded,
    'star': Symbols.star_rounded,
    'flag': Symbols.flag_rounded,
    'bookmark': Symbols.bookmark_rounded,
    'label': Symbols.sell_rounded,
    'lightbulb': Symbols.lightbulb_rounded,
    'auto_awesome': Symbols.auto_awesome_rounded,
    'lock': Symbols.lock_rounded,
    'key': Symbols.key_rounded,
    'eco': Symbols.eco_rounded,
    'construction': Symbols.construction_rounded,
    'more_horiz': Symbols.more_horiz_rounded,
    'help_outline': Symbols.help_rounded,
    'push_pin': Symbols.push_pin_rounded,
  };

  /// Phân giải icon cho bất kỳ khoá danh mục nào theo phong cách Pro.
  /// Không bao giờ trả về ô trống.
  static ResolvedCategoryIcon resolve({
    required ProStyle style,
    String? iconName,
    String? categoryName,
    bool isIncome = false,
    bool isLoan = false,
    bool isGoal = false,
  }) {
    if (style == ProStyle.okx) {
      return ResolvedCategoryIcon(
        icon: lucideCategoryIconFor(
          iconName,
          categoryName: categoryName,
          isIncome: isIncome,
          isLoan: isLoan,
          isGoal: isGoal,
        ),
        fill: 0.0,
        weight: 400.0,
        fallbackInitial: _initial(categoryName),
      );
    }

    final String? cleaned =
        iconName?.trim().replaceFirst('assets/categories/', '');
    IconData? matched;

    if (isVectorIconName(cleaned)) {
      final String id = cleaned!.substring(kVectorIconPrefix.length).trim();
      matched = _pocketIcons[id];
    } else if (cleaned != null && cleaned.isNotEmpty) {
      matched = _pocketIcons[cleaned];
      if (matched == null) {
        final String stem = cleaned.replaceAll('.png', '').replaceAll('-', '_');
        matched = _pocketIcons[stem];
      }
    }

    if (matched == null) {
      final String suggested = suggestVectorIconName(
        categoryName ?? cleaned,
        isIncome: isIncome,
        isLoan: isLoan,
        isGoal: isGoal,
      );
      final String suggestedId = suggested.startsWith(kVectorIconPrefix)
          ? suggested.substring(kVectorIconPrefix.length)
          : suggested;
      matched = _pocketIcons[suggestedId];
    }

    return ResolvedCategoryIcon(
      icon: matched ??
          (isIncome ? Symbols.payments_rounded : Symbols.sell_rounded),
      fill: 1.0,
      weight: 500.0,
      fallbackInitial: _initial(categoryName),
    );
  }

  /// Icon điều hướng đáy theo phong cách Pro (Pocket Glass dùng Material Symbols Filled).
  static IconData? navIconForKey(String key, {required ProStyle style}) {
    if (style == ProStyle.okx) {
      return lucideNavIconForKey(key);
    }
    switch (key) {
      case 'home':
        return Symbols.home_rounded;
      case 'transactions':
        return Symbols.receipt_long_rounded;
      case 'analytics':
        return Symbols.bar_chart_rounded;
      case 'budgets':
      case 'budgetDetails':
        return Symbols.pie_chart_rounded;
      case 'goals':
      case 'goalsDetails':
        return Symbols.track_changes_rounded;
      case 'subscriptions':
        return Symbols.autorenew_rounded;
      case 'scheduled':
        return Symbols.event_repeat_rounded;
      case 'loans':
        return Symbols.handshake_rounded;
      case 'notifications':
        return Symbols.notifications_rounded;
      case 'allSpending':
        return Symbols.summarize_rounded;
      case 'settings':
        return Symbols.settings_rounded;
      case 'more':
        return Symbols.more_horiz_rounded;
      case 'about':
        return Symbols.help_rounded;
      case 'accountDetails':
        return Symbols.account_balance_wallet_rounded;
      case 'categoriesDetails':
        return Symbols.category_rounded;
      case 'titlesDetails':
        return Symbols.description_rounded;
      default:
        return null;
    }
  }

  /// Chọn màu nền chip & icon nhận diện cho gói đăng ký (dùng cho thẻ treo).
  static ({Color bg, IconData icon}) resolveSubscriptionBadge(
    String name, {
    required Color fallbackBg,
    required ProStyle style,
    String? categoryIconName,
  }) {
    final String lower = name.toLowerCase();
    if (lower.contains('netflix')) {
      return (bg: const Color(0xFFB91C1C), icon: style == ProStyle.pocketGlass ? Symbols.movie_rounded : LucideIcons.clapperboard);
    }
    if (lower.contains('spotify')) {
      return (bg: const Color(0xFF15803D), icon: style == ProStyle.pocketGlass ? Symbols.graphic_eq_rounded : LucideIcons.music);
    }
    if (lower.contains('youtube')) {
      return (bg: const Color(0xFFDC2626), icon: style == ProStyle.pocketGlass ? Symbols.play_arrow_rounded : LucideIcons.play);
    }
    if (lower.contains('icloud') || lower.contains('apple') || lower.contains('drive') || lower.contains('google one')) {
      return (bg: const Color(0xFF2563EB), icon: style == ProStyle.pocketGlass ? Symbols.cloud_rounded : LucideIcons.cloud);
    }
    if (lower.contains('chatgpt') || lower.contains('openai') || lower.contains('claude') || lower.contains('gemini') || lower.contains('ai')) {
      return (bg: const Color(0xFF1F2937), icon: style == ProStyle.pocketGlass ? Symbols.auto_awesome_rounded : LucideIcons.sparkles);
    }
    if (lower.contains('adobe') || lower.contains('figma') || lower.contains('canva')) {
      return (bg: const Color(0xFF7C3AED), icon: style == ProStyle.pocketGlass ? Symbols.palette_rounded : LucideIcons.palette);
    }
    if (lower.contains('gym') || lower.contains('fitness') || lower.contains('sport')) {
      return (bg: const Color(0xFF0F766E), icon: style == ProStyle.pocketGlass ? Symbols.fitness_center_rounded : LucideIcons.dumbbell);
    }
    if (lower.contains('game') || lower.contains('steam') || lower.contains('ps plus') || lower.contains('xbox')) {
      return (bg: const Color(0xFF4338CA), icon: style == ProStyle.pocketGlass ? Symbols.sports_esports_rounded : LucideIcons.gamepad2);
    }
    final ResolvedCategoryIcon resolved = resolve(
      style: style,
      iconName: categoryIconName,
      categoryName: name,
    );
    return (bg: fallbackBg, icon: resolved.icon);
  }

  static String? _initial(String? label) {
    final String trimmed = (label ?? '').trim();
    if (trimmed.isEmpty) return null;
    return trimmed.characters.first.toUpperCase();
  }
}
