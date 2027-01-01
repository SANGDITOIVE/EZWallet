import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/material.dart';

class NavBarIconData {
  NavBarIconData({
    required this.iconData,
    required this.label,
    this.labelShort,
    required this.navigationIndexedStackIndex,
    this.labelLong = "",
    this.iconSize = 25,
    this.iconScale = 1,
  });

  IconData iconData;
  String label;
  String? labelShort;
  String labelLong;
  int navigationIndexedStackIndex;
  double iconSize;
  double iconScale;
}

Map<String, NavBarIconData> navBarIconsData = getNavBarIconsData();

Map<String, NavBarIconData> getNavBarIconsData() {
  return {
    "home": NavBarIconData(
      iconData: Icons.home_rounded,
      label: "home",
      navigationIndexedStackIndex: 0,
    ),
    "transactions": NavBarIconData(
      iconData: Icons.payments_rounded,
      label: "transactions",
      navigationIndexedStackIndex: 1,
    ),
    "analytics": NavBarIconData(
      iconData: Icons.bar_chart_rounded,
      label: "analytics",
      labelShort: "analytics",
      labelLong: "analytics",
      navigationIndexedStackIndex: 19,
    ),
    "finaMap": NavBarIconData(
      iconData: EzLucide.mapPin,
      label: "FinaMap",
      labelShort: "FinaMap",
      labelLong: "FinaMap — Bản đồ Chi tiêu",
      navigationIndexedStackIndex: 20,
      iconSize: 22,
    ),
    "aiCopilot": NavBarIconData(
      iconData: Icons.blur_circular_rounded,
      label: "v2.ai_copilot.nav_label",
      labelShort: "v2.ai_copilot.nav_label",
      labelLong: "v2.ai_copilot.nav_label_long",
      navigationIndexedStackIndex: 21,
      iconSize: 22,
    ),
    "budgets": NavBarIconData(
      iconData: appStateSettings["outlinedIcons"]
          ? Icons.donut_small_outlined
          : EzLucide.chartPie,
      iconScale: appStateSettings["outlinedIcons"] ? 1 : 0.87,
      iconSize: appStateSettings["outlinedIcons"] ? 24 : 20,
      label: "budgets",
      navigationIndexedStackIndex: 2,
    ),
    "goals": NavBarIconData(
      iconData: Icons.savings_rounded,
      label: "goals",
      labelLong: "spending-and-savings-goals",
      navigationIndexedStackIndex: 14,
    ),
    "subscriptions": NavBarIconData(
      iconData: Icons.event_repeat_rounded,
      label: "subscriptions",
      navigationIndexedStackIndex: 5,
    ),
    "scheduled": NavBarIconData(
      iconData: getTransactionTypeIcon(TransactionSpecialType.upcoming),
      label: "scheduled",
      navigationIndexedStackIndex: 16,
    ),
    "loans": NavBarIconData(
      iconData: getTransactionTypeIcon(TransactionSpecialType.credit),
      label: "loans",
      navigationIndexedStackIndex: 17,
    ),
    "notifications": NavBarIconData(
      iconData: Icons.notifications_rounded,
      label: "notifications",
      navigationIndexedStackIndex: 6,
    ),
    "allSpending": NavBarIconData(
      iconData: Icons.receipt_long_rounded,
      // This icon is pretty cool, could suit it
      // ? Icons.data_thresholding_outlined
      // : Icons.data_thresholding_rounded,
      label: "all-spending",
      labelShort: "summary",
      labelLong: "all-spending-summary",
      navigationIndexedStackIndex: 7,
    ),
    "settings": NavBarIconData(
      iconData: Icons.settings_rounded,
      label: "settings",
      labelLong: "settings-and-customization",
      navigationIndexedStackIndex: 4,
    ),
    "more": NavBarIconData(
      iconData: Icons.more_horiz_rounded,
      label: "more",
      labelShort: "more-short",
      navigationIndexedStackIndex: 4,
    ),
    "about": NavBarIconData(
      iconData: Icons.info_outline_rounded,
      label: "about",
      navigationIndexedStackIndex: 13,
    ),
    "accountDetails": NavBarIconData(
      iconData: Icons.account_balance_wallet_rounded,
      label: "accounts",
      labelLong: "account-details",
      navigationIndexedStackIndex: 9,
    ),
    "budgetDetails": NavBarIconData(
      iconData: appStateSettings["outlinedIcons"]
          ? Icons.donut_small_outlined
          : EzLucide.chartPie,
      label: "budgets",
      labelLong: "budgets-details",
      navigationIndexedStackIndex: 10,
      iconScale: appStateSettings["outlinedIcons"] ? 1 : 0.83,
    ),
    "categoriesDetails": NavBarIconData(
      iconData: Icons.category_rounded,
      label: "categories",
      labelLong: "categories-details",
      navigationIndexedStackIndex: 11,
    ),
    "titlesDetails": NavBarIconData(
      iconData: Icons.text_fields_rounded,
      label: "titles",
      labelLong: "titles-details",
      navigationIndexedStackIndex: 12,
    ),
    "goalsDetails": NavBarIconData(
      iconData: Icons.savings_rounded,
      label: "goals",
      labelLong: "goals-details",
      navigationIndexedStackIndex: 15,
    ),
  };
}
