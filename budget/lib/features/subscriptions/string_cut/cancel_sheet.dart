// Path: lib/features/subscriptions/string_cut/cancel_sheet.dart
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pocket_components.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

import 'subscription_vm.dart';

/// Bottom sheet xác nhận trước khi thực sự ghi DB.
/// Cho phép chọn **"Today"** (dừng ngay) hoặc **"At renewal"** (mặc định: giữ đến hết kỳ).
Future<CancelTiming?> showSubscriptionCancelSheet({
  required BuildContext context,
  required List<SubscriptionVM> items,
  required String formattedYearlySavings,
  required CancelTiming initialTiming,
  required bool isVi,
}) {
  final ProTokens t = context.pro;
  return showModalBottomSheet<CancelTiming>(
    context: context,
    backgroundColor: t.bgElevated2,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(t.isPocket ? 28 : 20),
      ),
    ),
    builder: (BuildContext sheetContext) {
      return _CancelSheetBody(
        items: items,
        formattedYearlySavings: formattedYearlySavings,
        initialTiming: initialTiming,
        isVi: isVi,
      );
    },
  );
}

class _CancelSheetBody extends StatefulWidget {
  const _CancelSheetBody({
    required this.items,
    required this.formattedYearlySavings,
    required this.initialTiming,
    required this.isVi,
  });

  final List<SubscriptionVM> items;
  final String formattedYearlySavings;
  final CancelTiming initialTiming;
  final bool isVi;

  @override
  State<_CancelSheetBody> createState() => _CancelSheetBodyState();
}

class _CancelSheetBodyState extends State<_CancelSheetBody> {
  late CancelTiming _timing;

  @override
  void initState() {
    super.initState();
    _timing = widget.initialTiming;
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;
    final bool isPocket = t.isPocket;
    final int count = widget.items.length;

    final String confirmLabel = widget.isVi
        ? (_timing == CancelTiming.today
            ? 'Huỷ ngay · $count'
            : 'Huỷ khi gia hạn · $count')
        : (_timing == CancelTiming.today
            ? 'Cancel today · $count'
            : 'Cancel at renewal · $count');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: t.borderStrong,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 18),
            // Stacked app icons
            SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(
                  widget.items.length > 5 ? 5 : widget.items.length,
                  (int i) {
                    final SubscriptionVM item = widget.items[i];
                    final badge = CategoryIconResolver.resolveSubscriptionBadge(
                      item.name,
                      fallbackBg: item.badgeColor,
                      style: isPocket ? ProStyle.pocketGlass : ProStyle.okx,
                      categoryIconName: item.categoryIconName,
                    );
                    return Transform.translate(
                      offset: Offset(i == 0 ? 0 : -8.0 * i, 0),
                      child: Transform.rotate(
                        angle: ((i % 3) - 1) * 0.08,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: badge.bg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white,
                              width: 2.5,
                            ),
                            boxShadow: <BoxShadow>[t.shadowAmbient],
                          ),
                          child: Icon(
                            item.icon ?? badge.icon,
                            size: 22,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.isVi
                  ? 'Huỷ $count gói đăng ký?'
                  : 'Cancel $count ${count == 1 ? 'app' : 'apps'}?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: t.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.isVi
                  ? 'Bạn sẽ tiết kiệm ${widget.formattedYearlySavings} mỗi năm. Nếu chọn "Khi gia hạn", gói vẫn hoạt động đến hết kỳ hiện tại.'
                  : "You'd save ${widget.formattedYearlySavings} a year. Everything stays on until each plan renews.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: t.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            ProPillTabs<CancelTiming>(
              expand: true,
              height: 42,
              selected: _timing,
              onSelected: (CancelTiming v) => setState(() => _timing = v),
              items: <({CancelTiming value, String label})>[
                (
                  value: CancelTiming.today,
                  label: widget.isVi ? 'Hôm nay' : 'Today',
                ),
                (
                  value: CancelTiming.atRenewal,
                  label: widget.isVi ? 'Khi gia hạn' : 'At renewal',
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_timing),
                style: FilledButton.styleFrom(
                  backgroundColor: isPocket ? t.pillSelectedBg : t.brandLime,
                  foregroundColor: isPocket ? t.pillSelectedFg : t.textOnAccent,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  confirmLabel,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                widget.isVi ? 'Để sau' : 'Not now',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
