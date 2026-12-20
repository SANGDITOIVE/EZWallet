import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Build-time configurable default (defaults to `true` per product decision;
/// can be flipped to `false` via `--dart-define=EZWALLET_DEFAULT_RULE_IMPROVEMENT=false`
/// without code changes if a store review requires opt-in).
const bool kDefaultAutoRuleImprovementEnabled = bool.fromEnvironment(
  'EZWALLET_DEFAULT_RULE_IMPROVEMENT',
  defaultValue: true,
);

/// Manages the user preference for anonymous recognition improvement.
class AutoRuleConsentPrefs {
  const AutoRuleConsentPrefs._();

  static const String prefKey = 'auto_rule_improvement_enabled_v1';

  static bool isEnabled(SharedPreferences? prefs) {
    if (prefs == null) return kDefaultAutoRuleImprovementEnabled;
    return prefs.getBool(prefKey) ?? kDefaultAutoRuleImprovementEnabled;
  }

  static Future<void> setEnabled(SharedPreferences? prefs, bool value) async {
    if (prefs == null) return;
    await prefs.setBool(prefKey, value);
  }
}

/// Shows a concise, privacy-first explanation dialog without exposing internal
/// parsing, alignment, quorum, or infrastructure mechanics.
Future<void> showAutoRulePrivacyDetailsDialog(
  BuildContext context, {
  bool isVietnamese = true,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          isVietnamese
              ? 'Cải thiện nhận diện tự động'
              : 'Automatic Recognition Improvement',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          isVietnamese
              ? 'Khi bật tùy chọn này, EZWallet có thể gửi các tín hiệu ẩn danh nhằm cải thiện khả năng nhận diện giao dịch của ứng dụng.\n\n'
                  '• Dữ liệu tài chính cá nhân (số tiền, số dư, số tài khoản, tên người, nội dung chuyển khoản và mã OTP) không bao giờ rời khỏi thiết bị của bạn.\n'
                  '• Tín hiệu không gắn với tài khoản, email hay danh tính cá nhân.\n'
                  '• Bạn có thể tắt tùy chọn này bất kỳ lúc nào trong Cài đặt.'
              : 'When enabled, EZWallet may send anonymous diagnostic signals to improve transaction recognition accuracy.\n\n'
                  '• Personal financial data (amounts, balances, account numbers, names, transfer notes, and OTPs) never leaves your device.\n'
                  '• Signals are never linked to your account, email, or identity.\n'
                  '• You can turn this off anytime in Settings.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: theme.colorScheme.onSurface.withOpacity(0.85),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isVietnamese ? 'Đã hiểu' : 'Got it'),
          ),
        ],
      );
    },
  );
}
