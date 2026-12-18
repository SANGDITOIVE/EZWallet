import 'dart:math';

import 'package:budget/main.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// All customizable tabs that can be placed on the bottom navigation bar
/// (maximum 3 tabs; "more" / "Thêm" is always pinned as the final tab).
const List<String> kAllCustomizableNavBarTabs = <String>[
  'home',
  'transactions',
  'allSpending',
  'budgets',
  'goals',
  'loans',
  'subscriptions',
  'scheduled',
];

const List<String> kDefaultNavBarTabs = <String>[
  'home',
  'transactions',
  'allSpending',
];

/// Returns the ordered list of active custom tabs on the bottom nav bar (1..3 items).
List<String> getActiveNavBarTabKeys() {
  final List<String> active = <String>[];
  for (int i = 0; i < 3; i++) {
    final dynamic raw = appStateSettings['customNavBarShortcut$i'];
    if (raw is String &&
        raw.isNotEmpty &&
        kAllCustomizableNavBarTabs.contains(raw) &&
        navBarIconsData.containsKey(raw) &&
        !active.contains(raw)) {
      active.add(raw);
    }
  }
  if (active.isEmpty) {
    return List<String>.from(kDefaultNavBarTabs);
  }
  return active;
}

/// Returns whether [tabKey] is currently displayed on the bottom navigation bar.
bool isTabPinnedOnNavBar(String tabKey) {
  return getActiveNavBarTabKeys().contains(tabKey);
}

/// Persists 1..3 ordered tab keys to `customNavBarShortcut0..2` and refreshes
/// both the bottom navigation bar and the "More" ("Thêm") screen.
Future<void> saveCustomNavBarTabs(List<String> orderedKeys) async {
  final List<String> cleaned = <String>[];
  for (final String key in orderedKeys) {
    if (kAllCustomizableNavBarTabs.contains(key) &&
        navBarIconsData.containsKey(key) &&
        !cleaned.contains(key)) {
      cleaned.add(key);
      if (cleaned.length == 3) break;
    }
  }
  if (cleaned.isEmpty) {
    cleaned.add('home');
  }

  for (int i = 0; i < 3; i++) {
    final String value = i < cleaned.length ? cleaned[i] : '';
    await updateSettings(
      'customNavBarShortcut$i',
      value,
      updateGlobalState: false,
    );
  }

  pageNavigationFrameworkKey.currentState?.refreshNavBar();
  settingsPageStateKey.currentState?.refreshState();
}

/// Payload carried during drag-and-drop in [CustomizeNavBarPage].
class _NavTabDragData {
  final String tabKey;
  final int? fromSlotIndex; // null when dragged from the "More" pool

  const _NavTabDragData({
    required this.tabKey,
    this.fromSlotIndex,
  });
}

class CustomizeNavBarPage extends StatefulWidget {
  const CustomizeNavBarPage({super.key});

  @override
  State<CustomizeNavBarPage> createState() => _CustomizeNavBarPageState();
}

class _CustomizeNavBarPageState extends State<CustomizeNavBarPage> {
  // Fixed 3-slot model: each slot holds a tab key or null when empty.
  late List<String?> _slots;
  bool _isDraggingFromBar = false;

  @override
  void initState() {
    super.initState();
    _loadSlotsFromSettings();
  }

  void _loadSlotsFromSettings() {
    final active = getActiveNavBarTabKeys();
    _slots = List<String?>.generate(
      3,
      (i) => i < active.length ? active[i] : null,
    );
  }

  List<String> get _activeTabs =>
      _slots.whereType<String>().toList(growable: false);

  List<String> get _poolTabs => kAllCustomizableNavBarTabs
      .where((key) => !_slots.contains(key))
      .toList(growable: false);

  Future<void> _commitSlots() async {
    final active = _activeTabs;
    if (active.isEmpty) return;
    await saveCustomNavBarTabs(active);
  }

