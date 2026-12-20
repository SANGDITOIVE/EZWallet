// Path: lib/features/subscriptions/string_cut/subscription_cancel_controller.dart
import 'package:flutter/foundation.dart';

import 'subscription_vm.dart';

/// Kết quả của lần xác nhận huỷ gần nhất (dùng cho Toast + Undo).
@immutable
class CancelConfirmationResult {
  const CancelConfirmationResult({
    required this.items,
    required this.timing,
    required this.yearlySavings,
  });

  final List<SubscriptionVM> items;
  final CancelTiming timing;
  final double yearlySavings;
}

/// Controller thuần Dart quản lý trạng thái màn Subscriptions "Cắt dây".
///
/// **Nguyên tắc an toàn:**
/// - Cắt dây / nhấn giữ / chọn menu **không bao giờ ghi DB**.
/// - Chỉ [confirmCancel] mới gọi [onConfirm] để tầng app ghi vào Drift DB.
class SubscriptionCancelController extends ChangeNotifier {
  SubscriptionCancelController({
    List<SubscriptionVM> initialItems = const <SubscriptionVM>[],
    this.onConfirm,
    this.onUndo,
  }) : _allItems = List<SubscriptionVM>.from(initialItems);

  final Future<void> Function(List<SubscriptionVM> items, CancelTiming timing)?
      onConfirm;
  final Future<void> Function(List<SubscriptionVM> items, CancelTiming timing)?
      onUndo;

  List<SubscriptionVM> _allItems;
  final List<SubscriptionVM> _basket = <SubscriptionVM>[];
  final Set<String> _confirmedIds = <String>{};
  CancelTiming _timing = CancelTiming.atRenewal;
  CancelConfirmationResult? _lastConfirmation;
  bool _isConfirming = false;

  /// Các thẻ đang treo trên dây (chưa nằm trong giỏ và chưa xác nhận huỷ).
  List<SubscriptionVM> get hangingItems => _allItems
      .where((item) =>
          !_confirmedIds.contains(item.id) &&
          !_basket.any((b) => b.id == item.id))
      .toList(growable: false);

  /// Các thẻ đang chờ trong giỏ huỷ (chưa ghi DB).
  List<SubscriptionVM> get basketItems =>
      List<SubscriptionVM>.unmodifiable(_basket);

  CancelTiming get timing => _timing;
  bool get isConfirming => _isConfirming;
  CancelConfirmationResult? get lastConfirmation => _lastConfirmation;

  double get activeMonthlyTotal => hangingItems.fold<double>(
        0.0,
        (double sum, item) => sum + item.monthlyEquivalent,
      );

  double get basketYearlySavings => _basket.fold<double>(
        0.0,
        (double sum, item) => sum + item.yearlyEquivalent,
      );

  /// Đồng bộ lại danh sách từ Stream DB mà không làm mất các thẻ đang nằm tạm trong giỏ.
  void syncItems(List<SubscriptionVM> nextItems) {
    _allItems = List<SubscriptionVM>.from(nextItems);
    final Set<String> validIds = nextItems.map((e) => e.id).toSet();
    _basket.removeWhere((b) => !validIds.contains(b.id));
    _confirmedIds.removeWhere((id) => !validIds.contains(id));
    notifyListeners();
  }

  /// Đưa gói vào giỏ huỷ (chỉ state cục bộ, KHÔNG ghi DB).
  bool markForCancel(SubscriptionVM item) {
    if (_confirmedIds.contains(item.id) ||
        _basket.any((b) => b.id == item.id)) {
      return false;
    }
    _basket.add(item);
    notifyListeners();
    return true;
  }

  /// Trả gói từ giỏ huỷ về lại dây treo (chống cắt nhầm).
  bool restoreFromBasket(String id) {
    final int idx = _basket.indexWhere((b) => b.id == id);
    if (idx < 0) return false;
    _basket.removeAt(idx);
    notifyListeners();
    return true;
  }

  void setTiming(CancelTiming nextTiming) {
    if (_timing == nextTiming) return;
    _timing = nextTiming;
    notifyListeners();
  }

  /// Xác nhận huỷ toàn bộ gói trong giỏ: lúc này mới gọi callback [onConfirm].
  Future<CancelConfirmationResult?> confirmCancel() async {
    if (_basket.isEmpty || _isConfirming) return null;
    _isConfirming = true;
    final List<SubscriptionVM> snapshot = List<SubscriptionVM>.from(_basket);
    final double savings = basketYearlySavings;
    final CancelTiming chosenTiming = _timing;
    notifyListeners();

    try {
      await onConfirm?.call(snapshot, chosenTiming);
      for (final item in snapshot) {
        _confirmedIds.add(item.id);
      }
      _basket.clear();
      _lastConfirmation = CancelConfirmationResult(
        items: snapshot,
        timing: chosenTiming,
        yearlySavings: savings,
      );
      return _lastConfirmation;
    } finally {
      _isConfirming = false;
      notifyListeners();
    }
  }

  /// Hoàn tác lần xác nhận huỷ gần nhất (nếu mô hình dữ liệu hỗ trợ).
  Future<bool> undoLastConfirm() async {
    final CancelConfirmationResult? last = _lastConfirmation;
    if (last == null) return false;
    await onUndo?.call(last.items, last.timing);
    for (final item in last.items) {
      _confirmedIds.remove(item.id);
    }
    _lastConfirmation = null;
    notifyListeners();
    return true;
  }
}
