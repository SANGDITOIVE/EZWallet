// Path: lib/core/theme/pro_lucide_icons.dart
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Resolves the canonical Pro theme icon foreground color:
/// - Pro Dark: Electric Lime (`#C3FF26`, "xanh nõn chuối")
/// - Pro Light: Carbon Black (`#0D0E12`)
Color proIconColor(BuildContext context, {Color? fallback}) {
  final ProTokens? pro = context.maybePro;
  if (pro == null) {
    return fallback ?? Theme.of(context).colorScheme.onSurface;
  }
  return pro.isDark ? pro.brandLime : pro.textPrimary;
}

/// Complete mapping from internal vector icon IDs (and group IDs) to Lucide icons
/// used exclusively when Pro Theme is active.
const Map<String, IconData> kLucideCategoryIcons = <String, IconData>{
  // Group IDs
  'food': LucideIcons.utensils,
  'transport': LucideIcons.car,
  'housing': LucideIcons.house,
  'shopping': LucideIcons.shoppingBag,
  'entertainment': LucideIcons.film,
  'health': LucideIcons.heart,
  'education': LucideIcons.graduationCap,
  'finance': LucideIcons.landmark,
  'income': LucideIcons.banknote,
  'loans': LucideIcons.handshake,
  'family': LucideIcons.users,
  'travel': LucideIcons.plane,
  'gifts': LucideIcons.gift,
  'work': LucideIcons.briefcase,
  'other': LucideIcons.layoutGrid,

  // Food & Drink
  'restaurant': LucideIcons.utensils,
  'local_cafe': LucideIcons.coffee,
  'coffee': LucideIcons.coffee,
  'local_bar': LucideIcons.beer,
  'liquor': LucideIcons.wine,
  'fastfood': LucideIcons.sandwich,
  'local_pizza': LucideIcons.pizza,
  'ramen_dining': LucideIcons.soup,
  'bakery_dining': LucideIcons.croissant,
  'cake': LucideIcons.cake,
  'icecream': LucideIcons.iceCreamCone,
  'local_grocery_store': LucideIcons.shoppingCart,
  'breakfast_dining': LucideIcons.eggFried,
  'lunch_dining': LucideIcons.utensilsCrossed,
  'dinner_dining': LucideIcons.utensils,

  // Transport
  'directions_car': LucideIcons.car,
  'two_wheeler': LucideIcons.bike,
  'directions_bus': LucideIcons.bus,
  'train': LucideIcons.trainFront,
  'subway': LucideIcons.tramFront,
  'local_taxi': LucideIcons.carTaxiFront,
  'local_gas_station': LucideIcons.fuel,
  'ev_station': LucideIcons.zap,
  'local_parking': LucideIcons.squareParking,
  'pedal_bike': LucideIcons.bike,
  'electric_scooter': LucideIcons.zap,
  'car_repair': LucideIcons.wrench,
  'local_car_wash': LucideIcons.sparkles,
  'commute': LucideIcons.navigation,

  // Housing & Utilities
  'home': LucideIcons.house,
  'apartment': LucideIcons.building2,
  'bolt': LucideIcons.zap,
  'water_drop': LucideIcons.droplets,
  'wifi': LucideIcons.wifi,
  'phone_android': LucideIcons.smartphone,
  'receipt_long': LucideIcons.receiptText,
  'local_fire_department': LucideIcons.flame,
  'cleaning_services': LucideIcons.sparkles,
  'weekend': LucideIcons.sofa,
  'chair': LucideIcons.armchair,
  'bed': LucideIcons.bed,
  'kitchen': LucideIcons.cookingPot,
  'build': LucideIcons.hammer,

  // Shopping
  'shopping_bag': LucideIcons.shoppingBag,
  'shopping_cart': LucideIcons.shoppingCart,
  'storefront': LucideIcons.store,
  'checkroom': LucideIcons.shirt,
  'watch': LucideIcons.watch,
  'diamond': LucideIcons.gem,
  'local_mall': LucideIcons.shoppingBag,
  'local_offer': LucideIcons.tag,
  'redeem': LucideIcons.gift,
  'inventory_2': LucideIcons.package,
  'local_shipping': LucideIcons.truck,
  'devices': LucideIcons.laptop,

  // Entertainment
  'movie': LucideIcons.film,
  'music_note': LucideIcons.music,
  'sports_esports': LucideIcons.gamepad2,
  'theater_comedy': LucideIcons.drama,
  'live_tv': LucideIcons.tv,
  'headphones': LucideIcons.headphones,
  'camera_alt': LucideIcons.camera,
  'celebration': LucideIcons.partyPopper,
  'nightlife': LucideIcons.moonStar,
  'casino': LucideIcons.dices,
  'mic': LucideIcons.mic,
  'palette': LucideIcons.palette,
  'local_activity': LucideIcons.ticket,

  // Health & Fitness
  'favorite': LucideIcons.heart,
  'local_hospital': LucideIcons.hospital,
  'medical_services': LucideIcons.stethoscope,
  'medication': LucideIcons.pill,
  'fitness_center': LucideIcons.dumbbell,
  'spa': LucideIcons.flower2,
  'self_improvement': LucideIcons.personStanding,
  'directions_run': LucideIcons.footprints,
  'pool': LucideIcons.waves,
  'sports_soccer': LucideIcons.trophy,
  'sports_tennis': LucideIcons.trophy,
  'content_cut': LucideIcons.scissors,
  'face_retouching_natural': LucideIcons.smile,

  // Education
  'school': LucideIcons.graduationCap,
  'menu_book': LucideIcons.bookOpen,
  'auto_stories': LucideIcons.bookMarked,
  'edit_note': LucideIcons.notebookPen,
  'science': LucideIcons.flaskConical,
  'translate': LucideIcons.languages,
  'calculate': LucideIcons.calculator,
  'psychology': LucideIcons.brain,
  'library_books': LucideIcons.library,

  // Finance & Banking
  'account_balance': LucideIcons.landmark,
  'account_balance_wallet': LucideIcons.wallet,
  'credit_card': LucideIcons.creditCard,
  'savings': LucideIcons.piggyBank,
  'trending_up': LucideIcons.trendingUp,
  'show_chart': LucideIcons.activity,
  'pie_chart': LucideIcons.chartPie,
  'swap_horiz': LucideIcons.arrowLeftRight,
  'balance': LucideIcons.scale,
  'currency_exchange': LucideIcons.badgeDollarSign,
  'currency_bitcoin': LucideIcons.bitcoin,
  'shield': LucideIcons.shield,
  'verified_user': LucideIcons.shieldCheck,
  'percent': LucideIcons.percent,

  // Income & Salary
  'payments': LucideIcons.banknote,
  'attach_money': LucideIcons.dollarSign,
  'paid': LucideIcons.coins,
  'monetization_on': LucideIcons.badgeDollarSign,
  'price_check': LucideIcons.receipt,
  'point_of_sale': LucideIcons.store,
  'store': LucideIcons.store,
  'emoji_events': LucideIcons.trophy,
  'workspace_premium': LucideIcons.award,
  'sell': LucideIcons.tag,

  // Loans & Debt
  'handshake': LucideIcons.handshake,
  'request_quote': LucideIcons.fileText,
  'credit_score': LucideIcons.fileCheck,
  'receipt': LucideIcons.receipt,
  'real_estate_agent': LucideIcons.house,
  'gavel': LucideIcons.gavel,
  'schedule': LucideIcons.clock,
  'event_repeat': LucideIcons.repeat,
  'sync_alt': LucideIcons.refreshCw,

  // Family & Pets
  'family_restroom': LucideIcons.users,
  'child_care': LucideIcons.baby,
  'child_friendly': LucideIcons.baby,
  'stroller': LucideIcons.baby,
  'pets': LucideIcons.pawPrint,
  'elderly': LucideIcons.user,
  'groups': LucideIcons.users,
  'people': LucideIcons.users,
  'person': LucideIcons.user,
  'toys': LucideIcons.gamepad2,

  // Travel
  'flight': LucideIcons.plane,
  'hotel': LucideIcons.hotel,
  'luggage': LucideIcons.luggage,
  'beach_access': LucideIcons.umbrella,
  'landscape': LucideIcons.mountain,
  'explore': LucideIcons.compass,
  'map': LucideIcons.map,
  'directions_boat': LucideIcons.ship,
  'hiking': LucideIcons.footprints,
  'attractions': LucideIcons.ticket,
  'public': LucideIcons.globe,

  // Gifts & Charity
  'card_giftcard': LucideIcons.gift,
  'volunteer_activism': LucideIcons.heartHandshake,
  'local_florist': LucideIcons.flower2,
  'favorite_border': LucideIcons.heart,
  'church': LucideIcons.church,
  'temple_buddhist': LucideIcons.landmark,
  'loyalty': LucideIcons.award,
  'stars': LucideIcons.star,

  // Work & Tech
  'business_center': LucideIcons.briefcase,
  'laptop': LucideIcons.laptop,
  'computer': LucideIcons.monitor,
  'smartphone': LucideIcons.smartphone,
  'cloud': LucideIcons.cloud,
  'code': LucideIcons.code,
  'print': LucideIcons.printer,
  'mail': LucideIcons.mail,
  'headset_mic': LucideIcons.headset,
  'memory': LucideIcons.cpu,
  'subscriptions': LucideIcons.playSquare,

  // Other
  'category': LucideIcons.layoutGrid,
  'star': LucideIcons.star,
  'flag': LucideIcons.flag,
  'bookmark': LucideIcons.bookmark,
  'label': LucideIcons.tag,
  'lightbulb': LucideIcons.lightbulb,
  'auto_awesome': LucideIcons.sparkles,
  'lock': LucideIcons.lock,
  'key': LucideIcons.key,
  'eco': LucideIcons.leaf,
  'construction': LucideIcons.construction,
  'more_horiz': LucideIcons.ellipsis,
  'help_outline': LucideIcons.circleHelp,
  'push_pin': LucideIcons.pin,
};

