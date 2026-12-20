// Path: lib/features/subscriptions/string_cut/subscription_vm.dart
import 'package:flutter/material.dart';

/// Chu kỳ tính phí của gói đăng ký (tách rời khỏi enum Drift DB).
enum SubscriptionCycle {
  daily,
  weekly,
  monthly,
  yearly,
}

/// Thời điểm huỷ gói đăng ký khi người dùng xác nhận trong bottom sheet.
/// - [today]: dừng ngay (`skipPaid = true`, `endDate = now`).
/// - [atRenewal]: giữ đến hết kỳ hiện tại (`endDate = nextRenewal`).
enum CancelTiming {
  today,
  atRenewal,
}

/// ViewModel thuần Dart tách rời tầng DB cho màn Subscriptions "Cắt dây".
@immutable
class SubscriptionVM {
  const SubscriptionVM({
    required this.id,
    required this.name,
    required this.price,
    required this.cycle,
    required this.nextRenewal,
    this.periodLength = 1,
    this.icon,
    this.categoryIconName,
    this.badgeColor = const Color(0xFF1F2937),
    this.walletName,
    this.payload,
  });

  final String id;
  final String name;
  final double price; // số dương
  final SubscriptionCycle cycle;
  final int periodLength;
  final DateTime nextRenewal;
  final IconData? icon;
  final String? categoryIconName;
  final Color badgeColor;
  final String? walletName;

  /// Đối tượng gốc (ví dụ `Transaction` ở app thật) để callback `onConfirm`
  /// cập nhật DB mà mô-đun UI không cần import Drift.
  final Object? payload;

  int daysUntilRenewal([DateTime? now]) {
    final DateTime base = now ?? DateTime.now();
    final DateTime baseDay = DateTime(base.year, base.month, base.day);
    final DateTime dueDay = DateTime(
      nextRenewal.year,
      nextRenewal.month,
      nextRenewal.day,
    );
    return dueDay.difference(baseDay).inDays;
  }

  /// Quy đổi số tiền mỗi năm theo đúng chu kỳ & periodLength thật.
  double get yearlyEquivalent {
    final int step = periodLength <= 0 ? 1 : periodLength;
    final double absPrice = price.abs();
    switch (cycle) {
      case SubscriptionCycle.daily:
        return absPrice * (365.0 / step);
      case SubscriptionCycle.weekly:
        return absPrice * (52.0 / step);
      case SubscriptionCycle.monthly:
        return absPrice * (12.0 / step);
      case SubscriptionCycle.yearly:
        return absPrice / step;
    }
  }

  /// Quy đổi số tiền mỗi tháng.
  double get monthlyEquivalent => yearlyEquivalent / 12.0;

  /// Dữ liệu mẫu dùng cho debug route / widget test (không ghi DB).
  static List<SubscriptionVM> sampleData() {
    final DateTime now = DateTime.now();
    return <SubscriptionVM>[
      SubscriptionVM(
        id: 'demo_netflix',
        name: 'Netflix',
        price: 260000,
        cycle: SubscriptionCycle.monthly,
        nextRenewal: now.add(const Duration(days: 4)),
        badgeColor: const Color(0xFFB91C1C),
      ),
      SubscriptionVM(
        id: 'demo_spotify',
        name: 'Spotify Duo',
        price: 78000,
        cycle: SubscriptionCycle.monthly,
        nextRenewal: now.add(const Duration(days: 12)),
        badgeColor: const Color(0xFF15803D),
      ),
      SubscriptionVM(
        id: 'demo_icloud',
        name: 'iCloud+ 200GB',
        price: 59000,
        cycle: SubscriptionCycle.monthly,
        nextRenewal: now.add(const Duration(days: 2)),
        badgeColor: const Color(0xFF2563EB),
      ),
      SubscriptionVM(
        id: 'demo_chatgpt',
        name: 'ChatGPT Plus',
        price: 510000,
        cycle: SubscriptionCycle.monthly,
        nextRenewal: now.add(const Duration(days: 19)),
        badgeColor: const Color(0xFF1F2937),
      ),
      SubscriptionVM(
        id: 'demo_youtube',
        name: 'YouTube Premium',
        price: 79000,
        cycle: SubscriptionCycle.monthly,
        nextRenewal: now.add(const Duration(days: 8)),
        badgeColor: const Color(0xFFDC2626),
      ),
      SubscriptionVM(
        id: 'demo_adobe',
        name: 'Adobe CC',
        price: 499000,
        cycle: SubscriptionCycle.monthly,
        nextRenewal: now.add(const Duration(days: 24)),
        badgeColor: const Color(0xFF7C3AED),
      ),
    ];
  }
}
