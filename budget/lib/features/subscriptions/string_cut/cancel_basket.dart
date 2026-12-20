// Path: lib/features/subscriptions/string_cut/cancel_basket.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

import 'subscription_vm.dart';

/// Giỏ huỷ cố định ở đáy màn Subscriptions "Cắt dây".
/// - Trống: hiện tiêu đề "Giỏ huỷ" + hướng dẫn kéo cắt dây.
/// - Có ≥ 1 mục: hiển thị các icon xếp chồng lệch nhau (chạm để trả thẻ về dây!),
///   số tiền tiết kiệm mỗi năm và nút pill "Cancel all".
class CancelBasket extends StatelessWidget {
  const CancelBasket({
    super.key,
    required this.items,
    required this.formattedYearlySavings,
    required this.onRestoreItem,
    required this.onCancelAll,
    this.isVi = true,
  });

  final List<SubscriptionVM> items;
  final String formattedYearlySavings;
  final ValueChanged<SubscriptionVM> onRestoreItem;
  final VoidCallback onCancelAll;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final bool isPocket = t.isPocket;
    final bool hasItems = items.isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: isPocket ? (t.isDark ? t.bgElevated2 : t.surface) : t.surface,
        borderRadius: BorderRadius.circular(isPocket ? 22 : 18),
        border: Border.all(
          color: hasItems
              ? (isPocket ? t.pillSelectedBg.withOpacity(0.28) : t.borderStrong)
              : (isPocket ? t.glassBorder : t.borderSubtle),
          width: 1.0,
        ),
        boxShadow: <BoxShadow>[t.shadowAmbient, t.shadowKey],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (hasItems) ...<Widget>[
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (BuildContext context, int index) {
                  final SubscriptionVM item = items[index];
                  final double tilt = ((index % 3) - 1) * 0.08;
                  final badge = CategoryIconResolver.resolveSubscriptionBadge(
                    item.name,
                    fallbackBg: item.badgeColor,
                    style: isPocket ? ProStyle.pocketGlass : ProStyle.okx,
                    categoryIconName: item.categoryIconName,
                  );
                  return Tooltip(
                    message: isVi
                        ? 'Chạm để trả ${item.name} về dây'
                        : 'Tap to restore ${item.name}',
                    child: Semantics(
                      button: true,
                      label: isVi
                          ? 'Trả ${item.name} về dây treo'
                          : 'Restore ${item.name} to rack',
                      child: Pressable(
                        onTap: () {
                          HapticService.instance.play(Haptic.tap);
                          onRestoreItem(item);
                        },
                        child: Transform.rotate(
                          angle: tilt,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: badge.bg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white,
                                width: 2.0,
                              ),
                              boxShadow: <BoxShadow>[t.shadowAmbient],
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: <Widget>[
                                Center(
                                  child: Icon(
                                    item.icon ?? badge.icon,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                                Positioned(
                                  right: -3,
                                  top: -3,
                                  child: Container(
                                    width: 15,
                                    height: 15,
                                    decoration: BoxDecoration(
                                      color: t.pillSelectedBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.undo_rounded,
                                      size: 9,
                                      color: t.pillSelectedFg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      hasItems
                          ? (isVi
                              ? '${items.length} gói chờ huỷ'
                              : '${items.length} to cancel')
                          : (isVi ? 'Giỏ huỷ' : 'Cancel basket'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: t.textPrimary,
                        fontFamilyFallback: const <String>['Inter'],
                      ),
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      layoutBuilder:
                          (Widget? currentChild, List<Widget> previousChildren) {
                        return Stack(
                          alignment: Alignment.centerLeft,
                          children: <Widget>[
                            ...previousChildren,
                            if (currentChild != null) currentChild,
                          ],
                        );
                      },
                      child: Text(
                        hasItems
                            ? (isVi
                                ? 'Tiết kiệm $formattedYearlySavings/năm'
                                : 'Saves $formattedYearlySavings/yr')
                            : (isVi ? 'Trống' : 'Empty'),
                        key: ValueKey<String>(
                          hasItems ? formattedYearlySavings : 'empty',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          color: hasItems ? t.income : t.textSecondary,
                          fontWeight:
                              hasItems ? FontWeight.w600 : FontWeight.w500,
                          fontFamilyFallback: const <String>['Inter'],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                button: true,
                enabled: hasItems,
                child: Pressable(
                  enabled: hasItems,
                  onTap: hasItems ? onCancelAll : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 38,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: hasItems
                          ? (isPocket ? t.pillSelectedBg : t.brandLime)
                          : t.bgElevated,
                      borderRadius: BorderRadius.circular(999),
                      border: hasItems
                          ? null
                          : Border.all(color: t.borderSubtle, width: 1.0),
                    ),
                    child: Text(
                      isVi ? 'Huỷ tất cả' : 'Cancel all',
                      textAlign: TextAlign.center,
                      strutStyle: const StrutStyle(
                        fontSize: 13,
                        height: 1.0,
                        forceStrutHeight: true,
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.0,
                        fontWeight: FontWeight.w700,
                        color: hasItems
                            ? (isPocket ? t.pillSelectedFg : t.textOnAccent)
                            : t.textTertiary,
                        fontFamilyFallback: const <String>['Inter'],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