/// Resolves a Lucide icon for any category `iconName` (supports `"mi:<id>"`,
/// bare IDs, legacy asset PNG names via auto-suggestion, and empty/null names).
IconData lucideCategoryIconFor(
  String? iconName, {
  String? categoryName,
  bool isIncome = false,
  bool isLoan = false,
  bool isGoal = false,
}) {
  final String? cleaned =
      iconName?.trim().replaceFirst('assets/categories/', '');

  if (isVectorIconName(cleaned)) {
    final String id = cleaned!.substring(kVectorIconPrefix.length).trim();
    final IconData? direct = kLucideCategoryIcons[id];
    if (direct != null) return direct;
  } else if (cleaned != null && cleaned.isNotEmpty) {
    final IconData? direct = kLucideCategoryIcons[cleaned];
    if (direct != null) return direct;
    // Strip .png extension if legacy asset matches a known id
    final String stem = cleaned.replaceAll('.png', '').replaceAll('-', '_');
    final IconData? byStem = kLucideCategoryIcons[stem];
    if (byStem != null) return byStem;
  }

  final String suggested = suggestVectorIconName(
    categoryName ?? cleaned,
    isIncome: isIncome,
    isLoan: isLoan,
    isGoal: isGoal,
  );
  final String suggestedId = suggested.startsWith(kVectorIconPrefix)
      ? suggested.substring(kVectorIconPrefix.length)
      : suggested;
  return kLucideCategoryIcons[suggestedId] ??
      (isIncome ? LucideIcons.banknote : LucideIcons.layoutGrid);
}

/// Crisp Lucide icon mapping for Pro Theme bottom navigation bar slots.
IconData? lucideNavIconForKey(String key) {
  switch (key) {
    case 'home':
      return LucideIcons.house;
    case 'transactions':
      return LucideIcons.walletCards;
    case 'analytics':
      return LucideIcons.chartColumn;
    case 'budgets':
    case 'budgetDetails':
      return LucideIcons.chartPie;
    case 'goals':
    case 'goalsDetails':
      return LucideIcons.target;
    case 'subscriptions':
      return LucideIcons.repeat;
    case 'scheduled':
      return LucideIcons.calendarClock;
    case 'loans':
      return LucideIcons.handCoins;
    case 'notifications':
      return LucideIcons.bell;
    case 'allSpending':
      return LucideIcons.receiptText;
    case 'settings':
      return LucideIcons.settings;
    case 'more':
      return LucideIcons.ellipsis;
    case 'about':
      return LucideIcons.circleHelp;
    case 'accountDetails':
      return LucideIcons.wallet;
    case 'categoriesDetails':
      return LucideIcons.layoutGrid;
    case 'titlesDetails':
      return LucideIcons.fileText;
    default:
      return null;
  }
}
