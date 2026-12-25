import 'dart:async';

import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/demo_feature_tour.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Real user-action events emitted by screens while inside Demo Mode.
abstract final class DemoTourEvents {
  static const String quickAddOpened = 'quick_add_opened';
  static const String voiceSimulatedOpened = 'voice_simulated_opened';
  static const String voiceLiveStarted = 'voice_live_started';
  static const String txFormOpened = 'tx_form_opened';
  static const String txSaved = 'tx_saved';

  static const String sampleNotifTapped = 'sample_notif_tapped';
  static const String pendingQueueOpened = 'pending_queue_opened';
  static const String pendingApproved = 'pending_approved';

  static const String receiptScannerOpened = 'receipt_scanner_opened';

  static const String walletStocksSelected = 'wallet_stocks_selected';
  static const String transferCompleted = 'transfer_completed';

  static const String stocksDetailOpened = 'stocks_detail_opened';
  static const String stockTickerOpened = 'stock_ticker_opened';

  static const String moreTabOpened = 'more_tab_opened';
  static const String pluginsHubOpened = 'plugins_hub_opened';
  static const String pluginDemoPreviewed = 'plugin_demo_previewed';
}

/// Definition of a single coach-mark step inside a demo tour.
class DemoTourStep {
  const DemoTourStep({
    required this.id,
    required this.targetId,
    required this.message,
    this.activeSubTargetIds = const <String>[],
    this.advanceOnEvents = const <String>{},
    this.consumeTapToAdvance = false,
    this.onEnter,
    this.onAdvance,
    this.completeDelay = Duration.zero,
    this.missingTargetTimeout = const Duration(milliseconds: 2400),
  });

  final String id;

  /// Primary target id (also used as fallback if none of [activeSubTargetIds] resolve).
  final String targetId;

  /// Optional ordered list of sub-targets (highest priority first) allowing a
  /// single step to follow overlays/sheets seamlessly without adding a "Next" button.
  final List<String> activeSubTargetIds;

  /// Copy matching `ONBOARDING_COPY.md` Section 9 (strictly <= 12 words).
  final String Function(bool isVi, DemoTourController ctrl) message;

  /// Real user action event(s) that advance this step.
  final Set<String> advanceOnEvents;

  /// True for pure observation steps where tapping the highlighted area confirms & advances.
  final bool consumeTapToAdvance;

  final Future<void> Function(DemoTourController ctrl)? onEnter;
  final Future<void> Function(DemoTourController ctrl)? onAdvance;
  final Duration completeDelay;
  final Duration missingTargetTimeout;

  /// Ordered target candidate IDs checked from highest priority to primary.
  List<String> get candidateTargetIds => activeSubTargetIds.isEmpty
      ? <String>[targetId]
      : <String>[...activeSubTargetIds, if (!activeSubTargetIds.contains(targetId)) targetId];
}

/// Immutable snapshot consumed by [DemoTourOverlayHost].
class DemoTourState {
  const DemoTourState({
    this.tour,
    this.stepIndex = 0,
    this.totalSteps = 0,
    this.currentStep,
    this.showEndCard = false,
    this.showSampleNotifBanner = false,
    this.isVoiceSimulated = true,
    this.wrongTapRevision = 0,
    this.wrongTapHintVisible = false,
  });

  final DemoFeatureTour? tour;
  final int stepIndex;
  final int totalSteps;
  final DemoTourStep? currentStep;
  final bool showEndCard;
  final bool showSampleNotifBanner;
  final bool isVoiceSimulated;
  final int wrongTapRevision;
  final bool wrongTapHintVisible;

  bool get isVisible =>
      tour != null && (currentStep != null || showEndCard || showSampleNotifBanner);
}

/// Controller driving the 6 interactive Demo Mode feature tours (T1–T6).
///
/// Safety guarantees:
/// - Only active while [DemoModeManager.isActive] is `true`.
/// - Zero "Next" buttons: advances solely via real user events or target tap
///   on observation steps.
/// - Auto-skips missing targets after timeout and logs via `debugPrint` so the
///   user can never get stuck.
class DemoTourController extends ChangeNotifier {
  DemoTourController._() {
    DemoModeManager.activeTourNotifier.addListener(_onActiveTourChanged);
    DemoModeManager.activeNotifier.addListener(_onDemoActiveChanged);
  }

