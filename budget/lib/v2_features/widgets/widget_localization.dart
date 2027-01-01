import 'dart:ui' as ui;

import 'package:budget/struct/settings.dart';
import 'package:intl/intl.dart';

/// Pure EN/VI string & date localization for home-screen widgets and the
/// in-app Widgets Gallery. Never mixes languages inside a widget.
class WidgetLocalization {
  static const Map<String, Map<String, String>> _strings = {
    'en': {
      'w_add_tx': 'Add transaction',
      'w_transfer': 'Transfer',
      'w_today': 'Spent today',
      'w_add': 'Add',
      'w_scan': 'Scan',
      'w_net_worth': 'Net worth',
      'w_tx_count': '{n} transactions',
      'w_tx_count_one': '{n} transaction',
      'w_budget_month': '{month} budget',
      'w_used': 'Used',
      'w_left': 'Left',
      'w_month_inout': "This month's income / expense",
      'w_income': 'Income',
      'w_expense': 'Expense',
      'w_balance': 'Balance',
      'w_categories': 'Spending categories',
      'w_total': 'Total',
      'w_other': 'Other',
      'w_loans': 'Loans',
      'w_owed_to_you': 'Owed to you',
      'w_you_owe': 'You owe',
      'w_goal': 'Savings goal',
      'w_reached': 'Reached',
      'w_weekly': 'Weekly spending',
      'w_avg': 'Average',
      'w_trend': 'Monthly trend',
      'w_subs': 'Subscriptions & scheduled',
      'w_due_soon': 'Due soon',
      'w_dashboard': 'Dashboard',
      'w_quick_actions': 'Quick actions',
      'w_recent': 'Recent transactions',
      'w_history': 'History',
      'w_goal_short': 'Goal',
      'w_this_month': 'this month',
      'w_due_badge': 'Due',
      'w_overdue_badge': 'Overdue',
      'w_paid_pct': 'Paid',
      'w_remaining': 'remaining',
      'w_next_due': 'Next due: {date}',
      'w_peak': '{amount} peak',
      'w_weekday_mon': 'Mon',
      'w_weekday_tue': 'Tue',
      'w_weekday_wed': 'Wed',
      'w_weekday_thu': 'Thu',
      'w_weekday_fri': 'Fri',
      'w_weekday_sat': 'Sat',
      'w_weekday_sun': 'Sun',
      'w_empty_budget': 'No active budget — Tap to create',
      'w_empty_goal': 'No savings goal — Tap to create',
      'w_empty_subs': 'No upcoming items — Tap to add',
      'w_empty_categories': 'No expenses this month',
      'w_empty_loans': 'No active loans',
      'w_empty_recent': 'No recent transactions',
      'w_empty_trend': 'Not enough data yet',
      'w_tap_to_configure': 'Tap to configure',
      'w_theme_label': 'Widget theme',
      'w_theme_light': 'Light',
      'w_theme_dark': 'Dark',
      'w_config_title': 'Configure Widget',
      'w_config_save': 'Apply Widget',
      'w_config_cancel': 'Cancel',
      'w_hide_amounts': 'Hide amounts',
      'w_hide_amounts_desc': 'Show ••••• instead of balances',
      'w_select_goal': 'Select savings goal',
      'w_select_period': 'Chart period',
      'w_months_3': '3 months',
      'w_months_6': '6 months',
      'w_months_12': '12 months',
      'w_auto_goal': 'Primary goal',
      'w_gallery_title': 'Widgets',
      'w_gallery_subtitle': '14 minimal widgets in Light & Dark themes',
      'w_gallery_hint':
          'All widget numbers update automatically within seconds when your data changes.',
      'w_gallery_badge': '2 themes',
      'w_add_to_home': 'Add to home screen',
      'w_pin_requested': 'Check your home screen to place the widget',
      'w_pin_fallback_title': 'Add widget manually',
      'w_pin_fallback_steps':
          '1. Long-press an empty space on your home screen.\n2. Tap Widgets and find EZwallet.\n3. Drag the widget size you want onto your home screen.',
      'w_size_1x1': 'Compact · 1×1',
      'w_size_2x1': 'Wide Pill · 2×1',
      'w_size_3x1': 'Summary Bar · 3×1',
      'w_size_2x2': 'Square Card · 2×2',
      'w_size_4x2': 'Chart & List · 4×2',
      'w_size_4x4': 'Full Dashboard · 4×4',
      'w_got_it': 'Got it',
      'w_shortcut_actions': 'Shortcuts',
      'w_ai_brief': 'AI Daily Brief',
      'w_ai_brief_today_limit': 'Safe today',
      'w_ai_brief_month_left': 'Month left',
      'w_ai_brief_spent_today': 'Spent today',
      'w_ai_brief_plugin_off':
          'AI Copilot plugin is off — Tap to open Plugin Store',
      'w_ai_brief_empty': 'Set a budget or monthly cap — Tap to configure',
    },
    'vi': {
      'w_add_tx': 'Thêm giao dịch',
      'w_transfer': 'Chuyển khoản',
      'w_today': 'Chi hôm nay',
      'w_add': 'Thêm',
      'w_scan': 'Quét hóa đơn',
      'w_net_worth': 'Tài sản ròng',
      'w_tx_count': '{n} giao dịch',
      'w_tx_count_one': '{n} giao dịch',
      'w_budget_month': 'Ngân sách tháng {m}',
      'w_used': 'Đã dùng',
      'w_left': 'Còn lại',
      'w_month_inout': 'Thu / Chi tháng này',
      'w_income': 'Thu nhập',
      'w_expense': 'Chi tiêu',
      'w_balance': 'Chênh lệch',
      'w_categories': 'Danh mục chi tiêu',
      'w_total': 'Tổng',
      'w_other': 'Khác',
      'w_loans': 'Khoản vay',
      'w_owed_to_you': 'Người khác nợ bạn',
      'w_you_owe': 'Bạn đang nợ',
      'w_goal': 'Mục tiêu tiết kiệm',
      'w_reached': 'Đạt',
      'w_weekly': 'Chi tiêu tuần',
      'w_avg': 'Trung bình',
      'w_trend': 'Xu hướng tháng',
      'w_subs': 'Đăng ký & Lịch hẹn',
      'w_due_soon': 'Sắp đến hạn',
      'w_dashboard': 'Bảng điều khiển',
      'w_quick_actions': 'Thao tác nhanh',
      'w_recent': 'Giao dịch gần đây',
      'w_history': 'Lịch sử',
      'w_goal_short': 'Mục tiêu',
      'w_this_month': 'tháng này',
      'w_due_badge': 'Đến hạn',
      'w_overdue_badge': 'Quá hạn',
      'w_paid_pct': 'Đã trả',
      'w_remaining': 'còn lại',
      'w_next_due': 'Kỳ hạn: {date}',
      'w_peak': 'Đỉnh {amount}',
      'w_weekday_mon': 'T2',
      'w_weekday_tue': 'T3',
      'w_weekday_wed': 'T4',
      'w_weekday_thu': 'T5',
      'w_weekday_fri': 'T6',
      'w_weekday_sat': 'T7',
      'w_weekday_sun': 'CN',
      'w_empty_budget': 'Chưa có ngân sách — Chạm để tạo',
      'w_empty_goal': 'Chưa có mục tiêu — Chạm để tạo',
      'w_empty_subs': 'Không có lịch sắp tới — Chạm để thêm',
      'w_empty_categories': 'Chưa có chi tiêu tháng này',
      'w_empty_loans': 'Chưa có khoản vay',
      'w_empty_recent': 'Chưa có giao dịch gần đây',
      'w_empty_trend': 'Chưa đủ dữ liệu',
      'w_tap_to_configure': 'Chạm để thiết lập',
      'w_theme_label': 'Chủ đề tiện ích',
      'w_theme_light': 'Sáng',
      'w_theme_dark': 'Tối',
      'w_config_title': 'Thiết lập tiện ích',
      'w_config_save': 'Áp dụng tiện ích',
      'w_config_cancel': 'Hủy',
      'w_hide_amounts': 'Ẩn số tiền',
      'w_hide_amounts_desc': 'Hiển thị ••••• thay cho số dư',
      'w_select_goal': 'Chọn mục tiêu tiết kiệm',
      'w_select_period': 'Khoảng thời gian',
      'w_months_3': '3 tháng',
      'w_months_6': '6 tháng',
      'w_months_12': '12 tháng',
      'w_auto_goal': 'Mục tiêu chính',
      'w_gallery_title': 'Tiện ích màn hình chính',
      'w_gallery_subtitle': '14 mẫu tối giản với giao diện Sáng & Tối',
      'w_gallery_hint':
          'Số liệu tự động cập nhật sau vài giây mỗi khi bạn thêm, sửa hoặc xóa giao dịch.',
      'w_gallery_badge': '2 chủ đề',
      'w_add_to_home': 'Thêm vào màn hình chính',
      'w_pin_requested': 'Kiểm tra màn hình chính để đặt tiện ích',
      'w_pin_fallback_title': 'Thêm tiện ích thủ công',
      'w_pin_fallback_steps':
          '1. Nhấn giữ vùng trống trên màn hình chính.\n2. Chọn Tiện ích và tìm EZwallet.\n3. Kéo mẫu tiện ích bạn muốn ra màn hình.',
      'w_size_1x1': 'Nhỏ gọn · 1×1',
      'w_size_2x1': 'Thanh ngang · 2×1',
      'w_size_3x1': 'Thanh tóm tắt · 3×1',
      'w_size_2x2': 'Thẻ vuông · 2×2',
      'w_size_4x2': 'Biểu đồ & Danh sách · 4×2',
      'w_size_4x4': 'Bảng điều khiển · 4×4',
      'w_got_it': 'Đã hiểu',
      'w_shortcut_actions': 'Phím tắt',
      'w_ai_brief': 'Bản tin AI hằng ngày',
      'w_ai_brief_today_limit': 'Nên tiêu hôm nay',
      'w_ai_brief_month_left': 'Còn lại tháng',
      'w_ai_brief_spent_today': 'Đã chi hôm nay',
      'w_ai_brief_plugin_off':
          'Plugin AI Copilot đang tắt — Chạm để mở Kho Plugin',
      'w_ai_brief_empty':
          'Đặt ngân sách hoặc hạn mức tháng — Chạm để thiết lập',
    },
  };

