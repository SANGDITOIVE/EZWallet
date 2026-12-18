import 'dart:math';
import 'dart:ui';
import 'package:budget/functions.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BottomNavBar extends StatefulWidget {
  const BottomNavBar({
    required this.onChanged,
    required this.currentNavigationStackedIndex,
    this.onQuickAddPressed,
    Key? key,
  }) : super(key: key);
  final Function(int) onChanged;
  final VoidCallback? onQuickAddPressed;

  // current
  final int currentNavigationStackedIndex;

  @override
  State<BottomNavBar> createState() => BottomNavBarState();
}

class BottomNavBarState extends State<BottomNavBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _hopController;
  late Animation<double> _hopAnimation;
  int _fromBarIndex = 0;
  int _toBarIndex = 0;

  @override
  void initState() {
    super.initState();
    final initialBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    _fromBarIndex = initialBarIndex;
    _toBarIndex = initialBarIndex;
    _hopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    );
    _hopAnimation = CurvedAnimation(
      parent: _hopController,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant BottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    if (newBarIndex != _toBarIndex) {
      _fromBarIndex = _toBarIndex;
      _toBarIndex = newBarIndex;
      _hopController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _hopController.dispose();
    super.dispose();
  }

  void onItemTapped(int indexOfNavigationBar, {bool allowReApply = false}) {
    int navigationStackedIndex =
        getNavigationStackedIndexFromBarIndex(indexOfNavigationBar);

    if (navigationStackedIndex == widget.currentNavigationStackedIndex &&
        allowReApply == false) {
      if (navigationStackedIndex == 0)
        homePageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 1)
        transactionsListPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 2)
        budgetsListPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 3)
        settingsPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 5)
        subscriptionsPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 7)
        walletDetailsAllSpendingPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 14)
        objectivesListPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 16)
        upcomingOverdueTransactionsStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 17)
        creditDebtTransactionsKey.currentState?.scrollToTop();
    } else {
      widget.onChanged(navigationStackedIndex);
    }
    FocusScope.of(context).unfocus();
  }

  int getNavigationStackedIndexFromBarIndex(int barIndex) {
    if (barIndex == 0) {
      return navBarIconsData[appStateSettings["customNavBarShortcut0"]]
              ?.navigationIndexedStackIndex ??
          0;
    } else if (barIndex == 1) {
      return navBarIconsData[appStateSettings["customNavBarShortcut1"]]
              ?.navigationIndexedStackIndex ??
          1;
    } else if (barIndex == 2) {
      return navBarIconsData[appStateSettings["customNavBarShortcut2"]]
              ?.navigationIndexedStackIndex ??
          17;
    } else if (barIndex == 3) {
      return navBarIconsData[appStateSettings["customNavBarShortcut3"]]
              ?.navigationIndexedStackIndex ??
          7;
    } else {
      return 3;
    }
  }

  int getNavigationBarIndexFromStackedIndex(int stackedIndex) {
    if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut0"]]
                ?.navigationIndexedStackIndex ??
            0))
      return 0;
    else if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut1"]]
                ?.navigationIndexedStackIndex ??
            1))
      return 1;
    else if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut2"]]
                ?.navigationIndexedStackIndex ??
            17))
      return 2;
    else if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut3"]]
                ?.navigationIndexedStackIndex ??
            7))
      return 3;
    else
      return 4;
  }

  NavBarIconData _getIconDataForSlot(int slotIndex) {
    if (slotIndex == 4) {
      return navBarIconsData["more"]!;
    }
    final key = appStateSettings["customNavBarShortcut$slotIndex"];
    return navBarIconsData[key] ?? navBarIconsData["home"]!;
  }

  @override
  Widget build(BuildContext context) {
    context.locale.toString();
    if (getIsFullScreen(context)) return const SizedBox.shrink();

    final int navigationBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryColor = Theme.of(context).colorScheme.primary;

    const double barHeight = 64.0;
    const double orbSize = 48.0;
    const double topProtrusion = 26.0;
    const double totalStackHeight = barHeight + topProtrusion;
    final double bottomSafePadding =
        max(10.0, MediaQuery.paddingOf(context).bottom + 6.0);

    // Luminous orb colors inspired by the hopping liquid-glass reference
    final Color orbCore = Color.lerp(primaryColor, const Color(0xFFDCE83B), 0.35)!;
    final Color orbHighlight = Color.lerp(orbCore, Colors.white, 0.45)!;
    final Color orbShadow = Color.lerp(orbCore, Colors.black, 0.18)!;
    final Color orbIconColor =
        orbCore.computeLuminance() > 0.45 ? const Color(0xFF14161D) : Colors.white;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSafePadding),
      child: SizedBox(
        height: totalStackHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double totalWidth = constraints.maxWidth;
            final double slotWidth = totalWidth / 5;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                // 1. Liquid Glass Floating Pill Bar
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.48 : 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? [
                                      const Color(0xC2242731),
                                      const Color(0xA816181F),
                                    ]
                                  : [
                                      const Color(0xD9FFFFFF),
                                      const Color(0xB8EEF2F7),
                                    ],
                            ),
                            border: Border.all(
                              width: 1.15,
                              color: isDark
                                  ? Colors.white.withOpacity(0.22)
                                  : Colors.white.withOpacity(0.78),
                            ),
                          ),
                          child: Row(
                            children: List.generate(5, (slotIndex) {
                              final bool isSelected =
                                  slotIndex == navigationBarIndex;
                              final NavBarIconData iconData =
                                  _getIconDataForSlot(slotIndex);

                              Widget slotContent;
                              if (isSelected) {
                                // Empty space below the popped-up orb now shows '+' to quick-add
                                slotContent = GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    widget.onQuickAddPressed?.call();
                                  },
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 16),
                                      child: TweenAnimationBuilder<double>(
                                        key: ValueKey('plus_$slotIndex'),
                                        tween: Tween(begin: 0.4, end: 1.0),
                                        duration:
                                            const Duration(milliseconds: 240),
                                        curve: Curves.easeOutBack,
                                        builder: (context, scale, child) =>
                                            Transform.scale(
                                          scale: scale,
                                          child: child,
                                        ),
                                        child: Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isDark
                                                ? Colors.white.withOpacity(0.12)
                                                : primaryColor.withOpacity(0.12),
                                            border: Border.all(
                                              color: isDark
                                                  ? Colors.white.withOpacity(0.24)
                                                  : primaryColor.withOpacity(0.28),
                                              width: 1,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.add_rounded,
                                            size: 21,
                                            color: isDark
                                                ? Colors.white
                                                : primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              } else {
                                final Widget iconWidget = Tooltip(
                                  message: (iconData.labelShort ?? iconData.label)
                                      .tr(),
                                  child: Transform.scale(
                                    scale: iconData.iconScale,
                                    child: Icon(
                                      iconData.iconData,
                                      size: 24,
                                      color: isDark
                                          ? Colors.white.withOpacity(0.72)
                                          : const Color(0xFF3A4050)
                                              .withOpacity(0.78),
                                    ),
                                  ),
                                );

                                if (slotIndex < 4) {
                                  slotContent = CustomizableNavigationBarIcon(
                                    shortcutAppSettingKey:
                                        "customNavBarShortcut$slotIndex",
                                    afterSet: () {
                                      onItemTapped(slotIndex,
                                          allowReApply: true);
                                    },
                                    navigationBarIconBuilder: (_) => Center(
                                      child: iconWidget,
                                    ),
                                  );
                                } else {
                                  slotContent = Center(child: iconWidget);
                                }

                                slotContent = GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    Feedback.forTap(context);
                                    onItemTapped(slotIndex);
                                  },
                                  child: slotContent,
                                );
                              }

                              return SizedBox(
                                width: slotWidth,
                                height: barHeight,
                                child: slotContent,
                              );
                            }),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 2. Hopping Glowing Orb above the active tab
                AnimatedBuilder(
                  animation: _hopAnimation,
                  builder: (context, _) {
                    final double t = _hopAnimation.value;
                    final double fromX = slotWidth * (_fromBarIndex + 0.5);
                    final double toX = slotWidth * (_toBarIndex + 0.5);
                    final double centerX = lerpDouble(fromX, toX, t)!;
                    // Parabolic hop arc
                    final double hopArc = sin(t * pi) * 18.0;
                    final double orbTop = 2.0 - hopArc;
                    final double scalePulse = 1.0 + sin(t * pi) * 0.10;

                    final NavBarIconData activeIconData =
                        _getIconDataForSlot(_toBarIndex);

                    return Positioned(
                      left: centerX - orbSize / 2,
                      top: orbTop,
                      width: orbSize,
                      height: orbSize,
                      child: GestureDetector(
                        onTap: () => onItemTapped(_toBarIndex),
                        child: Transform.scale(
                          scale: scalePulse,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: const Alignment(-0.3, -0.35),
                                radius: 0.9,
                                colors: [
                                  orbHighlight,
                                  orbCore,
                                  orbShadow,
                                ],
                                stops: const [0.0, 0.65, 1.0],
                              ),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.65),
                                width: 1.4,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: orbCore.withOpacity(0.45),
                                  blurRadius: 16,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: Transform.scale(
                                  key: ValueKey(_toBarIndex),
                                  scale: activeIconData.iconScale,
                                  child: Icon(
                                    activeIconData.iconData,
                                    size: 24,
                                    color: orbIconColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class NavBarSpaceButton extends StatelessWidget {
  const NavBarSpaceButton(
      {required this.onPress,
      required this.flex,
      required this.child,
      super.key});
  final VoidCallback onPress;
  final int flex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          Feedback.forTap(context);
          onPress();
        },
        child: child,
      ),
    );
  }
}

class CustomizableNavigationBarIcon extends StatelessWidget {
  const CustomizableNavigationBarIcon({
    required this.navigationBarIconBuilder,
    required this.shortcutAppSettingKey,
    required this.afterSet,
    super.key,
  });
  final Widget Function(NavBarIconData) navigationBarIconBuilder;
  final String shortcutAppSettingKey;
  final VoidCallback afterSet;
  @override
  Widget build(BuildContext context) {
    context.locale.toString();
    NavBarIconData navBarIconData;
    if (navBarIconsData.containsKey(appStateSettings[shortcutAppSettingKey])) {
      navBarIconData =
          navBarIconsData[appStateSettings[shortcutAppSettingKey]]!;
    } else {
      navBarIconData = navBarIconsData["home"]!;
    }

    return GestureDetector(
      onLongPress: () async {
        HapticFeedback.heavyImpact();
        dynamic result = await openBottomSheet(
          context,
          PopupFramework(
            title: "select-shortcut".tr(),
            child: SelectNavBarShortcutPopup(
              shortcutAppSettingKey: shortcutAppSettingKey,
            ),
          ),
        );
        if (result == true) {
          // Refresh this because we want to open up the budgets detail page
          // When the budgets icon is tapped on the more page
          // If budgets were removed
          settingsPageStateKey.currentState?.refreshState();
          // User did choose one
          afterSet();
        }
      },
      child: navigationBarIconBuilder(navBarIconData),
    );
  }
}

class SelectNavBarShortcutPopup extends StatelessWidget {
  const SelectNavBarShortcutPopup(
      {required this.shortcutAppSettingKey, super.key});
  final String shortcutAppSettingKey;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "home",
          onSettings: () {
            pushRoute(context, EditHomePage());
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "transactions",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: TransactionsSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "budgets",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: BudgetSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "goals",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: ObjectiveSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "allSpending",
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "subscriptions",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: SubscriptionSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "scheduled",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: UpcomingOverdueSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "loans",
        ),
      ],
    );
  }
}

