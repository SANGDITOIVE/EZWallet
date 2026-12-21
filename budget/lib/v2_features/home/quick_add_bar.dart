import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/pages/addObjectivePage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/editCategoriesPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_core/widgets/slide_to_confirm.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_core/voice/voice_brand_learner.dart';
import 'package:budget/v2_core/voice/voice_model_manager.dart';
import 'package:budget/v2_core/voice/voice_offline_sync_service.dart';
import 'package:budget/v2_core/voice/voice_stt_isolate.dart';
import 'package:budget/v2_core/voice/voice_transaction_parser.dart';
import 'package:budget/v2_features/home/voice_recording_block.dart';
import 'package:budget/v2_core/ai/ai_receipt_scanner.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:budget/v2_features/stocks/sheets/add_stock_trade_sheet.dart';
import 'package:budget/v2_features/stocks/sheets/voice_stock_trade_confirm_sheet.dart';
import 'package:budget/v2_data/stocks/stock_dao.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/selectAmount.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:math_expressions/math_expressions.dart';
import 'package:provider/provider.dart';

/// Shows the horizontal quick-add bar sliding up from the bottom menu bar:
/// - Optional horizontal category suggestion bubbles on top
/// - Full-width horizontal rectangular cluster: [ Spend | Income | Transfer | Camera (icon only) ]
Future<void> showQuickAddFromBottomBar(
  BuildContext context, {
  VoidCallback? onScanCompleted,
  String? initialWalletPk,
  bool autoStartVoice = false,
}) async {
  final bool isSubPage = Navigator.of(context).canPop();
  final double bottomOffset = isSubPage
      ? max(16.0, MediaQuery.paddingOf(context).bottom + 16.0) + 74.0
      : max(10.0, MediaQuery.paddingOf(context).bottom + 6.0) + 96.0;

  await showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'QuickAdd',
    barrierColor: Colors.black.withOpacity(0.45),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogCtx, anim, secondaryAnim) {
      return _QuickAddBottomOverlay(
        bottomOffset: bottomOffset,
        parentContext: context,
        animation: anim,
        onScanCompleted: onScanCompleted,
        initialWalletPk: initialWalletPk,
        autoStartVoice: autoStartVoice,
      );
    },
    transitionBuilder: (ctx, anim, secondaryAnim, child) => child,
  );
}

enum _QuickVoicePhase { idle, downloading, recording, processing }

class _QuickAddBottomOverlay extends StatefulWidget {
  final double bottomOffset;
  final BuildContext parentContext;
  final Animation<double> animation;
  final VoidCallback? onScanCompleted;
  final String? initialWalletPk;
  final bool autoStartVoice;

  const _QuickAddBottomOverlay({
    required this.bottomOffset,
    required this.parentContext,
    required this.animation,
    this.onScanCompleted,
    this.initialWalletPk,
    this.autoStartVoice = false,
  });

  @override
  State<_QuickAddBottomOverlay> createState() => _QuickAddBottomOverlayState();
}

class _QuickAddBottomOverlayState extends State<_QuickAddBottomOverlay> {
  VoiceSttController get _stt => VoiceSttController.shared;
  _QuickVoicePhase _voicePhase = _QuickVoicePhase.idle;
  VoiceLanguage _voiceLang = VoiceLanguage.vi;
  int? _activePointerId;
  DateTime? _micDownAt;
  bool _stopOnPointerUp = false;
  bool _isStartingRecording = false;
  bool _pendingStopAfterStart = false;
  bool _cancelledDuringStart = false;
  Duration _elapsed = Duration.zero;
  Timer? _elapsedTimer;
  Timer? _toastTimer;
  String? _processingSubtitle;
  String? _overlayToastTitle;
  String? _overlayToastDescription;
  IconData _overlayToastIcon = Icons.info_outline_rounded;
  bool _overlayToastIsError = false;