  static const List<String> _enMonthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _enMonthsLong = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static List<String> get requiredKeys => _strings['en']!.keys.toList();

  static Map<String, String> allForLanguage(String lang) {
    final code = normalizeLang(lang);
    return Map<String, String>.unmodifiable(_strings[code]!);
  }

  static String normalizeLang(String? rawLocale) {
    final lower = (rawLocale ?? '').trim().toLowerCase();
    if (lower.startsWith('vi')) return 'vi';
    return 'en';
  }

  /// Resolves the app's configured language (`vi` or `en`).
  /// Follows the phone locale ONLY when `appStateSettings["locale"] == "System"`.
  static String resolveAppLanguage({
    Map<String, dynamic>? settings,
    String? systemLocaleCode,
  }) {
    String? rawLocale;
    if (settings != null) {
      rawLocale = settings['locale']?.toString();
    } else {
      try {
        rawLocale = appStateSettings['locale']?.toString();
      } catch (_) {
        rawLocale = null;
      }
    }

    if (rawLocale == null ||
        rawLocale.trim().isEmpty ||
        rawLocale.trim().toLowerCase() == 'system') {
      final sys = systemLocaleCode ??
          ui.PlatformDispatcher.instance.locale.languageCode;
      return normalizeLang(sys);
    }
    return normalizeLang(rawLocale);
  }