  static final DemoTourController instance = DemoTourController._();

  /// Optional override for fast deterministic tests.
  @visibleForTesting
  Duration? missingTargetTimeoutOverride;

  /// Optional override for completeDelay in tests.
  @visibleForTesting
  Duration? completeDelayOverride;

  /// Optional custom tour definitions override for isolated unit/widget tests.
  @visibleForTesting
  List<DemoTourStep> Function(DemoFeatureTour tour)? stepsBuilderOverride;

  /// Optional callback fired whenever a step is skipped due to missing target.
  @visibleForTesting
  void Function(String stepId, String targetId)? onTargetSkipped;

  DemoFeatureTour? _activeTour;
  List<DemoTourStep> _steps = const <DemoTourStep>[];
  int _stepIndex = 0;
  bool _showEndCard = false;
  bool _showSampleNotifBanner = false;
  bool _isVoiceSimulated = true;
  int _wrongTapRevision = 0;
  bool _wrongTapHintVisible = false;
  bool _advancing = false;
  int _tourGeneration = 0;

  Timer? _missingTargetTimer;
  Timer? _wrongTapTimer;
  Timer? _completeDelayTimer;

  DemoTourState get state => DemoTourState(
        tour: _activeTour,
        stepIndex: _stepIndex,
        totalSteps: _steps.length,
        currentStep:
            (_activeTour != null && !_showEndCard && _stepIndex < _steps.length)
                ? _steps[_stepIndex]
                : null,
        showEndCard: _showEndCard,
        showSampleNotifBanner: _showSampleNotifBanner,
        isVoiceSimulated: _isVoiceSimulated,
        wrongTapRevision: _wrongTapRevision,
        wrongTapHintVisible: _wrongTapHintVisible,
      );

  bool get isTourActive => _activeTour != null && !_showEndCard;
  bool get showEndCard => _showEndCard;
  bool get showSampleNotifBanner => _showSampleNotifBanner;
  bool get isVoiceSimulated => _isVoiceSimulated;

  String? get currentStepId => state.currentStep?.id;