  @override
  void initState() {
    super.initState();
    _loadDefaultLangAndPrewarm();
    if (widget.autoStartVoice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _voicePhase == _QuickVoicePhase.idle) {
          unawaited(_startRecordingImmediate());
        }
      });
    }
  }

  Future<void> _loadDefaultLangAndPrewarm() async {
    final lang = await VoiceModelManager.instance.getDefaultLanguage();
    if (!mounted) return;
    setState(() => _voiceLang = lang);
    final paths = await VoiceModelManager.instance.resolveModelPaths(lang);
    if (paths != null && mounted) {
      unawaited(_stt.prewarm(paths));
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _toastTimer?.cancel();
    if (_stt.isRecording) {
      unawaited(_stt.cancelRecording());
    }
    super.dispose();
  }

  void _showOverlayToast({
    required IconData icon,
    required String title,
    String? description,
    bool isError = false,
  }) {
    _toastTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _overlayToastIcon = icon;
      _overlayToastTitle = title;
      _overlayToastDescription = description;
      _overlayToastIsError = isError;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2800), () {
      if (!mounted) return;
      setState(() {
        _overlayToastTitle = null;
        _overlayToastDescription = null;
      });
    });
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsed = Duration.zero;
    final startedAt = DateTime.now();
    _elapsedTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _voicePhase != _QuickVoicePhase.recording) return;
      setState(() {
        _elapsed = DateTime.now().difference(startedAt);
      });
    });
  }

  void _stopElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  void _onMicPointerDown(PointerDownEvent event) {
    if (_voicePhase == _QuickVoicePhase.downloading ||
        _voicePhase == _QuickVoicePhase.processing) {
      return;
    }
    if (_activePointerId != null) return;

    if (_voicePhase == _QuickVoicePhase.idle) {
      _activePointerId = event.pointer;
      _micDownAt = DateTime.now();
      _stopOnPointerUp = false;
      _pendingStopAfterStart = false;
      _cancelledDuringStart = false;
      unawaited(_startRecordingImmediate());
    } else if (_voicePhase == _QuickVoicePhase.recording) {
      _activePointerId = event.pointer;
      _stopOnPointerUp = true;
    }
  }

  void _onMicPointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointerId) return;
    _activePointerId = null;
    if (_voicePhase != _QuickVoicePhase.recording) return;

    if (_stopOnPointerUp) {
      _stopOnPointerUp = false;
      if (_isStartingRecording) {
        _pendingStopAfterStart = true;
      } else {
        unawaited(_finalizeAndProcessVoice());
      }
      return;
    }

    final heldMs = _micDownAt == null
        ? 0
        : DateTime.now().difference(_micDownAt!).inMilliseconds;
    if (heldMs >= 320) {
      // Hold-to-talk release: finish immediately.
      if (_isStartingRecording) {
        _pendingStopAfterStart = true;
      } else {
        unawaited(_finalizeAndProcessVoice());
      }
    }
    // Tap (< 320ms): keep recording until user taps the mic again.
  }

  void _onMicPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointerId) return;
    _activePointerId = null;
    if (_voicePhase == _QuickVoicePhase.recording && _stopOnPointerUp) {
      _stopOnPointerUp = false;
      if (_isStartingRecording) {
        _pendingStopAfterStart = true;
      } else {
        unawaited(_finalizeAndProcessVoice());
      }
    }
  }

  Future<void> _startRecordingImmediate() async {
    final paths = await VoiceModelManager.instance.resolveModelPaths(_voiceLang);
    if (!mounted) return;
    if (paths == null) {
      HapticService.instance.play(Haptic.tap);
      setState(() => _voicePhase = _QuickVoicePhase.downloading);
      final downloaded =
          await VoiceModelManager.instance.ensureLanguageReady(_voiceLang);
      if (!mounted) return;
      final st = VoiceModelManager.instance.downloadState.value;
      setState(() => _voicePhase = _QuickVoicePhase.idle);
      if (downloaded != null) {
        unawaited(_stt.prewarm(downloaded));
        _showOverlayToast(
          icon: Icons.check_circle_rounded,
          title: 'Đã tải xong model giọng nói',
          description: _voiceLang.modelTitle,
        );
      } else if (st.phase == VoiceDownloadPhase.error) {
        _showOverlayToast(
          icon: Icons.error_outline_rounded,
          title: 'Không thể tải model giọng nói',
          description: st.errorMessage ?? 'Vui lòng kiểm tra kết nối mạng.',
          isError: true,
        );
      }
      return;
    }

    // Immediate 0ms visual + haptic transition before awaiting recorder stream.
    HapticService.instance.play(Haptic.select);
    setState(() {
      _voicePhase = _QuickVoicePhase.recording;
    });
    _startElapsedTimer();

    _isStartingRecording = true;
    try {
      final started = await _stt.startRecording(paths);
      _isStartingRecording = false;
      if (!mounted || _cancelledDuringStart) {
        _cancelledDuringStart = false;
        _pendingStopAfterStart = false;
        unawaited(_stt.cancelRecording());
        return;
      }
      if (!started) {
        _stopElapsedTimer();
        _pendingStopAfterStart = false;
        setState(() => _voicePhase = _QuickVoicePhase.idle);
        _showOverlayToast(
          icon: Icons.mic_off_rounded,
          title: 'Cần quyền truy cập Micro',
          description: 'Hãy cấp quyền Micro trong cài đặt để ghi âm.',
          isError: true,
        );
        return;
      }
      if (_pendingStopAfterStart) {
        _pendingStopAfterStart = false;
        unawaited(_finalizeAndProcessVoice());
      }
    } catch (e) {
      _isStartingRecording = false;
      _pendingStopAfterStart = false;
      _stopElapsedTimer();
      if (!mounted) return;
      setState(() => _voicePhase = _QuickVoicePhase.idle);
      _showOverlayToast(
        icon: Icons.error_outline_rounded,
        title: 'Không thể mở Micro',
        description: e.toString(),
        isError: true,
      );
    }
  }

  Future<void> _finalizeAndProcessVoice() async {
    _stopElapsedTimer();
    HapticService.instance.play(Haptic.select);
    setState(() {
      _voicePhase = _QuickVoicePhase.processing;
      _processingSubtitle = 'Đang chuyển giọng nói thành văn bản...';
    });

    final transcript = (await _stt.stopAndFinalize()).trim();
    if (!mounted) return;

    if (transcript.isEmpty) {
      setState(() => _voicePhase = _QuickVoicePhase.idle);
      _showOverlayToast(
        icon: Icons.mic_none_rounded,
        title: 'Không nghe rõ giọng nói',
        description: 'Vui lòng thử nói lại rõ số tiền.',
      );
      return;
    }

    final categories = await database.getAllCategories(includeSubCategories: false);
    final wallets = await database.getAllWallets();
    final rules = await database.select(database.merchantCategoryRules).get();
    final secConfigs = await database.getActiveSecuritiesConfigs();
    final securitiesWalletPks = secConfigs.map((c) => c.walletPk).toSet();
    final fallbackWalletPk = widget.initialWalletPk ??
        (appStateSettings["selectedWalletPk"]?.toString()) ??
        (wallets.isNotEmpty ? wallets.first.walletPk : null);

    final online = await VoiceOfflineSyncService.hasInternetConnection();
    if (!mounted) return;

    if (!online) {
      final localParsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: transcript,
        categories: categories,
        wallets: wallets,
        learnedRules: rules,
        fallbackWalletPk: fallbackWalletPk,
        securitiesWalletPks: securitiesWalletPks,
      );
      if (!mounted) return;
      if (localParsed.isStockTrade && localParsed.stockTrade != null) {
        final parentCtx = widget.parentContext;
        Navigator.of(context).pop();
        if (!parentCtx.mounted) return;
        await showVoiceStockTradeConfirmSheet(
          parentCtx,
          trade: localParsed.stockTrade!,
          rawTranscript: localParsed.rawTranscript,
        );
        return;
      }
      setState(() => _processingSubtitle = 'Đang lưu tạm vào Tab Duyệt...');
      await VoiceOfflineSyncService.saveOfflineDraft(
        db: database,
        parsed: localParsed,
        rawTranscriptOverride: transcript,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onScanCompleted?.call();
      return;
    }

    setState(() => _processingSubtitle = 'AI đang kiểm tra & điền giao dịch...');
    final parsed = await VoiceTransactionParser.parseOnline(
      rawTranscript: transcript,
      categories: categories,
      wallets: wallets,
      learnedRules: rules,
      fallbackWalletPk: fallbackWalletPk,
      securitiesWalletPks: securitiesWalletPks,
    );
    if (!mounted) return;

    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;

    if (parsed.isStockTrade && parsed.stockTrade != null) {
      await showVoiceStockTradeConfirmSheet(
        parentCtx,
        trade: parsed.stockTrade!,
        rawTranscript: parsed.rawTranscript,
      );
      return;
    }

    final VoiceLoanIntent? loanKind =
        VoiceTransactionParser.detectLoanIntentKind(parsed.rawTranscript);
    if (loanKind != null) {
      await pushRoute(
        parentCtx,
        AddObjectivePage(
          objectiveType: ObjectiveType.loan,
          selectedIncome: loanKind == VoiceLoanIntent.lent,
          routesToPopAfterDelete: RoutesToPopAfterDelete.None,
          initialTitle: parsed.title.trim().isNotEmpty ? parsed.title : null,
          initialAmount:
              parsed.amountMinor > 0 ? parsed.amountMinor.toDouble() : null,
          initialNote: parsed.note.trim().isNotEmpty ? parsed.note : null,
        ),
      );
      return;
    }

    if (parsed.isTransfer) {
      final allWallets = Provider.of<AllWallets>(parentCtx, listen: false);
      final fromWallet =
          allWallets.indexedByPk[parsed.walletId ?? fallbackWalletPk] ??
              (allWallets.list.isNotEmpty ? allWallets.list.first : null);
      final toWallet = parsed.toWalletId != null
          ? allWallets.indexedByPk[parsed.toWalletId]
          : null;
      if (fromWallet == null) return;
      openBottomSheet(
        parentCtx,
        fullSnap: true,
        TransferBalancePopup(
          allowEditWallet: true,
          wallet: fromWallet,
          initialToWallet: toWallet,
          initialAmount:
              parsed.amountMinor > 0 ? parsed.amountMinor.toDouble() : null,
          initialTitle: parsed.title,
        ),
      );
      return;
    }

    TransactionCategory? matchedCategory;
    if (parsed.categoryId != null) {
      for (final c in categories) {
        if (c.categoryPk == parsed.categoryId) {
          matchedCategory = c;
          break;
        }
      }
    }
    matchedCategory ??= categories.firstWhere(
      (c) => c.income == parsed.isIncome,
      orElse: () => categories.first,
    );

    await showCategoryFirstTransactionPopup(
      parentCtx,
      initialCategory: matchedCategory,
      initialIsIncome: parsed.isIncome,
      initialWalletPk: parsed.walletId ?? fallbackWalletPk,
      initialAmount: parsed.amountMinor > 0 ? parsed.amountMinor : null,
      initialTitle: parsed.title,
      initialNotes: parsed.note,
      initialBrandId: parsed.brandId,
      voiceRawTranscript: parsed.rawTranscript,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final curved = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final isFullMorph = _voicePhase == _QuickVoicePhase.downloading ||
        _voicePhase == _QuickVoicePhase.processing;
    final isRecording = _voicePhase == _QuickVoicePhase.recording;
    final showCategoryStrip = _voicePhase == _QuickVoicePhase.idle;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Tap outside to dismiss (blocked while actively processing)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _voicePhase == _QuickVoicePhase.processing
                  ? null
                  : () {
                      if (_voicePhase == _QuickVoicePhase.downloading) {
                        VoiceModelManager.instance.cancelDownload();
                      } else if (_voicePhase == _QuickVoicePhase.recording) {
                        _cancelledDuringStart = _isStartingRecording;
                        _stopElapsedTimer();
                        unawaited(_stt.cancelRecording());
                      }
                      Navigator.of(context).pop();
                    },
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: widget.bottomOffset,
            child: Builder(
              builder: (context) {
                final bool isTablet = MediaQuery.sizeOf(context).width >= 600;
                final DockSide tabletSide = isTablet
                    ? DockSettings.fromSettings(appStateSettings).side
                    : DockSide.right;
                final Alignment align = isTablet
                    ? (tabletSide == DockSide.left
                        ? Alignment.bottomLeft
                        : Alignment.bottomRight)
                    : Alignment.bottomCenter;
                final Widget cluster = Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Phone: curved focus strip with blur & haptics; Tablet: flat lightweight strip
                    if (showCategoryStrip)
                      FutureBuilder<List<TransactionCategory>>(
                        future: database.getAllCategories(
                            includeSubCategories: false),
                        builder: (ctx, snap) {
                          final allCats = snap.data ?? const <TransactionCategory>[];
                          final loanCats = <TransactionCategory>[];
                          final otherCats = <TransactionCategory>[];
                          for (final c in allCats) {
                            final lower = c.name.toLowerCase();
                            final isLoanCat = lower.contains('cho vay') ||
                                lower.contains('vay nợ') ||
                                lower.contains('nợ được trả') ||
                                lower.contains('thu nợ') ||
                                lower.contains('trả nợ') ||
                                lower.contains('lent') ||
                                lower.contains('borrow') ||
                                lower.contains('loan');
                            if (isLoanCat) {
                              loanCats.add(c);
                            } else {
                              otherCats.add(c);
                            }
                          }
                          final cats = <TransactionCategory>[
                            ...loanCats,
                            ...otherCats,
                          ].take(10).toList();
                          if (cats.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: isTablet
                                ? _FlatTabletCategoryStrip(
                                    categories: cats,
                                    isDark: isDark,
                                    onSelect: (cat) {
                                      HapticService.instance
                                          .play(Haptic.select);
                                      Navigator.of(context).pop();
                                      showCategoryFirstTransactionForm(
                                        widget.parentContext,
                                        initialCategory: cat,
                                        initialIsIncome: cat.income,
                                        initialWalletPk: widget.initialWalletPk,
                                      );
                                    },
                                  )
                                : _CurvedFocusCategoryStrip(
                                    categories: cats,
                                    isDark: isDark,
                                    onSelect: (cat) {
                                      HapticService.instance
                                          .play(Haptic.select);
                                      Navigator.of(context).pop();
                                      showCategoryFirstTransactionForm(
                                        widget.parentContext,
                                        initialCategory: cat,
                                        initialIsIncome: cat.income,
                                        initialWalletPk: widget.initialWalletPk,
                                      );
                                    },
                                  ),
                          );
                        },
                      ),

                    // Quick-add cluster with persistent Mic button:
                    // Left slot smoothly swaps [Spend|Income|Transfer|Camera] <-> Waveform strip
                    // Full-width morph only during downloading / processing.
                    Padding(
                      padding: EdgeInsets.only(
                        left: isTablet
                            ? (tabletSide == DockSide.left ? 16 : 0)
                            : NotionMetrics.screenPadding,
                        right: isTablet
                            ? (tabletSide == DockSide.right ? 16 : 0)
                            : NotionMetrics.screenPadding,
                      ),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        alignment: align,
                              child: isFullMorph
                                  ? VoiceRecordingBlock(
                                      mode: _voicePhase ==
                                              _QuickVoicePhase.downloading
                                          ? VoiceBlockMode.downloading
                                          : VoiceBlockMode.processing,
                                      language: _voiceLang,
                                      amplitude: _stt.amplitudeNotifier,
                                      partialTranscript:
                                          _stt.partialTranscriptNotifier,
                                      downloadState: VoiceModelManager
                                          .instance.downloadState,
                                      elapsed: _elapsed,
                                      cancelDragProgress: 0.0,
                                      isCancelArmed: false,
                                      onToggleLanguage: () {},
                                      onCancelDownload: () {
                                        VoiceModelManager.instance
                                            .cancelDownload();
                                        setState(() => _voicePhase =
                                            _QuickVoicePhase.idle);
                                      },
                                      processingSubtitle: _processingSubtitle,
                                    )
                                  : Builder(builder: (context) {
                                      final ProTokens? pro = context.maybePro;
                                      return AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        curve: Curves.easeOutCubic,
                                        height: isRecording ? 76 : 64,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                              NotionMetrics.radiusCard),
                                          gradient: isRecording
                                              ? null
                                              : pro?.gradCard,
                                          color: isRecording
                                              ? (isDark
                                                  ? const Color(0xFF0A0A0A)
                                                  : const Color(0xFFFFFFFF))
                                              : (pro != null
                                                  ? null
                                                  : (isDark
                                                      ? const Color(0xFF161616)
                                                      : NotionColors
                                                          .pureWhite)),
                                          border: Border.all(
                                            width: isRecording ? 1.25 : 1,
                                            color: isRecording
                                                ? VoiceRecordingBlock
                                                    .swiftMemoRed
                                                    .withOpacity(0.55)
                                                : (pro != null
                                                    ? pro.borderSubtle
                                                    : (isDark
                                                        ? Colors.white
                                                            .withOpacity(0.14)
                                                        : NotionColors
                                                            .hairlineBorder)),
                                          ),
                                          boxShadow: isRecording
                                              ? [
                                                  BoxShadow(
                                                    color: VoiceRecordingBlock
                                                        .swiftMemoRed
                                                        .withOpacity(isDark
                                                            ? 0.24
                                                            : 0.14),
                                                    blurRadius: 18,
                                                    offset: const Offset(0, 6),
                                                  ),
                                                ]
                                              : (pro != null
                                                  ? [
                                                      pro.shadowAmbient,
                                                      pro.shadowKey
                                                    ]
                                                  : (isDark
                                                      ? [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withOpacity(
                                                                    0.42),
                                                            blurRadius: 18,
                                                            offset:
                                                                const Offset(
                                                                    0, 6),
                                                          ),
                                                        ]
                                                      : const [
                                                          BoxShadow(
                                                            color: Color(
                                                                0x14000000),
                                                            blurRadius: 12,
                                                            offset:
                                                                Offset(0, 4),
                                                          ),
                                                        ])),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                              NotionMetrics.radiusCard),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: AnimatedSwitcher(
                                                  duration: const Duration(
                                                      milliseconds: 180),
                                                  switchInCurve:
                                                      Curves.easeOutCubic,
                                                  switchOutCurve:
                                                      Curves.easeInCubic,
                                                  child: isRecording
                                                      ? VoiceInlineWaveformStrip(
                                                          key: const ValueKey(
                                                              'inline_wave'),
                                                          amplitude: _stt
                                                              .amplitudeNotifier,
                                                          partialTranscript: _stt
                                                              .partialTranscriptNotifier,
                                                          elapsed: _elapsed,
                                                        )
                                                      : Row(
                                                          key: const ValueKey(
                                                              'idle_actions'),
                                                          children: [
                                                            Expanded(
                                                              child:
                                                                  _QuickClusterButton(
                                                                icon: pro != null
                                                                    ? LucideIcons
                                                                        .trendingDown
                                                                    : Icons
                                                                        .trending_down_rounded,
                                                                label: 'expense'
                                                                    .tr(),
                                                                accent: pro
                                                                        ?.expense ??
                                                                    NotionColors
                                                                        .coral,
                                                                onTap: () {
                                                                  HapticService
                                                                      .instance
                                                                      .play(Haptic
                                                                          .tap);
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  showCategoryFirstPickerAndForm(
                                                                    widget
                                                                        .parentContext,
                                                                    isIncome:
                                                                        false,
                                                                    initialWalletPk:
                                                                        widget
                                                                            .initialWalletPk,
                                                                  );
                                                                },
                                                              ),
                                                            ),
                                                            _ClusterDivider(
                                                                isDark: isDark),
                                                            Expanded(
                                                              child:
                                                                  _QuickClusterButton(
                                                                icon: pro != null
                                                                    ? LucideIcons
                                                                        .trendingUp
                                                                    : Icons
                                                                        .trending_up_rounded,
                                                                label: 'income'
                                                                    .tr(),
                                                                accent: pro
                                                                        ?.income ??
                                                                    NotionColors
                                                                        .incomeGreen,
                                                                onTap: () {
                                                                  HapticService
                                                                      .instance
                                                                      .play(Haptic
                                                                          .tap);
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  showCategoryFirstPickerAndForm(
                                                                    widget
                                                                        .parentContext,
                                                                    isIncome:
                                                                        true,
                                                                    initialWalletPk:
                                                                        widget
                                                                            .initialWalletPk,
                                                                  );
                                                                },
                                                              ),
                                                            ),
                                                            _ClusterDivider(
                                                                isDark: isDark),
                                                            Expanded(
                                                              child:
                                                                  _QuickClusterButton(
                                                                icon: pro != null
                                                                    ? LucideIcons
                                                                        .arrowLeftRight
                                                                    : Icons
                                                                        .swap_horiz_rounded,
                                                                label:
                                                                    'transfer'
                                                                        .tr(),
                                                                accent: pro
                                                                        ?.info ??
                                                                    NotionColors
                                                                        .notionBlue,
                                                                onTap: () {
                                                                  HapticService
                                                                      .instance
                                                                      .play(Haptic
                                                                          .tap);
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  _openTransferSheet(
                                                                      widget
                                                                          .parentContext);
                                                                },
                                                              ),
                                                            ),
                                                            _ClusterDivider(
                                                                isDark: isDark),
                                                            SizedBox(
                                                              width: 54,
                                                              height: 64,
                                                              child: InkWell(
                                                                onTap: () {
                                                                  HapticService
                                                                      .instance
                                                                      .play(Haptic
                                                                          .tap);
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  _runReceiptScan(
                                                                    widget
                                                                        .parentContext,
                                                                    onScanCompleted:
                                                                        widget
                                                                            .onScanCompleted,
                                                                  );
                                                                },
                                                                child: Center(
                                                                  child:
                                                                      Container(
                                                                    width: 42,
                                                                    height: 42,
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              NotionMetrics.radiusButton),
                                                                      color: pro !=
                                                                              null
                                                                          ? (pro.isDark
                                                                              ? pro.brandLimeSoft
                                                                              : pro.bgElevated)
                                                                          : (isDark
                                                                              ? primary.withOpacity(0.18)
                                                                              : NotionColors.skyTint),
                                                                      border: Border
                                                                          .all(
                                                                        color: pro !=
                                                                                null
                                                                            ? (pro.isDark
                                                                                ? pro.brandLime.withOpacity(0.32)
                                                                                : pro.borderSubtle)
                                                                            : (isDark
                                                                                ? primary.withOpacity(0.32)
                                                                                : NotionColors.hairlineBorder),
                                                                      ),
                                                                    ),
                                                                    child: Icon(
                                                                      pro != null
                                                                          ? LucideIcons
                                                                              .camera
                                                                          : Icons
                                                                              .camera_alt_rounded,
                                                                      size: 20,
                                                                      color: pro !=
                                                                              null
                                                                          ? proIconColor(
                                                                              context)
                                                                          : (isDark
                                                                              ? primary
                                                                              : NotionColors.notionBlue),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                ),
                                              ),
                                              _ClusterDivider(isDark: isDark),
                                              // Persistent Mic cell (zero-delay Listener for both Hold and Tap modes)
                                              SizedBox(
                                                width: 58,
                                                height: double.infinity,
                                                child: Listener(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onPointerDown:
                                                      _onMicPointerDown,
                                                  onPointerUp: _onMicPointerUp,
                                                  onPointerCancel:
                                                      _onMicPointerCancel,
                                                  child: Center(
                                                    child: AnimatedContainer(
                                                      duration: const Duration(
                                                          milliseconds: 160),
                                                      curve:
                                                          Curves.easeOutCubic,
                                                      width:
                                                          isRecording ? 46 : 42,
                                                      height:
                                                          isRecording ? 46 : 42,
                                                      decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                                NotionMetrics
                                                                    .radiusButton),
                                                        color: isRecording
                                                            ? VoiceRecordingBlock
                                                                .swiftMemoRed
                                                            : VoiceRecordingBlock
                                                                .swiftMemoRed
                                                                .withOpacity(
                                                                    isDark
                                                                        ? 0.22
                                                                        : 0.12),
                                                        border: Border.all(
                                                          color: isRecording
                                                              ? VoiceRecordingBlock
                                                                  .swiftMemoRed
                                                              : VoiceRecordingBlock
                                                                  .swiftMemoRed
                                                                  .withOpacity(
                                                                      0.42),
                                                        ),
                                                        boxShadow: isRecording
                                                            ? [
                                                                BoxShadow(
                                                                  color: VoiceRecordingBlock
                                                                      .swiftMemoRed
                                                                      .withOpacity(
                                                                          0.40),
                                                                  blurRadius:
                                                                      12,
                                                                ),
                                                              ]
                                                            : null,
                                                      ),
                                                      child: Icon(
                                                        isRecording
                                                            ? Icons.stop_rounded
                                                            : (pro != null
                                                                ? LucideIcons
                                                                    .mic
                                                                : Icons
                                                                    .mic_rounded),
                                                        size:
                                                            isRecording ? 24 : 21,
                                                        color: isRecording
                                                            ? Colors.white
                                                            : VoiceRecordingBlock
                                                                .swiftMemoRed,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                            ),
                          ),
                        ],
                      );
                return ClipRect(
                  child: Align(
                    alignment: align,
                    child: FadeTransition(
                      opacity: curved,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.94, end: 1.0)
                            .animate(curved),
                        alignment: align,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.05),
                            end: Offset.zero,
                          ).animate(curved),
                          child: isTablet
                              ? ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 400),
                                  child: cluster,
                                )
                              : cluster,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // Crisp in-overlay toast rendered ABOVE the dimmed barrier so it is never blurred/dimmed.
          if (_overlayToastTitle != null)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 12,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1F1F1F)
                          : const Color(0xFFFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _overlayToastIsError
                            ? VoiceRecordingBlock.swiftMemoRed.withOpacity(0.55)
                            : (isDark
                                ? Colors.white.withOpacity(0.16)
                                : Colors.black.withOpacity(0.10)),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.45 : 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _overlayToastIcon,
                          size: 20,
                          color: _overlayToastIsError
                              ? VoiceRecordingBlock.swiftMemoRed
                              : (isDark
                                  ? Colors.white
                                  : NotionColors.notionBlue),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _overlayToastTitle!,
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF111111),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (_overlayToastDescription != null &&
                                  _overlayToastDescription!.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    _overlayToastDescription!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white.withOpacity(0.76)
                                          : const Color(0xFF555555),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FlatTabletCategoryStrip extends StatelessWidget {
  final List<TransactionCategory> categories;
  final bool isDark;
  final ValueChanged<TransactionCategory> onSelect;

  const _FlatTabletCategoryStrip({
    required this.categories,
    required this.isDark,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final Color pillBg = pro != null
        ? pro.surfaceHigh
        : (isDark ? const Color(0xE61E212B) : Colors.white.withOpacity(0.95));
    final Color pillBorder = pro != null
        ? pro.borderSubtle
        : (isDark
            ? Colors.white.withOpacity(0.18)
            : Colors.black.withOpacity(0.08));
    final Color textColor = pro?.textPrimary ??
        (isDark ? Colors.white : const Color(0xFF1A1D26));

    return RepaintBoundary(
      child: SizedBox(
        height: 44,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (Rect bounds) => const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: <double>[0.0, 0.04, 0.96, 1.0],
          ).createShader(bounds),
          child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final cat = categories[i];
            return Center(
              child: Material(
                color: pillBg,
                shape: StadiumBorder(
                  side: BorderSide(color: pillBorder, width: 1),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSelect(cat),
                  child: SizedBox(
                    height: 38,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _CategoryPickerGlyph(
                            category: cat,
                            size: 18,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            cat.name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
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
      ),
    );
  }
}

class _CurvedFocusCategoryStrip extends StatefulWidget {
  final List<TransactionCategory> categories;
  final bool isDark;
  final ValueChanged<TransactionCategory> onSelect;

  const _CurvedFocusCategoryStrip({
    required this.categories,
    required this.isDark,
    required this.onSelect,
  });

  @override
  State<_CurvedFocusCategoryStrip> createState() =>
      _CurvedFocusCategoryStripState();
}

class _CurvedFocusCategoryStripState extends State<_CurvedFocusCategoryStrip> {
  final ScrollController _scrollController = ScrollController();
  late final List<GlobalKey> _itemKeys;
  int _lastHapticStep = -1;
  bool _wasAtMin = true;
  bool _wasAtMax = false;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _itemKeys = List<GlobalKey>.generate(
      widget.categories.length,
      (_) => GlobalKey(),
    );
    _scrollController.addListener(_handleScrollHaptics);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _handleScrollHaptics() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition pos = _scrollController.position;
    final double px = pos.pixels;
    final double minPx = pos.minScrollExtent;
    final double maxPx = pos.maxScrollExtent;
    if (maxPx <= minPx) return;

    // Stronger haptic when hitting min/start or max/end edge
    final bool atMin = px <= minPx + 1.0;
    final bool atMax = px >= maxPx - 1.0;
    if (atMin && !_wasAtMin) {
      _wasAtMin = true;
      HapticService.instance.play(Haptic.snap);
      return;
    } else if (!atMin) {
      _wasAtMin = false;
    }
    if (atMax && !_wasAtMax) {
      _wasAtMax = true;
      HapticService.instance.play(Haptic.snap);
      return;
    } else if (!atMax) {
      _wasAtMax = false;
    }

    // Subtle tick as each category pill passes across the viewport
    const double approxItemWidth = 96.0;
    final int step = ((px - minPx) / approxItemWidth).round();
    if (step != _lastHapticStep) {
      final DateTime now = DateTime.now();
      if (now.difference(_lastTickAt).inMilliseconds >= 55) {
        _lastHapticStep = step;
        _lastTickAt = now;
        HapticService.instance.play(Haptic.select);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScrollHaptics);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double viewportWidth = constraints.maxWidth;
          final double halfViewport = viewportWidth / 2;
          final double edgePad = max(24.0, viewportWidth * 0.14);

          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.16, 0.84, 1.0],
              ).createShader(bounds);
            },
            child: AnimatedBuilder(
              animation: _scrollController,
              builder: (context, _) {
                final RenderBox? listBox =
                    context.findRenderObject() as RenderBox?;
                return ListView.separated(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: edgePad),
                  itemCount: widget.categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = widget.categories[i];

                    // Compute normalized horizontal offset from viewport center (-1..1)
                    double normOffset = 0.0;
                    final itemContext = _itemKeys[i].currentContext;
                    if (itemContext != null &&
                        listBox != null &&
                        listBox.hasSize) {
                      final RenderBox? itemBox =
                          itemContext.findRenderObject() as RenderBox?;
                      if (itemBox != null && itemBox.hasSize) {
                        final Offset itemGlobalCenter = itemBox.localToGlobal(
                          Offset(itemBox.size.width / 2, 0),
                        );
                        final Offset itemLocalCenter =
                            listBox.globalToLocal(itemGlobalCenter);
                        normOffset = ((itemLocalCenter.dx - halfViewport) /
                                max(1.0, halfViewport))
                            .clamp(-1.15, 1.15);
                      }
                    }

                    final double absOffset = normOffset.abs();
                    // Gentle downward arc + subtle wheel tilt + center focus scale
                    final double arcDropY = absOffset * absOffset * 9.0;
                    final double tiltRad = normOffset * 0.055;
                    final double scale =
                        (1.0 - absOffset * 0.13).clamp(0.85, 1.0);
                    final double pillOpacity =
                        (1.0 - absOffset * 0.42).clamp(0.45, 1.0);

                    return Center(
                      child: KeyedSubtree(
                        key: _itemKeys[i],
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..translate(0.0, arcDropY)
                            ..rotateZ(tiltRad)
                            ..scale(scale, scale),
                          child: Opacity(
                            opacity: pillOpacity,
                            child: GestureDetector(
                              onTap: () => widget.onSelect(cat),
                              child: Builder(builder: (context) {
                                final ProTokens? pro = context.maybePro;
                                final Widget pillBody = Container(
                                  height: 40,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: pro != null
                                        ? pro.surfaceHigh
                                        : (widget.isDark
                                            ? const Color(0xCC1E212B)
                                            : Colors.white.withOpacity(0.92)),
                                    border: Border.all(
                                      color: pro != null
                                          ? pro.borderSubtle
                                          : (widget.isDark
                                              ? Colors.white.withOpacity(0.20)
                                              : Colors.black.withOpacity(0.08)),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _CategoryPickerGlyph(
                                        category: cat,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        cat.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: pro?.textPrimary ??
                                              (widget.isDark
                                                  ? Colors.white
                                                  : const Color(0xFF1A1D26)),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (pro != null) {
                                  return pillBody;
                                }
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                        sigmaX: 16, sigmaY: 16),
                                    child: pillBody,
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ClusterDivider extends StatelessWidget {
  final bool isDark;
  const _ClusterDivider({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      color: isDark
          ? Colors.white.withOpacity(0.12)
          : Colors.black.withOpacity(0.08),
    );
  }
}

class _QuickClusterButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  const _QuickClusterButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 21, color: accent),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF1F2430),
            ),
          ),
        ],
      ),
    );
  }
}

void openQuickTransferSheet(BuildContext context) => _openTransferSheet(context);

Future<void> runQuickReceiptScan(
  BuildContext context, {
  VoidCallback? onScanCompleted,
}) =>
    _runReceiptScan(context, onScanCompleted: onScanCompleted);

void _openTransferSheet(BuildContext context) {
  final allWallets = Provider.of<AllWallets>(context, listen: false);
  final selectedWallet =
      allWallets.indexedByPk[appStateSettings["selectedWalletPk"]] ??
          (allWallets.list.isNotEmpty ? allWallets.list.first : null);
  if (selectedWallet == null) return;
  openBottomSheet(
    context,
    fullSnap: true,
    TransferBalancePopup(
      allowEditWallet: true,
      wallet: selectedWallet,
    ),
  );
}

/// Opens receipt OCR scan flow directly from a home-screen widget shortcut.
Future<void> triggerReceiptScanFromWidget(BuildContext context) =>
    _runReceiptScan(context);

Future<void> _runReceiptScan(
  BuildContext context, {
  VoidCallback? onScanCompleted,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final db = container.read(v2DatabaseProvider);
  if (db == null) return;

  final outcome = await OcrScannerPage.open(
    context,
    returnParsedOnly: false,
    prefs: sharedPreferences,
    onOpenStockOrderPrefill: (navCtx, order) {
      showAddStockTradeSheet(navCtx, prefillOrder: order);
    },
  );
  if (outcome == null || !context.mounted) return;
  if (outcome.scanResult.documentKind == ReceiptDocumentKind.stockTradeOrder) {
    onScanCompleted?.call();
    return;
  }

  onScanCompleted?.call();
}

Future<TransactionCategory?> _showCategoryPickerSheet(
  BuildContext context, {
  required int initialFilterMode,
}) {
  // 0 = Expense, 1 = Income, 2 = All
  int filterMode = initialFilterMode;

  return showModalBottomSheet<TransactionCategory>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final ProTokens? pro = sheetCtx.maybePro;
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final bg = pro?.bgElevated2 ?? (isDark ? const Color(0xFF1A1C24) : Colors.white);
      final cardBg = pro?.surfaceHigh ??
          (isDark ? const Color(0xFF232632) : const Color(0xFFF3F5F9));
      final accent = pro != null
          ? proIconColor(sheetCtx)
          : Theme.of(sheetCtx).colorScheme.primary;
      return StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final bool? selectedIncome =
              filterMode == 2 ? null : (filterMode == 1);
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            expand: false,
            builder: (_, scrollCtrl) {
              return Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: pro != null
                      ? Border(top: BorderSide(color: pro.borderSubtle, width: 1))
                      : null,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: pro?.borderStrong ?? Colors.grey.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
                      child: Row(
                        children: [
                          const Spacer(),
                          Text(
                            'category'.tr(),
                            style: Theme.of(sheetCtx)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              pushRoute(sheetCtx, EditCategoriesPage());
                            },
                            style: TextButton.styleFrom(
                              backgroundColor: cardBg,
                              foregroundColor: pro?.textPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: pro != null
                                    ? BorderSide(color: pro.borderSubtle)
                                    : BorderSide.none,
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                            ),
                            child: Text('edit'.tr()),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: pro?.bgElevated ?? cardBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            for (final entry in [
                              (0, 'expense'.tr()),
                              (1, 'income'.tr()),
                              (2, 'all'.tr()),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    HapticService.instance.play(Haptic.select);
                                    setModalState(() => filterMode = entry.$1);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: filterMode == entry.$1
                                          ? (pro != null
                                              ? (pro.isDark
                                                  ? pro.brandLimeSoft
                                                  : pro.surface)
                                              : accent.withOpacity(
                                                  isDark ? 0.24 : 0.14))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                      border: filterMode == entry.$1 &&
                                              pro != null &&
                                              !pro.isDark
                                          ? Border.all(color: pro.borderSubtle)
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      entry.$2,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: filterMode == entry.$1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: filterMode == entry.$1
                                            ? accent
                                            : (pro?.textTertiary ??
                                                (isDark
                                                    ? Colors.white70
                                                    : Colors.black54)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<List<TransactionCategory>>(
                        stream: database.watchAllCategories(
                          selectedIncome: selectedIncome,
                        ),
                        builder: (_, snapshot) {
                          final displayCats =
                              snapshot.data ?? const <TransactionCategory>[];
                          if (snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              displayCats.isEmpty) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (displayCats.isEmpty) {
                            return Center(
                              child: TextFont(
                                text: 'no-categories'.tr(),
                                fontSize: 14,
                                textColor:
                                    isDark ? Colors.white54 : Colors.black45,
                              ),
                            );
                          }
                          final isVi = isVietnameseLocale(modalCtx);
                          final pinnedLoans = <({
                            String title,
                            String subtitle,
                            IconData icon,
                            Color color,
                            bool selectedIncome,
                          })>[
                            if (filterMode == 0 || filterMode == 2)
                              (
                                title: isVi ? 'Cho vay nợ' : 'Lend Money',
                                subtitle: isVi
                                    ? 'Mở biểu mẫu Khoản vay (tab Loans)'
                                    : 'Opens Loan form (Loans tab)',
                                icon: Icons.arrow_upward_rounded,
                                color: isDark
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFF059669),
                                selectedIncome: true,
                              ),
                            if (filterMode == 1 || filterMode == 2)
                              (
                                title: isVi ? 'Nợ được trả' : 'Debt Repaid',
                                subtitle: isVi
                                    ? 'Mở biểu mẫu Khoản vay (tab Loans)'
                                    : 'Opens Loan form (Loans tab)',
                                icon: Icons.arrow_downward_rounded,
                                color: isDark
                                    ? const Color(0xFFFBBF24)
                                    : const Color(0xFFD97706),
                                selectedIncome: false,
                              ),
                          ];
                          return ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: pinnedLoans.length + displayCats.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              if (i < pinnedLoans.length) {
                                final loan = pinnedLoans[i];
                                return Tappable(
                                  color: cardBg,
                                  borderRadius: 16,
                                  onTap: () {
                                    HapticService.instance.play(Haptic.select);
                                    Navigator.of(sheetCtx).pop();
                                    pushRoute(
                                      context,
                                      AddObjectivePage(
                                        objectiveType: ObjectiveType.loan,
                                        selectedIncome: loan.selectedIncome,
                                        routesToPopAfterDelete:
                                            RoutesToPopAfterDelete.None,
                                      ),
                                    );
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: loan.color.withOpacity(0.42),
                                        width: 1,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 11),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color:
                                                loan.color.withOpacity(0.14),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            loan.icon,
                                            size: 20,
                                            color: loan.color,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              TextFont(
                                                text: loan.title,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                              TextFont(
                                                text: loan.subtitle,
                                                fontSize: 11.5,
                                                textColor: pro?.textTertiary ??
                                                    (isDark
                                                        ? Colors.white60
                                                        : Colors.black54),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                          color: loan.color,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                              final cat = displayCats[i - pinnedLoans.length];
                              return Tappable(
                                color: cardBg,
                                borderRadius: 16,
                                onTap: () {
                                  HapticService.instance.play(Haptic.select);
                                  Navigator.of(sheetCtx).pop(cat);
                                },
                                child: Container(
                                  decoration: pro != null
                                      ? BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: pro.borderSubtle,
                                            width: 0.75,
                                          ),
                                        )
                                      : null,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 11),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: pro != null
                                              ? (pro.isDark
                                                  ? pro.brandLimeSoft
                                                  : pro.bgElevated)
                                              : accent.withOpacity(
                                                  isDark ? 0.16 : 0.10),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        alignment: Alignment.center,
                                        child: _CategoryPickerGlyph(
                                          category: cat,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: TextFont(
                                          text: cat.name,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          maxLines: 1,
                                        ),
                                      ),
                                      if (filterMode == 2)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 9, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: (cat.income
                                                    ? (pro?.income ??
                                                        Colors.green)
                                                    : (pro?.expense ??
                                                        Colors.redAccent))
                                                .withOpacity(0.14),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            cat.income
                                                ? 'income'.tr()
                                                : 'expense'.tr(),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: cat.income
                                                  ? (pro?.income ??
                                                      Colors.green)
                                                  : (pro?.expense ??
                                                      Colors.redAccent),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

class _CategoryPickerGlyph extends StatelessWidget {
  const _CategoryPickerGlyph({
    required this.category,
    required this.size,
  });

  final TransactionCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String emoji = (category.emojiIconName ?? '').trim();
    if (emoji.isNotEmpty) {
      return Text(
        emoji,
        style: TextStyle(fontSize: size * 0.95, height: 1.0),
      );
    }
    final ProTokens? pro = context.maybePro;
    if (pro != null) {
      return Icon(
        lucideCategoryIconFor(
          category.iconName,
          categoryName: category.name,
          isIncome: category.income,
        ),
        size: size,
        color: proIconColor(context),
      );
    }
    final Color catColor = HexColor(
      category.colour,
      defaultColor: Theme.of(context).colorScheme.primary,
    );
    return CategoryIcon(
      category: category,
      categoryPk: category.categoryPk,
      size: size,
      sizePadding: 0,
      margin: EdgeInsetsDirectional.zero,
      noBackground: true,
      canEditByLongPress: false,
      tintColor: catColor,
    );
  }
}

class _ThousandsDotInputFormatter extends TextInputFormatter {
  static String formatDigits(String raw) {
    if (raw.isEmpty) return '';
    // Keep math operators intact while formatting every integer segment with `.`
    final buffer = StringBuffer();
    final digitBuf = StringBuffer();
    void flushDigits() {
      if (digitBuf.isEmpty) return;
      String digits = digitBuf.toString();
      digitBuf.clear();
      // Preserve leading single zero only if entire token is zeros
      final trimmed = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
      final chars = trimmed.split('');
      for (int i = 0; i < chars.length; i++) {
        if (i > 0 && (chars.length - i) % 3 == 0) {
          buffer.write('.');
        }
        buffer.write(chars[i]);
      }
    }

    for (int i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        digitBuf.write(ch);
      } else if (ch == '.' || ch == ' ') {
        // Ignore existing thousand dots and spaces while re-grouping
        continue;
      } else {
        flushDigits();
        buffer.write(ch);
      }
    }
    flushDigits();
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Allow digits, math operators, dots, commas
    final sanitized = newValue.text.replaceAll(',', '.');
    final filtered = sanitized.replaceAll(RegExp(r'[^0-9+\-*/().]'), '');
    final formatted = formatDigits(filtered);

    // Compute adjusted cursor based on number of significant chars before cursor
    final beforeCursor = newValue.text
        .substring(0, newValue.selection.end.clamp(0, newValue.text.length))
        .replaceAll(RegExp(r'[.,\s]'), '');
    int targetOffset = formatted.length;
    if (beforeCursor.isEmpty) {
      targetOffset = 0;
    } else {
      int seen = 0;
      for (int i = 0; i < formatted.length; i++) {
        if (formatted[i] != '.') {
          seen++;
        }
        if (seen >= beforeCursor.length) {
          targetOffset = i + 1;
          break;
        }
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: targetOffset.clamp(0, formatted.length),
      ),
    );
  }
}

/// Step 1 of category-first transaction entry: pick Category first.
/// Stays live-synced with [EditCategoriesPage] via `database.watchAllCategories`
/// and lets the user toggle between Expense / Income / All directly.
Future<void> showCategoryFirstPickerAndForm(
  BuildContext context, {
  required bool isIncome,
  String? initialWalletPk,
}) async {
  final selectedCategory = await _showCategoryPickerSheet(
    context,
    initialFilterMode: isIncome ? 1 : 0,
  );
  if (selectedCategory == null || !context.mounted) return;
  await showCategoryFirstTransactionForm(
    context,
    initialCategory: selectedCategory,
    initialIsIncome: selectedCategory.income,
    initialWalletPk: initialWalletPk,
  );
}

/// Step 2 of category-first transaction entry: full detail form
/// (Category, Amount + Calculator + Currency + Paid, Account, Date + Today, Time, Name, MORE ^).
Future<void> showCategoryFirstTransactionForm(
  BuildContext context, {
  required TransactionCategory initialCategory,
  required bool initialIsIncome,
  String? initialWalletPk,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _CategoryFirstTransactionFormPage(
        initialCategory: initialCategory,
        initialIsIncome: initialIsIncome,
        initialWalletPk: initialWalletPk,
      ),
    ),
  );
}

Future<void> showCategoryFirstTransactionPopup(
  BuildContext context, {
  required TransactionCategory initialCategory,
  required bool initialIsIncome,
  String? initialWalletPk,
  int? initialAmount,
  String? initialTitle,
  String? initialNotes,
  String? initialBrandId,
  String? voiceRawTranscript,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'VoiceTransactionPopup',
    barrierColor: Colors.black.withOpacity(isDark ? 0.48 : 0.28),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogCtx, anim, secondaryAnim) {
      final bottomInset = MediaQuery.viewInsetsOf(dialogCtx).bottom;
      final maxHeight = MediaQuery.sizeOf(dialogCtx).height * 0.84;
      return Stack(
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(dialogCtx).pop(),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: 460,
                      maxHeight: maxHeight,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF161618)
                          : NotionColors.pureWhite,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withOpacity(0.14)
                            : Colors.black.withOpacity(0.08),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.55 : 0.18),
                          blurRadius: 32,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(23),
                      child: _CategoryFirstTransactionFormPage(
                        initialCategory: initialCategory,
                        initialIsIncome: initialIsIncome,
                        initialWalletPk: initialWalletPk,
                        isPopupMode: true,
                        initialAmount: initialAmount,
                        initialTitle: initialTitle,
                        initialNotes: initialNotes,
                        initialBrandId: initialBrandId,
                        voiceRawTranscript: voiceRawTranscript,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (ctx, anim, secondaryAnim, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _CategoryFirstTransactionFormPage extends StatefulWidget {
  final TransactionCategory initialCategory;
  final bool initialIsIncome;
  final String? initialWalletPk;
  final bool isPopupMode;
  final int? initialAmount;
  final String? initialTitle;
  final String? initialNotes;
  final String? initialBrandId;
  final String? voiceRawTranscript;

  const _CategoryFirstTransactionFormPage({
    required this.initialCategory,
    required this.initialIsIncome,
    this.initialWalletPk,
    this.isPopupMode = false,
    this.initialAmount,
    this.initialTitle,
    this.initialNotes,
    this.initialBrandId,
    this.voiceRawTranscript,
  });

  @override
  State<_CategoryFirstTransactionFormPage> createState() =>
      _CategoryFirstTransactionFormPageState();
}

class _CategoryFirstTransactionFormPageState
    extends State<_CategoryFirstTransactionFormPage> {
  late TransactionCategory _selectedCategory;
  late bool _isIncome;
  bool _isPaid = true;
  bool _showMore = false;
  late String _selectedWalletPk;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final ShakeErrorController _amountShakeCtrl = ShakeErrorController();
  String? _selectedBrandId;

  BudgetReoccurence _reoccurrence = BudgetReoccurence.monthly;
  bool _doesRepeat = false;
  String _remindLabel = 'Don\'t remind';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _isIncome = widget.initialIsIncome;
    _selectedWalletPk =
        widget.initialWalletPk ?? appStateSettings["selectedWalletPk"] ?? "0";
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountCtrl.text = _ThousandsDotInputFormatter.formatDigits(
        widget.initialAmount!.toString(),
      );
    }
    if ((widget.initialTitle ?? '').trim().isNotEmpty) {
      _nameCtrl.text = widget.initialTitle!.trim();
    }
    if ((widget.initialNotes ?? '').trim().isNotEmpty) {
      _notesCtrl.text = widget.initialNotes!.trim();
      _showMore = true;
    }
    if ((widget.initialBrandId ?? '').trim().isNotEmpty) {
      _selectedBrandId = widget.initialBrandId!.trim().toLowerCase();
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    _amountShakeCtrl.dispose();
    super.dispose();
  }

  double? _evaluateAmount(String raw) {
    final cleaned = raw.replaceAll('.', '').replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final direct = double.tryParse(cleaned);
    if (direct != null) return direct;
    try {
      final p = Parser();
      final exp = p.parse(cleaned);
      final val = exp.evaluate(EvaluationType.REAL, ContextModel());
      if (val is num && val.isFinite) return val.toDouble();
    } catch (_) {}
    return null;
  }

  Future<void> _pickCategory() async {
    final picked = await _showCategoryPickerSheet(
      context,
      initialFilterMode: _isIncome ? 1 : 0,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCategory = picked;
        _isIncome = picked.income;
      });
    }
  }

  Future<void> _pickWallet(AllWallets allWallets) async {
    final picked = await showModalBottomSheet<TransactionWallet>(
      context: context,
      builder: (ctx) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: allWallets.list.length,
        itemBuilder: (_, i) {
          final w = allWallets.list[i];
          final walletBrandId = BrandTagCodec.decodeWalletIcon(w.iconName);
          return ListTile(
            leading: walletBrandId != null
                ? BrandIconWidget(brandId: walletBrandId, size: 30)
                : const Icon(Icons.account_balance_wallet_rounded),
            title: Text(w.name),
            subtitle: Text((w.currency ?? 'vnd').toUpperCase()),
            onTap: () => Navigator.of(ctx).pop(w),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedWalletPk = picked.walletPk);
    }
  }

  Future<void> _saveTransaction() async {
    if (_saving) return;
    final parsedAmount = _evaluateAmount(_amountCtrl.text);
    if (parsedAmount == null || parsedAmount <= 0) {
      _amountShakeCtrl.shake();
      openSnackbar(
        SnackbarMessage(
          icon: Icons.warning_amber_rounded,
          title: 'please-enter-amount'.tr(),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final combinedDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final tx = Transaction(
        transactionPk: "-1",
        pairedTransactionFk: null,
        name: _nameCtrl.text.trim().isEmpty
            ? _selectedCategory.name
            : _nameCtrl.text.trim(),
        amount: _isIncome ? parsedAmount.abs() : -parsedAmount.abs(),
        note: BrandTagCodec.encodeNoteWithBrand(
          _notesCtrl.text.trim(),
          _selectedBrandId,
        ),
        categoryFk: _selectedCategory.categoryPk,
        subCategoryFk: null,
        dateCreated: combinedDateTime,
        endDate: null,
        dateTimeModified: null,
        income: _isIncome,
        walletFk: _selectedWalletPk,
        paid: _doesRepeat ? false : _isPaid,
        skipPaid: false,
        type: _doesRepeat ? TransactionSpecialType.subscription : null,
        reoccurrence: _doesRepeat ? _reoccurrence : null,
        periodLength: _doesRepeat ? 1 : null,
        methodAdded: null,
        createdAnotherFutureTransaction: false,
        sharedKey: null,
        sharedOldKey: null,
        transactionOwnerEmail: null,
        transactionOriginalOwnerEmail: null,
        sharedStatus: null,
        sharedDateUpdated: null,
        sharedReferenceBudgetPk: null,
        upcomingTransactionNotification: null,
        originalDateDue: null,
        objectiveFk: null,
        objectiveLoanFk: null,
        budgetFksExclude: null,
      );

      await database.createOrUpdateTransaction(tx, insert: true);
      final rawVoice = widget.voiceRawTranscript;
      if (rawVoice != null && rawVoice.trim().isNotEmpty) {
        unawaited(
          VoiceBrandLearner.instance
              .learnFromCorrection(
                rawTranscript: rawVoice,
                finalBrandId: _selectedBrandId,
                finalTitle: _nameCtrl.text.trim(),
                finalNote: _notesCtrl.text.trim(),
                finalCategoryPk: _selectedCategory.categoryPk,
              )
              .catchError((_) => null),
        );
      }
      if (!mounted) return;
      HapticService.instance.play(Haptic.success);
      if (context.maybePro != null) {
        await showDialog<void>(
          context: context,
          barrierDismissible: true,
          barrierColor: Colors.black26,
          builder: (dlgCtx) => Center(
            child: ProSuccessCheck(
              playHaptic: false,
              onCompleted: () {
                Future.delayed(const Duration(milliseconds: 140), () {
                  if (Navigator.of(dlgCtx).canPop()) {
                    Navigator.of(dlgCtx).pop();
                  }
                });
              },
            ),
          ),
        );
      }
      if (!mounted) return;
      showDistortionWaveOverlay(
        context,
        type: DistortionWaveType.vertical,
        palette: _isIncome
            ? DistortionWavePalette.green
            : DistortionWavePalette.sunset,
        waveStyle: DistortionWaveStyle.subtle,
      );
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allWallets = Provider.of<AllWallets>(context);
    final wallet = allWallets.indexedByPk[_selectedWalletPk] ??
        (allWallets.list.isNotEmpty ? allWallets.list.first : null);
    final currencyCode =
        (wallet?.currency ?? 'vnd').toUpperCase();
    final primary = Theme.of(context).colorScheme.primary;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.14)
        : Colors.black.withOpacity(0.12);

    final formBody = Column(
      mainAxisSize: widget.isPopupMode ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (widget.isPopupMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 6),
            child: Row(
              children: [
                if (_selectedBrandId != null) ...[
                  BrandIconWidget(brandId: _selectedBrandId!, size: 28),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    _isIncome ? 'add-income'.tr() : 'add-expense'.tr(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
                // 1. Category selector
                _LabeledBox(
                  label: 'category'.tr(),
                  borderColor: borderColor,
                  onTap: _pickCategory,
                  child: Row(
                    children: [
                      _CategoryPickerGlyph(
                        category: _selectedCategory,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _selectedCategory.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Amount + Currency + Paid toggle
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: ShakeError(
                        controller: _amountShakeCtrl,
                        child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'amount'.tr(),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          suffixIcon: IconButton(
                            icon: Icon(
                              context.maybePro != null
                                  ? LucideIcons.calculator
                                  : Icons.calculate_outlined,
                              color: context.maybePro != null
                                  ? proIconColor(context)
                                  : null,
                            ),
                            onPressed: () {
                              final initialVal =
                                  _evaluateAmount(_amountCtrl.text) ?? 0;
                              openBottomSheet(
                                context,
                                PopupFramework(
                                  title: 'enter-amount'.tr(),
                                  hasPadding: false,
                                  underTitleSpace: false,
                                  child: SelectAmount(
                                    amountPassed: initialVal > 0
                                        ? initialVal.toStringAsFixed(0)
                                        : '0',
                                    setSelectedAmount: (amount, _) {
                                      final formatted =
                                          _ThousandsDotInputFormatter
                                              .formatDigits(
                                        amount.abs().round().toString(),
                                      );
                                      _amountCtrl.value = TextEditingValue(
                                        text: formatted,
                                        selection: TextSelection.collapsed(
                                          offset: formatted.length,
                                        ),
                                      );
                                    },
                                    next: () {
                                      Navigator.of(context).pop();
                                    },
                                    nextLabel: 'done'.tr(),
                                    walletPkForCurrency: _selectedWalletPk,
                                    allowZero: false,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            _ThousandsDotInputFormatter(),
                          ],
                          autofocus: !widget.isPopupMode,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            hintText: '10.000',
                          ),
                        ),
                      ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        currencyCode,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      children: [
                        Text(
                          'paid'.tr(),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Switch(
                          value: _isPaid,
                          onChanged: (v) => setState(() => _isPaid = v),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 3. Account / Wallet selector
                _LabeledBox(
                  label: 'account'.tr(),
                  borderColor: borderColor,
                  onTap: () => _pickWallet(allWallets),
                  child: Row(
                    children: [
                      if (BrandTagCodec.decodeWalletIcon(wallet?.iconName) !=
                          null)
                        BrandIconWidget(
                          brandId:
                              BrandTagCodec.decodeWalletIcon(wallet?.iconName)!,
                          size: 24,
                        )
                      else
                        const Icon(Icons.credit_card_rounded, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          wallet?.name ?? 'account'.tr(),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Date + Today pill
                Row(
                  children: [
                    Expanded(
                      child: _LabeledBox(
                        label: 'date'.tr(),
                        borderColor: borderColor,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                DateFormat.yMMMMd(
                                        safeLocaleOf(context).toLanguageTag())
                                    .format(_selectedDate),
                                style: const TextStyle(fontSize: 15),
                              ),
                            ),
                            const Icon(Icons.calendar_today_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonal(
                      onPressed: () {
                        setState(() => _selectedDate = DateTime.now());
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text('today'.tr()),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 5. Time
                _LabeledBox(
                  label: 'time'.tr(),
                  borderColor: borderColor,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _selectedTime,
                    );
                    if (picked != null) {
                      setState(() => _selectedTime = picked);
                    }
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _selectedTime.format(context),
                          style: const TextStyle(fontSize: 15),
                        ),
                      ),
                      const Icon(Icons.access_time_rounded, size: 20),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 6. Name
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'name'.tr(),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([_nameCtrl, _notesCtrl]),
                  builder: (context, _) {
                    final combinedQuery =
                        '${_nameCtrl.text} ${_notesCtrl.text}'.trim();
                    return BrandSuggestionStrip(
                      queryText: combinedQuery,
                      selectedBrandId: _selectedBrandId,
                      preferBanks: false,
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      onSelect: (brand) {
                        setState(() => _selectedBrandId = brand.id);
                      },
                      onClear: () {
                        setState(() => _selectedBrandId = null);
                      },
                      onOpenPicker: () async {
                        final res = await showBrandPickerSheet(
                          context,
                          initialBrandId: _selectedBrandId,
                          preferBanks: false,
                          initialQuery:
                              _selectedBrandId == null ? combinedQuery : null,
                        );
                        if (!mounted || res == null) return;
                        if (res == kBrandPickerCleared) {
                          setState(() => _selectedBrandId = null);
                        } else if (res is BrandItem) {
                          setState(() => _selectedBrandId = res.id);
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 10),

                // 7. MORE ^ expandable toggle
                Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() => _showMore = !_showMore),
                    icon: Icon(
                      _showMore
                          ? Icons.arrow_drop_up_rounded
                          : Icons.arrow_drop_down_rounded,
                    ),
                    label: Text(
                      'MORE',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: primary,
                      ),
                    ),
                  ),
                ),

                if (_showMore) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'notes'.tr(),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LabeledBox(
                    label: 'repeat'.tr(),
                    borderColor: borderColor,
                    onTap: () {
                      setState(() => _doesRepeat = !_doesRepeat);
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _doesRepeat
                                ? _reoccurrence.name.capitalizeFirst
                                : 'Does not repeat',
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down_rounded),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LabeledBox(
                    label: 'remind'.tr(),
                    borderColor: borderColor,
                    onTap: () {
                      setState(() {
                        _remindLabel = _remindLabel == "Don't remind"
                            ? "At time"
                            : "Don't remind";
                      });
                    },
                    child: Text(_remindLabel),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isIncome,
                    onChanged: (v) => setState(() => _isIncome = v ?? false),
                    title: Text('income'.tr()),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ],
            ),
          ),

          // Sticky Circular Cancel (X) on the LEFT + Bi-directional Slide-to-Confirm
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 60,
                    height: 60,
                    child: Material(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF18181B)
                          : const Color(0xFFF4F4F5),
                      shape: CircleBorder(
                        side: BorderSide(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF3F3F46)
                              : const Color(0xFFD4D4D8),
                          width: 1.2,
                        ),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(),
                        child: Icon(
                          Icons.close_rounded,
                          size: 24,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFFE4E4E7)
                              : const Color(0xFF27272A),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SlideToConfirm(
                      height: 60,
                      label: isVietnameseLocale(context)
                          ? 'Trượt để lưu'
                          : 'Slide to save',
                      confirmingLabel: isVietnameseLocale(context)
                          ? 'Đang lưu...'
                          : 'Saving...',
                      doneLabel: isVietnameseLocale(context)
                          ? 'Đã lưu'
                          : 'Saved',
                      disabled: _saving,
                      resetAfter: const Duration(milliseconds: 1800),
                      onConfirm: () async {
                        final parsedAmount = _evaluateAmount(_amountCtrl.text);
                        if (parsedAmount == null || parsedAmount <= 0) {
                          _amountShakeCtrl.shake();
                          openSnackbar(
                            SnackbarMessage(
                              icon: Icons.warning_amber_rounded,
                              title: 'please-enter-amount'.tr(),
                            ),
                          );
                          throw StateError('invalid_amount');
                        }
                        await _saveTransaction();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    if (widget.isPopupMode) {
      return formBody;
    }
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _isIncome ? 'add-income'.tr() : 'add-expense'.tr(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: formBody,
    );
  }
}

class _LabeledBox extends StatelessWidget {
  final String label;
  final Color borderColor;
  final VoidCallback onTap;
  final Widget child;

  const _LabeledBox({
    required this.label,
    required this.borderColor,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
        child: child,
      ),
    );
  }
}