  static String text(String lang, String key, [Map<String, String>? params]) {
    final code = normalizeLang(lang);
    String value = _strings[code]?[key] ?? _strings['en']?[key] ?? key;
    if (params != null) {
      params.forEach((paramKey, paramValue) {
        value = value.replaceAll('{$paramKey}', paramValue);
      });
    }
    return value;
  }

  static String formatTxCount(String lang, int count) {
    final key = (count == 1 && lang != 'vi') ? 'w_tx_count_one' : 'w_tx_count';
    return text(lang, key, {'n': count.toString()});
  }

  static String formatBudgetMonthTitle(String lang, DateTime date) {
    final code = normalizeLang(lang);
    if (code == 'vi') {
      return text(code, 'w_budget_month', {'m': date.month.toString()});
    }
    final monthName = _enMonthsLong[date.month - 1];
    return text(code, 'w_budget_month', {'month': monthName});
  }

  static List<String> weekdayLabels(String lang) {
    final code = normalizeLang(lang);
    return [
      text(code, 'w_weekday_mon'),
      text(code, 'w_weekday_tue'),
      text(code, 'w_weekday_wed'),
      text(code, 'w_weekday_thu'),
      text(code, 'w_weekday_fri'),
      text(code, 'w_weekday_sat'),
      text(code, 'w_weekday_sun'),
    ];
  }

  static String shortMonthLabel(String lang, DateTime date) {
    final code = normalizeLang(lang);
    if (code == 'vi') {
      return 'Th${date.month}';
    }
    return _enMonthsShort[date.month - 1];
  }

  static String shortDayMonth(String lang, DateTime date) {
    final code = normalizeLang(lang);
    if (code == 'vi') {
      return '${date.day} Th${date.month}';
    }
    return DateFormat('MMM d', 'en_US').format(date);
  }
}