  /// Returns all step definitions for a given [tour].
  /// Exposed for unit tests to audit copy length, localization, and rules.
  static List<DemoTourStep> buildStepsForTour(DemoFeatureTour tour) {
    switch (tour) {
      case DemoFeatureTour.voice:
        return <DemoTourStep>[
          DemoTourStep(
            id: 't1_s1',
            targetId: DemoTourTargetIds.quickAddPlus,
            advanceOnEvents: const <String>{DemoTourEvents.quickAddOpened},
            message: (isVi, _) => isVi
                ? 'Bấm nút cộng để thêm giao dịch.'
                : 'Tap plus to add a transaction.',
          ),
          DemoTourStep(
            id: 't1_s2',
            targetId: DemoTourTargetIds.quickAddMic,
            advanceOnEvents: const <String>{
              DemoTourEvents.voiceSimulatedOpened,
              DemoTourEvents.voiceLiveStarted,
            },
            message: (isVi, _) => isVi
                ? 'Chọn biểu tượng micro để nói.'
                : 'Tap the microphone to speak.',
          ),
          DemoTourStep(
            id: 't1_s3',
            targetId: DemoTourTargetIds.voiceSamplePhrase,
            activeSubTargetIds: const <String>[
              DemoTourTargetIds.voiceSamplePhrase,
              DemoTourTargetIds.voiceStopButton,
            ],
            advanceOnEvents: const <String>{DemoTourEvents.txFormOpened},
            message: (isVi, ctrl) => ctrl.isVoiceSimulated
                ? (isVi
                    ? 'Chọn một câu mẫu bên dưới (mô phỏng).'
                    : 'Pick a sample phrase below (simulated).')
                : (isVi
                    ? 'Bấm micro và nói: “ăn phở 50 nghìn”.'
                    : 'Tap mic and say: “pho 50k”.'),
          ),
          DemoTourStep(
            id: 't1_s4',
            targetId: DemoTourTargetIds.txFormSave,
            advanceOnEvents: const <String>{DemoTourEvents.txSaved},
            message: (isVi, _) => isVi
                ? 'Xem lại số tiền và danh mục rồi Lưu.'
                : 'Check amount and category, then save.',
          ),
          DemoTourStep(
            id: 't1_s5',
            targetId: DemoTourTargetIds.homeTransactionsTop,
            consumeTapToAdvance: true,
            message: (isVi, _) => isVi
                ? 'Giao dịch đã nằm đầu danh sách.'
                : 'Your entry is now at the top.',
          ),
        ];

      case DemoFeatureTour.notifications:
        return <DemoTourStep>[
          DemoTourStep(
            id: 't2_s1',
            targetId: DemoTourTargetIds.demoSampleNotifBanner,
            advanceOnEvents: const <String>{DemoTourEvents.sampleNotifTapped},
            onEnter: (ctrl) async {
              final ctx = navigatorKey.currentContext;
              final isVi = ctx != null ? isVietnameseLocale(ctx) : true;
              try {
                await ensureDemoTourPendingAlert(
                  database,
                  isVietnamese: isVi,
                );
                if (ctx != null && ctx.mounted) {
                  await ProviderScope.containerOf(ctx, listen: false)
                      .read(inboxSwipeControllerProvider.notifier)
                      .refresh();
                }
              } catch (e) {
                debugPrint('[DemoTour] Could not seed pending alert: $e');
              }
              ctrl.setSampleNotifBannerVisible(true);
            },
            message: (isVi, _) => isVi
                ? 'Một thông báo chuyển khoản mẫu vừa tới.'
                : 'A sample transfer alert just arrived.',
          ),
          DemoTourStep(
            id: 't2_s2',
            targetId: DemoTourTargetIds.pendingBanner,
            advanceOnEvents: const <String>{
              DemoTourEvents.pendingQueueOpened,
            },
            onEnter: (ctrl) async {
              ctrl.setSampleNotifBannerVisible(false);
            },
            message: (isVi, _) => isVi
                ? 'Bấm thẻ chờ duyệt để mở hàng chờ.'
                : 'Tap pending card to open queue.',
          ),
          DemoTourStep(
            id: 't2_s3',
            targetId: DemoTourTargetIds.pendingApproveBtn,
            activeSubTargetIds: const <String>[
              DemoTourTargetIds.pendingQuickEditSave,
              DemoTourTargetIds.pendingApproveBtn,
            ],
            advanceOnEvents: const <String>{DemoTourEvents.pendingApproved},
            message: (isVi, _) => isVi
                ? 'Bấm duyệt để đưa giao dịch vào sổ.'
                : 'Tap approve to add this entry.',
          ),
          DemoTourStep(
            id: 't2_s4',
            targetId: DemoTourTargetIds.homeTransactionsTop,
            consumeTapToAdvance: true,
            onEnter: (_) async {
              final nav = navigatorKey.currentState;
              if (nav != null && nav.canPop()) {
                nav.popUntil((route) => route.isFirst);
              }
              pageNavigationFrameworkKey.currentState?.changePage(0);
            },
            message: (isVi, _) => isVi
                ? 'Giao dịch đã được ghi vào ví ngân hàng.'
                : 'Entry posted to your bank wallet.',
          ),
        ];

      case DemoFeatureTour.receipt:
        return <DemoTourStep>[
          DemoTourStep(
            id: 't3_s1',
            targetId: DemoTourTargetIds.quickAddPlus,
            advanceOnEvents: const <String>{DemoTourEvents.quickAddOpened},
            message: (isVi, _) => isVi
                ? 'Bấm nút cộng để mở thao tác nhanh.'
                : 'Tap plus to open quick actions.',
          ),
          DemoTourStep(
            id: 't3_s2',
            targetId: DemoTourTargetIds.quickAddReceipt,
            advanceOnEvents: const <String>{
              DemoTourEvents.receiptScannerOpened,
            },
            message: (isVi, _) => isVi
                ? 'Chọn quét hóa đơn.'
                : 'Choose scan receipt.',
          ),
          DemoTourStep(
            id: 't3_s3',
            targetId: DemoTourTargetIds.receiptDemoSampleBtn,
            advanceOnEvents: const <String>{DemoTourEvents.txFormOpened},
            message: (isVi, _) => isVi
                ? 'Bấm dùng ảnh hóa đơn mẫu để quét.'
                : 'Tap sample receipt image to scan.',
          ),
          DemoTourStep(
            id: 't3_s4',
            targetId: DemoTourTargetIds.txFormSave,
            advanceOnEvents: const <String>{DemoTourEvents.txSaved},
            message: (isVi, _) => isVi
                ? 'Kiểm tra số tiền điền sẵn rồi Lưu.'
                : 'Review the filled amount and save.',
          ),
        ];

      case DemoFeatureTour.multiWallet:
        return <DemoTourStep>[
          DemoTourStep(
            id: 't4_s1',
            targetId: DemoTourTargetIds.homeNetWorthCard,
            consumeTapToAdvance: true,
            onEnter: (_) async {
              try {
                appStateSettings['selectedWalletPk'] = 'demo-wallet-cash';
              } catch (_) {}
              pageNavigationFrameworkKey.currentState?.changePage(0);
            },
            message: (isVi, _) => isVi
                ? 'Đây là biểu đồ tổng tài sản các ví.'
                : 'Here is your total net worth chart.',
          ),
          DemoTourStep(
            id: 't4_s2',
            targetId: DemoTourTargetIds.walletCardStocks,
            advanceOnEvents: const <String>{
              DemoTourEvents.walletStocksSelected,
            },
            message: (isVi, _) => isVi
                ? 'Bấm chọn Ví chứng khoán.'
                : 'Tap to open Stock wallet.',
          ),
          DemoTourStep(
            id: 't4_s3',
            targetId: DemoTourTargetIds.walletDetailsList,
            consumeTapToAdvance: true,
            onAdvance: (_) async {
              final nav = navigatorKey.currentState;
              if (nav != null && nav.canPop()) {
                nav.popUntil((route) => route.isFirst);
              }
              pageNavigationFrameworkKey.currentState?.changePage(0);
            },
            message: (isVi, _) => isVi
                ? 'Danh sách giờ chỉ hiện ví này.'
                : 'The list now shows this wallet only.',
          ),
          DemoTourStep(
            id: 't4_s4',
            targetId: DemoTourTargetIds.quickAddPlus,
            activeSubTargetIds: const <String>[
              DemoTourTargetIds.transferConfirmBtn,
              DemoTourTargetIds.quickAddTransfer,
              DemoTourTargetIds.quickAddPlus,
            ],
            advanceOnEvents: const <String>{
              DemoTourEvents.transferCompleted,
            },
            message: (isVi, _) => isVi
                ? 'Thử chuyển tiền giữa hai ví.'
                : 'Try transferring money between wallets.',
          ),
        ];

      case DemoFeatureTour.stocks:
        return <DemoTourStep>[
          DemoTourStep(
            id: 't5_s1',
            targetId: DemoTourTargetIds.walletCardStocks,
            advanceOnEvents: const <String>{
              DemoTourEvents.stocksDetailOpened,
            },
            onEnter: (_) async {
              pageNavigationFrameworkKey.currentState?.changePage(0);
            },
            message: (isVi, _) => isVi
                ? 'Mở Ví chứng khoán từ thẻ ví.'
                : 'Open Stock wallet from the card.',
          ),
          DemoTourStep(
            id: 't5_s2',
            targetId: DemoTourTargetIds.stocksPortfolioHeader,
            consumeTapToAdvance: true,
            message: (isVi, _) => isVi
                ? 'Xem danh mục cổ phiếu và biểu đồ.'
                : 'Check holdings and the price chart.',
          ),
          DemoTourStep(
            id: 't5_s3',
            targetId: DemoTourTargetIds.stocksFirstHolding,
            advanceOnEvents: const <String>{DemoTourEvents.stockTickerOpened},
            completeDelay: const Duration(milliseconds: 450),
            message: (isVi, _) => isVi
                ? 'Chạm một mã hư cấu để xem chi tiết.'
                : 'Tap a fictional ticker for details.',
          ),
        ];

      case DemoFeatureTour.plugins:
        return <DemoTourStep>[
          DemoTourStep(
            id: 't6_s1',
            targetId: DemoTourTargetIds.navMoreTab,
            advanceOnEvents: const <String>{DemoTourEvents.moreTabOpened},
            onEnter: (_) async {
              pageNavigationFrameworkKey.currentState?.changePage(0);
            },
            message: (isVi, _) => isVi
                ? 'Mở mục Thêm để tìm tiện ích.'
                : 'Open More to find add-ons.',
          ),
          DemoTourStep(
            id: 't6_s2',
            targetId: DemoTourTargetIds.morePluginsCard,
            advanceOnEvents: const <String>{DemoTourEvents.pluginsHubOpened},
            message: (isVi, _) => isVi
                ? 'Chọn mục Tiện ích.'
                : 'Tap Add-ons.',
          ),
          DemoTourStep(
            id: 't6_s3',
            targetId: DemoTourTargetIds.pluginsSampleRow,
            advanceOnEvents: const <String>{
              DemoTourEvents.pluginDemoPreviewed,
            },
            completeDelay: const Duration(milliseconds: 450),
            message: (isVi, _) => isVi
                ? 'Bật tiện ích mẫu để xem kết quả.'
                : 'Enable the sample add-on to preview.',
          ),
        ];
    }
  }

