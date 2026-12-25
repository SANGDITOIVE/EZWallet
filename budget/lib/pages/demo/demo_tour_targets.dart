import 'package:budget/database/demoModeManager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Shared string IDs for interactive Demo Mode coach-mark targets (T1–T6).
abstract final class DemoTourTargetIds {
  static const String quickAddPlus = 'demo.target.quick_add_plus';
  static const String quickAddMic = 'demo.target.quick_add_mic';
  static const String quickAddReceipt = 'demo.target.quick_add_receipt';
  static const String quickAddTransfer = 'demo.target.quick_add_transfer';
  static const String voiceSamplePhrase = 'demo.target.voice_sample_phrase';
  static const String voiceStopButton = 'demo.target.voice_stop_button';
  static const String txFormAmountCategory =
      'demo.target.tx_form_amount_category';
  static const String txFormSave = 'demo.target.tx_form_save';
  static const String homeTransactionsTop = 'demo.target.home_transactions_top';

  static const String demoSampleNotifBanner =
      'demo.target.demo_sample_notif_banner';
  static const String pendingBanner = 'demo.target.pending_banner';
  static const String pendingApproveBtn = 'demo.target.pending_approve_btn';
  static const String pendingQuickEditSave =
      'demo.target.pending_quick_edit_save';

  static const String receiptDemoSampleBtn =
      'demo.target.receipt_demo_sample_btn';

  static const String homeNetWorthCard = 'demo.target.home_net_worth_card';
  static const String walletCardStocks = 'demo.target.wallet_card_stocks';
  static const String walletDetailsList = 'demo.target.wallet_details_list';
  static const String transferConfirmBtn = 'demo.target.transfer_confirm_btn';

  static const String stocksPortfolioHeader =
      'demo.target.stocks_portfolio_header';
  static const String stocksFirstHolding = 'demo.target.stocks_first_holding';

  static const String navMoreTab = 'demo.target.nav_more_tab';
  static const String morePluginsCard = 'demo.target.more_plugins_card';
  static const String pluginsSampleRow = 'demo.target.plugins_sample_row';
}

/// Resolved global bounds for an active spotlight target.
class DemoResolvedTarget {
  const DemoResolvedTarget({
    required this.id,
    required this.rect,
    required this.borderRadius,
    required this.context,
  });

  final String id;
  final Rect rect;
  final double borderRadius;
  final BuildContext context;
}

class _TargetEntry {
  const _TargetEntry({
    required this.key,
    required this.borderRadius,
  });

  final GlobalKey key;
  final double borderRadius;
}

/// Lightweight LIFO registry mapping [DemoTourTargetIds] to live [GlobalKey]s.
///
/// Only populated when [DemoModeManager.isActive] is `true`.
class DemoTourRegistry extends ChangeNotifier {
  DemoTourRegistry._();

  static final DemoTourRegistry instance = DemoTourRegistry._();

  final Map<String, List<_TargetEntry>> _entries =
      <String, List<_TargetEntry>>{};
  bool _notifyScheduled = false;

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
      return;
    }
    _notifyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  void register(String id, GlobalKey key, {double borderRadius = 16}) {
    final list = _entries.putIfAbsent(id, () => <_TargetEntry>[]);
    list.removeWhere((e) => identical(e.key, key));
    list.add(_TargetEntry(key: key, borderRadius: borderRadius));
    _scheduleNotify();
  }

  void unregister(String id, GlobalKey key) {
    final list = _entries[id];
    if (list == null) return;
    final before = list.length;
    list.removeWhere((e) => identical(e.key, key));
    if (list.isEmpty) {
      _entries.remove(id);
    }
    if (list.length != before) {
      _scheduleNotify();
    }
  }

  @visibleForTesting
  void clear() {
    _entries.clear();
    _notifyScheduled = false;
    notifyListeners();
  }

  @visibleForTesting
  int get registeredCount {
    var total = 0;
    for (final list in _entries.values) {
      total += list.length;
    }
    return total;
  }

  /// Resolves the most recently registered live target for [id].
  DemoResolvedTarget? resolveTarget(String id, {Rect? viewportBounds}) {
    final list = _entries[id];
    if (list == null || list.isEmpty) return null;

    for (int i = list.length - 1; i >= 0; i--) {
      final entry = list[i];
      final ctx = entry.key.currentContext;
      if (ctx == null || !ctx.mounted) continue;
      final ro = ctx.findRenderObject();
      if (ro is! RenderBox || !ro.attached || !ro.hasSize) continue;
      final size = ro.size;
      if (size.isEmpty || size.width.isNaN || size.height.isNaN) continue;
      final topLeft = ro.localToGlobal(Offset.zero);
      if (topLeft.dx.isNaN || topLeft.dy.isNaN) continue;
      final rect = topLeft & size;
      if (viewportBounds != null && !rect.overlaps(viewportBounds)) {
        // Still return context via fallback if scrolling is needed later,
        // wait: caller calls ensureTargetVisible when resolveTarget returns null.
        continue;
      }
      return DemoResolvedTarget(
        id: id,
        rect: rect,
        borderRadius: entry.borderRadius,
        context: ctx,
      );
    }
    return null;
  }

  /// Attempts to scroll the most recently mounted target for [id] into view.
  Future<bool> ensureTargetVisible(String id) async {
    final list = _entries[id];
    if (list == null || list.isEmpty) return false;

    for (int i = list.length - 1; i >= 0; i--) {
      final ctx = list[i].key.currentContext;
      if (ctx == null || !ctx.mounted) continue;
      try {
        await Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: 0.45,
        );
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }
}

/// Zero-overhead wrapper for interactive Demo Mode coach-mark targets.
///
/// When [DemoModeManager.isActive] is `false`, returns [child] directly with
/// zero state allocation, zero `GlobalKey`, zero listeners, and 0px layout diff.
class DemoTourTarget extends StatelessWidget {
  const DemoTourTarget({
    super.key,
    required this.id,
    required this.child,
    this.borderRadius = 16,
    this.enabled = true,
  });

  final String id;
  final Widget child;
  final double borderRadius;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled || !DemoModeManager.isActive) {
      return child;
    }
    return _ActiveDemoTourTarget(
      id: id,
      borderRadius: borderRadius,
      child: child,
    );
  }
}

class _ActiveDemoTourTarget extends StatefulWidget {
  const _ActiveDemoTourTarget({
    required this.id,
    required this.borderRadius,
    required this.child,
  });

  final String id;
  final double borderRadius;
  final Widget child;

  @override
  State<_ActiveDemoTourTarget> createState() => _ActiveDemoTourTargetState();
}

class _ActiveDemoTourTargetState extends State<_ActiveDemoTourTarget> {
  final GlobalKey _targetKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    DemoTourRegistry.instance.register(
      widget.id,
      _targetKey,
      borderRadius: widget.borderRadius,
    );
  }

  @override
  void didUpdateWidget(covariant _ActiveDemoTourTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      DemoTourRegistry.instance.unregister(oldWidget.id, _targetKey);
      DemoTourRegistry.instance.register(
        widget.id,
        _targetKey,
        borderRadius: widget.borderRadius,
      );
    } else if (oldWidget.borderRadius != widget.borderRadius) {
      DemoTourRegistry.instance.register(
        widget.id,
        _targetKey,
        borderRadius: widget.borderRadius,
      );
    }
  }

  @override
  void dispose() {
    DemoTourRegistry.instance.unregister(widget.id, _targetKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: _targetKey,
      child: widget.child,
    );
  }
}