  void _handleDropOnSlot(int targetSlotIndex, _NavTabDragData data) {
    HapticFeedback.mediumImpact();
    setState(() {
      _isDraggingFromBar = false;
      final String? existingInTarget = _slots[targetSlotIndex];

      if (data.fromSlotIndex != null) {
        // Reorder / swap within the demo menu bar
        final int fromIdx = data.fromSlotIndex!;
        if (fromIdx == targetSlotIndex) return;
        _slots[targetSlotIndex] = data.tabKey;
        _slots[fromIdx] = existingInTarget;
      } else {
        // Dragged from the "More" pool into a bar slot
        final int duplicateIdx = _slots.indexOf(data.tabKey);
        if (duplicateIdx != -1) {
          _slots[duplicateIdx] = existingInTarget;
        }
        _slots[targetSlotIndex] = data.tabKey;
      }
    });
    _commitSlots();
  }

  void _handleRemoveFromBar(int slotIndex) {
    if (_activeTabs.length <= 1) {
      HapticFeedback.vibrate();
      final isVi = isVietnameseLocale(context);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Thanh menu cần giữ lại ít nhất 1 tab.'
                : 'Keep at least 1 tab on the menu bar.',
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _isDraggingFromBar = false;
      _slots[slotIndex] = null;
    });
    _commitSlots();
  }

  void _handleQuickAddFromPool(String tabKey) {
    final int emptyIdx = _slots.indexOf(null);
    if (emptyIdx == -1) {
      HapticFeedback.selectionClick();
      final isVi = isVietnameseLocale(context);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã đủ tối đa 3 tab. Kéo thả đè lên 1 tab trên thanh menu để thay thế.'
                : 'Maximum 3 tabs reached. Drag onto an existing slot to replace it.',
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _slots[emptyIdx] = tabKey;
    });
    _commitSlots();
  }

  void _resetToDefault() {
    HapticFeedback.mediumImpact();
    setState(() {
      _isDraggingFromBar = false;
      _slots = List<String?>.from(kDefaultNavBarTabs);
    });
    _commitSlots();
  }

  String _labelForTab(String key, bool isVi) {
    switch (key) {
      case 'home':
        return isVi ? 'Trang chủ' : 'Home';
      case 'transactions':
        return isVi ? 'Giao dịch' : 'Transactions';
      case 'allSpending':
        return isVi ? 'Tổng kết' : 'Summary';
      case 'budgets':
        return isVi ? 'Ngân sách' : 'Budgets';
      case 'goals':
        return isVi ? 'Mục tiêu' : 'Goals';
      case 'loans':
        return isVi ? 'Vay & Nợ' : 'Loans';
      case 'subscriptions':
        return isVi ? 'Đăng ký' : 'Subscriptions';
      case 'scheduled':
        return isVi ? 'Định kỳ' : 'Scheduled';
      default:
        final data = navBarIconsData[key];
        return (data?.labelShort ?? data?.label ?? key).tr();
    }
  }

  String _fullNameForTab(String key, bool isVi) {
    switch (key) {
      case 'home':
        return isVi ? 'Trang chủ' : 'Home';
      case 'transactions':
        return isVi ? 'Giao dịch' : 'Transactions';
      case 'allSpending':
        return isVi ? 'Tổng quan chi tiêu' : 'Spending Summary';
      case 'budgets':
        return isVi ? 'Ngân sách' : 'Budgets';
      case 'goals':
        return isVi ? 'Mục tiêu' : 'Goals';
      case 'loans':
        return isVi ? 'Khoản vay & Nợ' : 'Loans & Debt';
      case 'subscriptions':
        return isVi ? 'Gói đăng ký' : 'Subscriptions';
      case 'scheduled':
        return isVi ? 'Giao dịch định kỳ' : 'Scheduled';
      default:
        return _labelForTab(key, isVi);
    }
  }

  Color _accentForTab(String key) {
    switch (key) {
      case 'home':
        return const Color(0xFF2563EB);
      case 'transactions':
        return const Color(0xFF0284C7);
      case 'allSpending':
        return const Color(0xFF0EA5E9);
      case 'budgets':
        return const Color(0xFFD97706);
      case 'goals':
        return const Color(0xFFE11D48);
      case 'loans':
        return const Color(0xFFCA8A04);
      case 'subscriptions':
        return const Color(0xFF0D9488);
      case 'scheduled':
        return const Color(0xFF16A34A);
      default:
        return NotionColors.notionBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVi = isVietnameseLocale(context);
    final bgColor = isDark ? const Color(0xFF101318) : const Color(0xFFF7F9FC);
    final surfaceColor = isDark ? const Color(0xFF181D26) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF2A3241) : const Color(0xFFE5EAF2);
    final textPrimary =
        isDark ? const Color(0xFFF3F4F6) : const Color(0xFF1A2233);
    final textSecondary =
        isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

    final activeCount = _activeTabs.length;
    final poolTabs = _poolTabs;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: textPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isVi ? 'Tùy chỉnh thanh menu' : 'Customize Menu Bar',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _resetToDefault,
            child: Text(
              isVi ? 'Mặc định' : 'Reset',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: NotionColors.notionBlue,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Section 1: Live Demo Menu Bar
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isVi ? 'THANH MENU HIỆN TẠI' : 'ACTIVE MENU BAR',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: textSecondary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: NotionColors.notionBlue.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$activeCount / 3',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: NotionColors.notionBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isVi
                              ? 'Kéo tab từ danh sách bên dưới thả vào ô trên thanh menu, kéo đổi vị trí giữa các ô, hoặc kéo ra ngoài để chuyển về mục Thêm.'
                              : 'Drag tabs from below onto the bar, drag between slots to reorder, or drag out to move them into More.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textSecondary,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 22),
                        _DemoLiquidGlassNavBar(
                          slots: _slots,
                          isDark: isDark,
                          isVi: isVi,
                          labelBuilder: (key) => _labelForTab(key, isVi),
                          onDropOnSlot: _handleDropOnSlot,
                          onRemoveSlot: _handleRemoveFromBar,
                          onDragBarTabChanged: (dragging) {
                            if (_isDraggingFromBar != dragging) {
                              setState(() => _isDraggingFromBar = dragging);
                            }
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Section 2: Pool of available tabs (also a drop target to remove from bar)
                  DragTarget<_NavTabDragData>(
                    onWillAcceptWithDetails: (details) =>
                        details.data.fromSlotIndex != null,
                    onAcceptWithDetails: (details) {
                      final idx = details.data.fromSlotIndex;
                      if (idx != null) {
                        _handleRemoveFromBar(idx);
                      }
                    },
                    builder: (context, candidateData, rejectedData) {
                      final bool isHoveringRemove = candidateData.isNotEmpty;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isHoveringRemove
                              ? const Color(0xFFDC2626)
                                  .withOpacity(isDark ? 0.16 : 0.07)
                              : surfaceColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isHoveringRemove
                                ? const Color(0xFFDC2626)
                                : (_isDraggingFromBar
                                    ? const Color(0xFFDC2626).withOpacity(0.45)
                                    : borderColor),
                            width: isHoveringRemove ? 1.8 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    isHoveringRemove
                                        ? (isVi
                                            ? 'THẢ VÀO ĐÂY ĐỂ CHUYỂN VỀ MỤC THÊM'
                                            : 'DROP HERE TO MOVE TO MORE')
                                        : (isVi
                                            ? 'CÁC TAB TRONG MỤC THÊM'
                                            : 'TABS IN MORE'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                      color: isHoveringRemove ||
                                              _isDraggingFromBar
                                          ? const Color(0xFFDC2626)
                                          : textSecondary,
                                    ),
                                  ),
                                ),
                                if (_isDraggingFromBar)
                                  Icon(
                                    Icons.move_to_inbox_rounded,
                                    size: 16,
                                    color: const Color(0xFFDC2626),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isVi
                                  ? 'Những tab nằm ở đây sẽ xuất hiện trong mục Thêm và không hiển thị ở thanh menu dưới.'
                                  : 'Tabs listed here appear inside the More tab and stay hidden from the bottom bar.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: textSecondary,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (poolTabs.isEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                child: Center(
                                  child: Text(
                                    isVi
                                        ? 'Tất cả tab đều đang được dùng.'
                                        : 'All tabs are currently placed.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              )
                            else
                              Column(
                                children: [
                                  for (int i = 0; i < poolTabs.length; i++) ...[
                                    if (i > 0) const SizedBox(height: 8),
                                    _DraggablePoolTabTile(
                                      tabKey: poolTabs[i],
                                      label: _fullNameForTab(poolTabs[i], isVi),
                                      shortLabel:
                                          _labelForTab(poolTabs[i], isVi),
                                      iconData:
                                          navBarIconsData[poolTabs[i]]!.iconData,
                                      accentColor: _accentForTab(poolTabs[i]),
                                      isDark: isDark,
                                      textColor: textPrimary,
                                      canQuickAdd: _slots.contains(null),
                                      onQuickAdd: () =>
                                          _handleQuickAddFromPool(poolTabs[i]),
                                    ),
                                  ],
                                ],
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive demo replica of the Liquid Glass bottom navigation bar.
class _DemoLiquidGlassNavBar extends StatelessWidget {
  final List<String?> slots;
  final bool isDark;
  final bool isVi;
  final String Function(String key) labelBuilder;
  final void Function(int slotIndex, _NavTabDragData data) onDropOnSlot;
  final void Function(int slotIndex) onRemoveSlot;
  final ValueChanged<bool> onDragBarTabChanged;

  const _DemoLiquidGlassNavBar({
    required this.slots,
    required this.isDark,
    required this.isVi,
    required this.labelBuilder,
    required this.onDropOnSlot,
    required this.onRemoveSlot,
    required this.onDragBarTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    const double barHeight = 68.0;
    const double fabDiameter = 48.0;
    const double fabRadius = fabDiameter / 2;
    const double totalHeight = barHeight + fabRadius;

    final Color barBg =
        isDark ? const Color(0xFF232B39) : const Color(0xFFF0F4FA);
    final Color barBorder =
        isDark ? const Color(0xFF364155) : const Color(0xFFD9E3F2);

    return SizedBox(
      height: totalHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double totalWidth = constraints.maxWidth;
          final double centerX = totalWidth / 2;
          const double centerGap = 62.0;
          final double wingWidth = max(40.0, (totalWidth - centerGap) / 2);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Demo bar surface
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: barHeight,
                child: Container(
                  decoration: BoxDecoration(
                    color: barBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: barBorder, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.28 : 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Left wing: Slot 0 & Slot 1
                      SizedBox(
                        width: wingWidth,
                        child: Row(
                          children: [
                            Expanded(child: _buildDropSlot(context, 0)),
                            Expanded(child: _buildDropSlot(context, 1)),
                          ],
                        ),
                      ),
                      const SizedBox(width: centerGap),
                      // Right wing: Slot 2 & Fixed "More"
                      SizedBox(
                        width: wingWidth,
                        child: Row(
                          children: [
                            Expanded(child: _buildDropSlot(context, 2)),
                            Expanded(child: _buildFixedMoreSlot()),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Center '+' FAB preview
              Positioned(
                left: centerX - fabRadius,
                top: 0,
                width: fabDiameter,
                height: fabDiameter,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: NotionColors.notionBlue,
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.28)
                          : Colors.white,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: NotionColors.notionBlue.withOpacity(0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDropSlot(BuildContext context, int slotIndex) {
    final String? tabKey = slots[slotIndex];
    final Color activeColor =
        isDark ? Colors.white.withOpacity(0.92) : const Color(0xFF1A2233);

    return DragTarget<_NavTabDragData>(
      onWillAcceptWithDetails: (details) => true,
      onAcceptWithDetails: (details) => onDropOnSlot(slotIndex, details.data),
      builder: (context, candidateData, rejectedData) {
        final bool isHovered = candidateData.isNotEmpty;

        Widget slotContent;
        if (tabKey == null) {
          slotContent = AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: isHovered
                  ? NotionColors.notionBlue.withOpacity(0.18)
                  : (isDark
                      ? Colors.white.withOpacity(0.04)
                      : Colors.white.withOpacity(0.55)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isHovered
                    ? NotionColors.notionBlue
                    : (isDark
                        ? Colors.white.withOpacity(0.18)
                        : const Color(0xFFB8C7E0)),
                width: isHovered ? 1.8 : 1.0,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_circle_outline_rounded,
                    size: 18,
                    color: isHovered
                        ? NotionColors.notionBlue
                        : (isDark ? Colors.white54 : const Color(0xFF7B8CA6)),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isVi ? 'Trống' : 'Empty',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: isHovered
                            ? NotionColors.notionBlue
                            : (isDark
                                ? Colors.white54
                                : const Color(0xFF7B8CA6)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          final iconData = navBarIconsData[tabKey]!;
          final label = labelBuilder(tabKey);
          final Widget tile = AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: isHovered
                  ? NotionColors.notionBlue.withOpacity(0.18)
                  : (isDark ? const Color(0xFF2F3A4D) : Colors.white),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isHovered
                    ? NotionColors.notionBlue
                    : (isDark
                        ? Colors.white.withOpacity(0.12)
                        : const Color(0xFFD5E1F3)),
                width: isHovered ? 1.8 : 1.0,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        iconData.iconData,
                        size: 19,
                        color: slotIndex == 0
                            ? const Color(0xFF0088FF)
                            : activeColor,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: slotIndex == 0
                                ? const Color(0xFF0088FF)
                                : activeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: -4,
                  right: -4,
                  child: GestureDetector(
                    onTap: () => onRemoveSlot(slotIndex),
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF475569)
                            : const Color(0xFFCBD5E1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 11,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );

          slotContent = Draggable<_NavTabDragData>(
            data: _NavTabDragData(tabKey: tabKey, fromSlotIndex: slotIndex),
            onDragStarted: () {
              HapticFeedback.lightImpact();
              onDragBarTabChanged(true);
            },
            onDragEnd: (_) => onDragBarTabChanged(false),
            onDraggableCanceled: (_, __) => onDragBarTabChanged(false),
            feedback: _DragTabFeedbackPill(
              iconData: iconData.iconData,
              label: label,
              isDark: isDark,
            ),
            childWhenDragging: Opacity(
              opacity: 0.3,
              child: tile,
            ),
            child: tile,
          );
        }

        return slotContent;
      },
    );
  }

  Widget _buildFixedMoreSlot() {
    final moreData = navBarIconsData['more']!;
    final Color mutedColor =
        isDark ? Colors.white.withOpacity(0.55) : const Color(0xFF64748B);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.04)
            : Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(moreData.iconData, size: 19, color: mutedColor),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isVi ? 'Thêm' : 'More',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraggablePoolTabTile extends StatelessWidget {
  final String tabKey;
  final String label;
  final String shortLabel;
  final IconData iconData;
  final Color accentColor;
  final bool isDark;
  final Color textColor;
  final bool canQuickAdd;
  final VoidCallback onQuickAdd;

  const _DraggablePoolTabTile({
    required this.tabKey,
    required this.label,
    required this.shortLabel,
    required this.iconData,
    required this.accentColor,
    required this.isDark,
    required this.textColor,
    required this.canQuickAdd,
    required this.onQuickAdd,
  });

  @override
  Widget build(BuildContext context) {
    final Widget card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF202734) : const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF2E384B) : const Color(0xFFE3EAF4),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.drag_indicator_rounded,
            size: 18,
            color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              iconData,
              size: 19,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onQuickAdd,
            icon: Icon(
              Icons.add_circle_outline_rounded,
              size: 20,
              color: canQuickAdd
                  ? NotionColors.notionBlue
                  : (isDark ? Colors.white30 : const Color(0xFFCBD5E1)),
            ),
          ),
        ],
      ),
    );

    return Draggable<_NavTabDragData>(
      data: _NavTabDragData(tabKey: tabKey),
      onDragStarted: () => HapticFeedback.lightImpact(),
      feedback: _DragTabFeedbackPill(
        iconData: iconData,
        label: shortLabel,
        isDark: isDark,
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: card,
      ),
      child: card,
    );
  }
}

class _DragTabFeedbackPill extends StatelessWidget {
  final IconData iconData;
  final String label;
  final bool isDark;

  const _DragTabFeedbackPill({
    required this.iconData,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1F2937) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: NotionColors.notionBlue,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: NotionColors.notionBlue.withOpacity(0.24),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(iconData, size: 20, color: NotionColors.notionBlue),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1A2233),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