  void _onDemoActiveChanged() {
    if (!DemoModeManager.isActive) {
      _resetInternal(notify: true);
    }
  }

  void _onActiveTourChanged() {
    final nextTour = DemoModeManager.activeTourNotifier.value;
    if (nextTour == null) {
      _resetInternal(notify: true);
      return;
    }
    if (!DemoModeManager.isActive) return;
    _startTour(nextTour);
  }

  void _startTour(DemoFeatureTour tour) {
    _cancelTimers();
    _tourGeneration++;
    _activeTour = tour;
    _steps = stepsBuilderOverride?.call(tour) ?? buildStepsForTour(tour);
    _stepIndex = 0;
    _showEndCard = false;
    _showSampleNotifBanner = false;
    _isVoiceSimulated = true;
    _wrongTapHintVisible = false;
    _advancing = false;
    notifyListeners();
    _runCurrentStepOnEnter(_tourGeneration);
  }

  void _runCurrentStepOnEnter(int generation) {
    final step = state.currentStep;
    if (step == null) return;
    final onEnter = step.onEnter;
    if (onEnter != null) {
      unawaited(
        onEnter(this).catchError((Object e) {
          debugPrint('[DemoTour] onEnter error (${step.id}): $e');
        }),
      );
    }
    _armMissingTargetTimer(step, generation);
  }

