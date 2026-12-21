import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../theme/v2_theme.dart';

enum V2DeviceClass { phone, tablet, desktop }

class V2Breakpoints {
  const V2Breakpoints._();

  static const double tabletMinWidth = 600;
  static const double desktopMinWidth = 1024;

  static V2DeviceClass ofWidth(double width) {
    if (width >= desktopMinWidth) return V2DeviceClass.desktop;
    if (width >= tabletMinWidth) return V2DeviceClass.tablet;
    return V2DeviceClass.phone;
  }

  static V2DeviceClass of(BuildContext context) {
    return ofWidth(MediaQuery.sizeOf(context).width);
  }
}

class V2NavDestination {
  final String id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;

  const V2NavDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });
}

/// Adaptive shell per `kehoach.md` Phase 1:
/// - Phone (`< 600`): Bottom bar (`Tổng quan`, `Duyệt [badge]`, `+` / OCR CTA, `Biểu đồ`, `Khác`).
/// - Tablet & Desktop (`>= 600`): `NavigationRail` + optional 2-column Master-Detail content.
class V2AdaptiveScaffold extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback onPrimaryAction;
  final int pendingBadgeCount;
  final Widget body;
  final String? primaryActionTooltip;

  const V2AdaptiveScaffold({
    super.key,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onPrimaryAction,
    required this.pendingBadgeCount,
    required this.body,
    this.primaryActionTooltip,
  });

  List<V2NavDestination> get _destinations => [
        V2NavDestination(
          id: 'overview',
          label: 'v2.nav.overview'.tr(),
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet_rounded,
        ),
        V2NavDestination(
          id: 'inbox',
          label: 'v2.nav.review'.tr(),
          icon: Icons.swipe_outlined,
          selectedIcon: Icons.swipe_rounded,
          badgeCount: pendingBadgeCount,
        ),
        V2NavDestination(
          id: 'charts',
          label: 'v2.nav.charts'.tr(),
          icon: Icons.donut_large_outlined,
          selectedIcon: Icons.donut_large_rounded,
        ),
        V2NavDestination(
          id: 'more',
          label: 'v2.nav.more'.tr(),
          icon: Icons.tune_outlined,
          selectedIcon: Icons.tune_rounded,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final deviceClass = V2Breakpoints.of(context);
    final destinations = _destinations;
    final effectiveTooltip =
        primaryActionTooltip ?? 'v2.shell.fab_tooltip'.tr();

    if (deviceClass == V2DeviceClass.phone) {
      return Scaffold(
        backgroundColor: c.surfaceBase,
        body: SafeArea(child: body),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            V2Motion.lightHaptic();
            onPrimaryAction();
          },
          tooltip: effectiveTooltip,
          backgroundColor: c.accent,
          foregroundColor: c.accent.computeLuminance() > 0.5
              ? const Color(0xFF0A0B0D)
              : Colors.white,
          elevation: 2,
          child: const Icon(Icons.add_rounded, size: 28),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.surfaceElevated,
            border: Border(top: BorderSide(color: c.borderSubtle)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 66,
              child: Row(
                children: [
                  _PhoneNavButton(
                    dest: destinations[0],
                    selected: selectedIndex == 0,
                    onTap: () => _select(0),
                  ),
                  _PhoneNavButton(
                    dest: destinations[1],
                    selected: selectedIndex == 1,
                    onTap: () => _select(1),
                  ),
                  const SizedBox(width: 60),
                  _PhoneNavButton(
                    dest: destinations[2],
                    selected: selectedIndex == 2,
                    onTap: () => _select(2),
                  ),
                  _PhoneNavButton(
                    dest: destinations[3],
                    selected: selectedIndex == 3,
                    onTap: () => _select(3),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final extended = deviceClass == V2DeviceClass.desktop &&
        MediaQuery.sizeOf(context).width >= 1200;

    return Scaffold(
      backgroundColor: c.surfaceBase,
      body: SafeArea(
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: c.surfaceRail,
                border: Border(right: BorderSide(color: c.borderSubtle)),
              ),
              child: NavigationRail(
                backgroundColor: Colors.transparent,
                extended: extended,
                selectedIndex: selectedIndex,
                onDestinationSelected: _select,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: extended
                      ? FilledButton.icon(
                          onPressed: onPrimaryAction,
                          icon: const Icon(Icons.add_rounded),
                          label: Text('v2.shell.add_or_receipt'.tr()),
                        )
                      : FloatingActionButton.small(
                          onPressed: onPrimaryAction,
                          tooltip: effectiveTooltip,
                          backgroundColor: c.accent,
                          foregroundColor: c.accent.computeLuminance() > 0.5
                              ? const Color(0xFF0A0B0D)
                              : Colors.white,
                          child: const Icon(Icons.add_rounded),
                        ),
                ),
                destinations: [
                  for (final d in destinations)
                    NavigationRailDestination(
                      icon: _BadgedIcon(
                        icon: d.icon,
                        badgeCount: d.badgeCount,
                        badgeColor: c.expense,
                      ),
                      selectedIcon: _BadgedIcon(
                        icon: d.selectedIcon,
                        badgeCount: d.badgeCount,
                        badgeColor: c.expense,
                      ),
                      label: Text(
                        d.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  void _select(int index) {
    V2Motion.selectionHaptic();
    onSelectIndex(index);
  }
}

class _PhoneNavButton extends StatelessWidget {
  final V2NavDestination dest;
  final bool selected;
  final VoidCallback onTap;

  const _PhoneNavButton({
    required this.dest,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    final fg = selected ? c.accent : c.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _BadgedIcon(
                icon: selected ? dest.selectedIcon : dest.icon,
                color: fg,
                badgeCount: dest.badgeCount,
                badgeColor: c.expense,
              ),
              const SizedBox(height: 3),
              Text(
                dest.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.25,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgedIcon extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final int badgeCount;
  final Color badgeColor;

  const _BadgedIcon({
    required this.icon,
    required this.badgeCount,
    required this.badgeColor,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, color: color, size: 23);
    if (badgeCount <= 0) return iconWidget;
    return Badge(
      backgroundColor: badgeColor,
      textColor: Colors.white,
      label: Text(
        badgeCount > 99 ? '99+' : '$badgeCount',
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
      child: iconWidget,
    );
  }
}

/// 2-column Master-Detail layout on Tablet Landscape & Desktop (`>= 760px`),
/// collapsing cleanly to single column on narrow Phone viewports.
class V2MasterDetailLayout extends StatelessWidget {
  final Widget master;
  final Widget detail;
  final double masterRatio;
  final double breakpointWidth;

  const V2MasterDetailLayout({
    super.key,
    required this.master,
    required this.detail,
    this.masterRatio = 0.44,
    this.breakpointWidth = 760,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.v2Colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < breakpointWidth) {
          return master;
        }
        final masterWidth =
            (constraints.maxWidth * masterRatio).clamp(320.0, 520.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: masterWidth, child: master),
            VerticalDivider(width: 1, thickness: 1, color: c.borderSubtle),
            Expanded(child: detail),
          ],
        );
      },
    );
  }
}