class NavBarShortcutSelection extends StatelessWidget {
  const NavBarShortcutSelection({
    required this.shortcutAppSettingKey,
    required this.navBarIconDataKey,
    this.onSettings,
    super.key,
  });

  final String shortcutAppSettingKey;
  final String navBarIconDataKey;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    NavBarIconData iconData = navBarIconsData[navBarIconDataKey]!;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        bottom: 5,
        top: 5,
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButtonStacked(
              filled:
                  appStateSettings[shortcutAppSettingKey] == navBarIconDataKey,
              alignStart: true,
              alignBeside: true,
              padding: onSettings == null
                  ? EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 15)
                  : EdgeInsetsDirectional.only(
                      start: 20,
                      end: 5,
                      top: 3,
                      bottom: 3,
                    ),
              text: iconData.label.tr().capitalizeFirst,
              iconData: iconData.iconData,
              iconScale: iconData.iconScale,
              onTap: () async {
                await updateSettings(shortcutAppSettingKey, navBarIconDataKey,
                    updateGlobalState: false);
                popRoute(context, true);
              },
              infoButton: onSettings == null
                  ? null
                  : IconButton(
                      padding: EdgeInsetsDirectional.all(15),
                      onPressed: onSettings,
                      icon: Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.settings_outlined
                            : Icons.settings_rounded,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
