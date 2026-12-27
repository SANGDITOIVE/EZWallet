// Path: lib/core/theme/pro_lucide_icons.dart
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:flutter/material.dart';
import 'package:budget/core/theme/ez_lucide.dart';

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
  'food': EzLucide.utensils,
  'transport': EzLucide.car,
  'housing': EzLucide.house,
  'shopping': EzLucide.shoppingBag,
  'entertainment': EzLucide.film,
  'health': EzLucide.heart,
  'education': EzLucide.graduationCap,
  'finance': EzLucide.landmark,
  'income': EzLucide.banknote,
  'loans': EzLucide.handshake,
  'family': EzLucide.users,
  'travel': EzLucide.plane,
  'gifts': EzLucide.gift,
  'work': EzLucide.briefcase,
  'other': EzLucide.layoutGrid,

  // Food & Drink
  'restaurant': EzLucide.utensils,
  'local_cafe': EzLucide.coffee,
  'coffee': EzLucide.coffee,
  'local_bar': EzLucide.beer,
  'liquor': EzLucide.wine,
  'fastfood': EzLucide.sandwich,
  'local_pizza': EzLucide.pizza,
  'ramen_dining': EzLucide.soup,
  'bakery_dining': EzLucide.croissant,
  'cake': EzLucide.cake,
  'icecream': EzLucide.iceCreamCone,
  'local_grocery_store': EzLucide.shoppingCart,
  'breakfast_dining': EzLucide.eggFried,
  'lunch_dining': EzLucide.utensilsCrossed,
  'dinner_dining': EzLucide.utensils,

  // Transport
  'directions_car': EzLucide.car,
  'two_wheeler': EzLucide.bike,
  'directions_bus': EzLucide.bus,
  'train': EzLucide.trainFront,
  'subway': EzLucide.tramFront,
  'local_taxi': EzLucide.carTaxiFront,
  'local_gas_station': EzLucide.fuel,
  'ev_station': EzLucide.zap,
  'local_parking': EzLucide.squareParking,
  'pedal_bike': EzLucide.bike,
  'electric_scooter': EzLucide.zap,
  'car_repair': EzLucide.wrench,
  'local_car_wash': EzLucide.sparkles,
  'commute': EzLucide.navigation,

  // Housing & Utilities
  'home': EzLucide.house,
  'apartment': EzLucide.building2,
  'bolt': EzLucide.zap,
  'water_drop': EzLucide.droplets,
  'wifi': EzLucide.wifi,
  'phone_android': EzLucide.smartphone,
  'receipt_long': EzLucide.receiptText,
  'local_fire_department': EzLucide.flame,
  'cleaning_services': EzLucide.sparkles,
  'weekend': EzLucide.sofa,
  'chair': EzLucide.armchair,
  'bed': EzLucide.bed,
  'kitchen': EzLucide.cookingPot,
  'build': EzLucide.hammer,

  // Shopping
  'shopping_bag': EzLucide.shoppingBag,
  'shopping_cart': EzLucide.shoppingCart,
  'storefront': EzLucide.store,
  'checkroom': EzLucide.shirt,
  'watch': EzLucide.watch,
  'diamond': EzLucide.gem,
  'local_mall': EzLucide.shoppingBag,
  'local_offer': EzLucide.tag,
  'redeem': EzLucide.gift,
  'inventory_2': EzLucide.package,
  'local_shipping': EzLucide.truck,
  'devices': EzLucide.laptop,

  // Entertainment
  'movie': EzLucide.film,
  'music_note': EzLucide.music,
  'sports_esports': EzLucide.gamepad2,
  'theater_comedy': EzLucide.drama,
  'live_tv': EzLucide.tv,
  'headphones': EzLucide.headphones,
  'camera_alt': EzLucide.camera,
  'celebration': EzLucide.partyPopper,
  'nightlife': EzLucide.moonStar,
  'casino': EzLucide.dices,
  'mic': EzLucide.mic,
  'palette': EzLucide.palette,
  'local_activity': EzLucide.ticket,

  // Health & Fitness
  'favorite': EzLucide.heart,
  'local_hospital': EzLucide.hospital,
  'medical_services': EzLucide.stethoscope,
  'medication': EzLucide.pill,
  'fitness_center': EzLucide.dumbbell,
  'spa': EzLucide.flower2,
  'self_improvement': EzLucide.personStanding,
  'directions_run': EzLucide.footprints,
  'pool': EzLucide.waves,
  'sports_soccer': EzLucide.trophy,
  'sports_tennis': EzLucide.trophy,
  'content_cut': EzLucide.scissors,
  'face_retouching_natural': EzLucide.smile,

  // Education
  'school': EzLucide.graduationCap,
  'menu_book': EzLucide.bookOpen,
  'auto_stories': EzLucide.bookMarked,
  'edit_note': EzLucide.notebookPen,
  'science': EzLucide.flaskConical,
  'translate': EzLucide.languages,
  'calculate': EzLucide.calculator,
  'psychology': EzLucide.brain,
  'library_books': EzLucide.library,

  // Finance & Banking
  'account_balance': EzLucide.landmark,
  'account_balance_wallet': EzLucide.wallet,
  'credit_card': EzLucide.creditCard,
  'savings': EzLucide.piggyBank,
  'trending_up': EzLucide.trendingUp,
  'show_chart': EzLucide.activity,
  'pie_chart': EzLucide.chartPie,
  'swap_horiz': EzLucide.arrowLeftRight,
  'balance': EzLucide.scale,
  'currency_exchange': EzLucide.badgeDollarSign,
  'currency_bitcoin': EzLucide.bitcoin,
  'shield': EzLucide.shield,
  'verified_user': EzLucide.shieldCheck,
  'percent': EzLucide.percent,

  // Income & Salary
  'payments': EzLucide.banknote,
  'attach_money': EzLucide.dollarSign,
  'paid': EzLucide.coins,
  'monetization_on': EzLucide.badgeDollarSign,
  'price_check': EzLucide.receipt,
  'point_of_sale': EzLucide.store,
  'store': EzLucide.store,
  'emoji_events': EzLucide.trophy,
  'workspace_premium': EzLucide.award,
  'sell': EzLucide.tag,

  // Loans & Debt
  'handshake': EzLucide.handshake,
  'request_quote': EzLucide.fileText,
  'credit_score': EzLucide.fileCheck,
  'receipt': EzLucide.receipt,
  'real_estate_agent': EzLucide.house,
  'gavel': EzLucide.gavel,
  'schedule': EzLucide.clock,
  'event_repeat': EzLucide.repeat,
  'sync_alt': EzLucide.refreshCw,

  // Family & Pets
  'family_restroom': EzLucide.users,
  'child_care': EzLucide.baby,
  'child_friendly': EzLucide.baby,
  'stroller': EzLucide.baby,
  'pets': EzLucide.pawPrint,
  'elderly': EzLucide.user,
  'groups': EzLucide.users,
  'people': EzLucide.users,
  'person': EzLucide.user,
  'toys': EzLucide.gamepad2,

  // Travel
  'flight': EzLucide.plane,
  'hotel': EzLucide.hotel,
  'luggage': EzLucide.luggage,
  'beach_access': EzLucide.umbrella,
  'landscape': EzLucide.mountain,
  'explore': EzLucide.compass,
  'map': EzLucide.map,
  'directions_boat': EzLucide.ship,
  'hiking': EzLucide.footprints,
  'attractions': EzLucide.ticket,
  'public': EzLucide.globe,

  // Gifts & Charity
  'card_giftcard': EzLucide.gift,
  'volunteer_activism': EzLucide.heartHandshake,
  'local_florist': EzLucide.flower2,
  'favorite_border': EzLucide.heart,
  'church': EzLucide.church,
  'temple_buddhist': EzLucide.landmark,
  'loyalty': EzLucide.award,
  'stars': EzLucide.star,

  // Work & Tech
  'business_center': EzLucide.briefcase,
  'laptop': EzLucide.laptop,
  'computer': EzLucide.monitor,
  'smartphone': EzLucide.smartphone,
  'cloud': EzLucide.cloud,
  'code': EzLucide.code,
  'print': EzLucide.printer,
  'mail': EzLucide.mail,
  'headset_mic': EzLucide.headset,
  'memory': EzLucide.cpu,
  'subscriptions': EzLucide.playSquare,

  // Other
  'category': EzLucide.layoutGrid,
  'star': EzLucide.star,
  'flag': EzLucide.flag,
  'bookmark': EzLucide.bookmark,
  'label': EzLucide.tag,
  'lightbulb': EzLucide.lightbulb,
  'auto_awesome': EzLucide.sparkles,
  'lock': EzLucide.lock,
  'key': EzLucide.key,
  'eco': EzLucide.leaf,
  'construction': EzLucide.construction,
  'more_horiz': EzLucide.ellipsis,
  'help_outline': EzLucide.circleHelp,
  'push_pin': EzLucide.pin,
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
      (isIncome ? EzLucide.banknote : EzLucide.layoutGrid);
}

/// Crisp Lucide icon mapping for Pro Theme bottom navigation bar slots.
IconData? lucideNavIconForKey(String key) {
  switch (key) {
    case 'home':
      return EzLucide.house;
    case 'transactions':
      return EzLucide.walletCards;
    case 'analytics':
      return EzLucide.chartColumn;
    case 'budgets':
    case 'budgetDetails':
      return EzLucide.chartPie;
    case 'goals':
    case 'goalsDetails':
      return EzLucide.target;
    case 'subscriptions':
      return EzLucide.repeat;
    case 'scheduled':
      return EzLucide.calendarClock;
    case 'loans':
      return EzLucide.handCoins;
    case 'notifications':
      return EzLucide.bell;
    case 'allSpending':
      return EzLucide.receiptText;
    case 'settings':
      return EzLucide.settings;
    case 'more':
      return EzLucide.ellipsis;
    case 'about':
      return EzLucide.circleHelp;
    case 'accountDetails':
      return EzLucide.wallet;
    case 'categoriesDetails':
      return EzLucide.layoutGrid;
    case 'titlesDetails':
      return EzLucide.fileText;
    default:
      return null;
  }
}
