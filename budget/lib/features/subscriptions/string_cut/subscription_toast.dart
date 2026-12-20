// Path: lib/features/subscriptions/string_cut/subscription_toast.dart
import 'package:flutter/material.dart';

/// Toast pill đen nổi dưới đáy màn hình sau khi xác nhận huỷ gói đăng ký,
/// kèm dấu tick xanh lá, tổng tiết kiệm mỗi năm và nút Hoàn tác tuỳ chọn.
class SubscriptionToast extends StatelessWidget {
  const SubscriptionToast({
    super.key,
    required this.count,
    required this.formattedYearlySavings,
    this.onUndo,
    this.isVi = true,
  });

  final int count;
  final String formattedYearlySavings;
  final VoidCallback? onUndo;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 18),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: const Color(0x28FFFFFF),
            width: 1.0,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: Color(0xFF2BD67B),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 16,
                color: Color(0xFF0A0B0D),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isVi
                        ? 'Đã huỷ $count gói đăng ký'
                        : '$count ${count == 1 ? 'subscription' : 'subscriptions'} cancelled',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    isVi
                        ? 'Tiết kiệm $formattedYearlySavings / năm'
                        : 'Saves $formattedYearlySavings a year',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFB4B4BE),
                    ),
                  ),
                ],
              ),
            ),
            if (onUndo != null) ...<Widget>[
              const SizedBox(width: 10),
              TextButton(
                onPressed: onUndo,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFC3FF26),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  isVi ? 'Hoàn tác' : 'Undo',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