  void setSampleNotifBannerVisible(bool visible) {
    if (_showSampleNotifBanner == visible) return;
    _showSampleNotifBanner = visible;
    notifyListeners();
  }

  /// Resolves the highest-priority mounted target for the active step.
  DemoResolvedTarget? resolveActiveTarget({Rect? viewportBounds}) {
    final step = state.currentStep;
    if (step == null) return null;
    for (final candidateId in step.candidateTargetIds) {
      final resolved = DemoTourRegistry.instance.resolveTarget(
        candidateId,
        viewportBounds: viewportBounds,
      );
      if (resolved != null) {
        _cancelMissingTargetTimer();
        return resolved;
      }
    }
    return null;
  }

  /// Called by the overlay when a target is currently unresolved so scrolling
  /// and auto-skip safety are armed without hanging.
  void ensureMissingTargetTimerArmed() {
    final step = state.currentStep;
    if (step == null || _missingTargetTimer != null) return;
    _armMissingTargetTimer(step, _tourGeneration);
  }

  void _armMissingTargetTimer(DemoTourStep step, int generation) {
    _cancelMissingTargetTimer();
    final timeout = missingTargetTimeoutOverride ?? step.missingTargetTimeout;
    unawaited(DemoTourRegistry.instance.ensureTargetVisible(step.targetId));
    _missingTargetTimer = Timer(timeout, () {
      _missingTargetTimer = null;
      if (generation != _tourGeneration || _showEndCard) return;
      final current = state.currentStep;
      if (current == null || current.id != step.id) return;
      // Re-check once right before skipping.
      for (final candidateId in current.candidateTargetIds) {
        if (DemoTourRegistry.instance.resolveTarget(candidateId) != null) {
          return;
        }
      }
      debugPrint(
        '[DemoTour] Target "${current.targetId}" not found for step ${current.id}; skipping step.',
      );
      onTargetSkipped?.call(current.id, current.targetId);
      unawaited(_advanceStep());
    });
  }

  /// Records a real action event emitted by app screens.
  void notifyEvent(String eventName) {
    if (!DemoModeManager.isActive || _activeTour == null || _showEndCard) {
      return;
    }
    if (eventName == DemoTourEvents.voiceSimulatedOpened) {
      _isVoiceSimulated = true;
    } else if (eventName == DemoTourEvents.voiceLiveStarted) {
      _isVoiceSimulated = false;
    } else if (eventName == DemoTourEvents.sampleNotifTapped) {
      _showSampleNotifBanner = false;
    }

    final step = state.currentStep;
    if (step == null) return;
    if (step.advanceOnEvents.contains(eventName)) {
      unawaited(_advanceStep());
    }
  }

  /// Called when user taps inside the spotlight on a pure-observation step.
  void handleObservationTap() {
    final step = state.currentStep;
    if (step == null || !step.consumeTapToAdvance) return;
    unawaited(_advanceStep());
  }

  /// Called when user taps outside the spotlight region.
  void registerWrongTap() {
    if (!isTourActive) return;
    _wrongTapTimer?.cancel();
    _wrongTapRevision++;
    _wrongTapHintVisible = true;
    notifyListeners();
    _wrongTapTimer = Timer(const Duration(milliseconds: 2200), () {
      _wrongTapTimer = null;
      if (_wrongTapHintVisible) {
        _wrongTapHintVisible = false;
        notifyListeners();
      }
    });
  }

  Future<void> _advanceStep() async {
    if (_advancing || _activeTour == null || _showEndCard) return;
    final current = state.currentStep;
    if (current == null) return;

    _advancing = true;
    final generation = _tourGeneration;
    _cancelMissingTargetTimer();
    _wrongTapTimer?.cancel();
    _wrongTapHintVisible = false;

    try {
      if (current.onAdvance != null) {
        await current.onAdvance!(this);
      }
    } catch (e) {
      debugPrint('[DemoTour] onAdvance error (${current.id}): $e');
    }

    if (generation != _tourGeneration || _activeTour == null) {
      _advancing = false;
      return;
    }

    final nextIndex = _stepIndex + 1;
    if (nextIndex >= _steps.length) {
      final completedTour = _activeTour!;
      DemoModeManager.markTourCompleted(completedTour);
      final delay = completeDelayOverride ?? current.completeDelay;
      if (delay > Duration.zero) {
        _advancing = false;
        notifyListeners();
        _completeDelayTimer?.cancel();
        _completeDelayTimer = Timer(delay, () {
          _completeDelayTimer = null;
          if (generation != _tourGeneration || _activeTour != completedTour) {
            return;
          }
          _showEndCard = true;
          _showSampleNotifBanner = false;
          notifyListeners();
        });
        return;
      }
      _showEndCard = true;
      _showSampleNotifBanner = false;
      _advancing = false;
      notifyListeners();
      return;
    }

    _stepIndex = nextIndex;
    _advancing = false;
    notifyListeners();
    _runCurrentStepOnEnter(generation);
  }

  /// Dismisses the active tour (or end card) cleanly without exiting demo mode.
  void skipTour() {
    _cancelTimers();
    _resetInternal(notify: false);
    DemoModeManager.clearActiveTour();
    notifyListeners();
  }

  /// Closes the end card and keeps user inside Demo Mode.
  void closeEndCard() {
    skipTour();
  }

  void _cancelMissingTargetTimer() {
    _missingTargetTimer?.cancel();
    _missingTargetTimer = null;
  }

  void _cancelTimers() {
    _missingTargetTimer?.cancel();
    _missingTargetTimer = null;
    _wrongTapTimer?.cancel();
    _wrongTapTimer = null;
    _completeDelayTimer?.cancel();
    _completeDelayTimer = null;
  }

  void _resetInternal({required bool notify}) {
    _cancelTimers();
    _tourGeneration++;
    _activeTour = null;
    _steps = const <DemoTourStep>[];
    _stepIndex = 0;
    _showEndCard = false;
    _showSampleNotifBanner = false;
    _isVoiceSimulated = true;
    _wrongTapHintVisible = false;
    _advancing = false;
    if (notify) notifyListeners();
  }

  @visibleForTesting
  void resetForTest() {
    missingTargetTimeoutOverride = null;
    completeDelayOverride = null;
    stepsBuilderOverride = null;
    onTargetSkipped = null;
    _resetInternal(notify: true);
  }
}
