import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../struct/databaseGlobal.dart';
import '../../v2_core/ai/ai_provider_config.dart';
import '../../v2_core/ai/ai_receipt_scanner.dart';
import '../../v2_core/localization/v2_locale.dart';
import '../../v2_core/widgets/distortion_wave.dart';
import '../../v2_core/widgets/image_generation_effect.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../../v2_data/sync/delta_sync_engine.dart';
import '../inbox_swipe/inbox_swipe_controller.dart';
import 'receipt_ocr_factory.dart';
import 'receipt_ocr_provider.dart';
import 'share_intent_bridge.dart';
import 'vn_receipt_post_processor.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_tokens.dart';

Color _scannerAccent(BuildContext context) {
  final ProTokens? pro = context.maybePro;
  if (pro != null) return pro.brandLime;
  return Theme.of(context).colorScheme.primary;
}

Color _scannerOnAccent(BuildContext context) {
  final ProTokens? pro = context.maybePro;
  if (pro != null) return const Color(0xFF0A0B0D);
  return Theme.of(context).colorScheme.onPrimary;
}

Color _scannerSurfaceBg(BuildContext context) {
  final ProTokens? pro = context.maybePro;
  if (pro != null) return pro.isDark ? pro.bgBase : const Color(0xFF09090B);
  return const Color(0xFF0B0D10);
}

/// Returned when [OcrScannerPage] runs in `returnParsedOnly` mode (e.g. from
/// AddTransactionPage) so the caller can populate its transaction form directly.
class OcrScanOutcome {
  final AiReceiptScanResult scanResult;
  final String imagePath;
  final OcrIngestionResult? ingestionResult;

  const OcrScanOutcome({
    required this.scanResult,
    required this.imagePath,
    this.ingestionResult,
  });
}

enum _ScannerStage {
  viewfinder,
  processing,
  result,
}

/// Custom in-app camera scanner for both bank transfer bills and shopping receipts.
///
/// Uses an embedded `CameraController` (flash, pinch/slider zoom, tap-to-focus)
/// instead of spawning the external OS camera app, avoiding crashes, lag, and
/// activity reloads on Android.
///
/// After capture (or gallery pick), plays the **reversed** Libraries.dev `img-fx`
/// `ImageGeneration` shader cycle:
///   Captured Photo -> churning pixel-mosaic shader -> recognized transaction card.
class OcrScannerPage extends ConsumerStatefulWidget {
  /// When true, the page returns an [OcrScanOutcome] without inserting into
  /// `pending_transactions` (used by AddTransactionPage).
  final bool returnParsedOnly;

  /// Optional hint preselected on open.
  final ReceiptScanHint initialHint;

  /// Optional SharedPreferences override (defaults to global `sharedPreferences`).
  final SharedPreferences? prefs;

  /// Visual shader preset for the processing effect.
  final ImageGenerationPreset preset;

  const OcrScannerPage({
    super.key,
    this.returnParsedOnly = false,
    this.initialHint = ReceiptScanHint.auto,
    this.prefs,
    this.preset = ImageGenerationPreset.pixelsOrganic,
  });

  static Future<OcrScanOutcome?> open(
    BuildContext context, {
    bool returnParsedOnly = false,
    ReceiptScanHint initialHint = ReceiptScanHint.auto,
    SharedPreferences? prefs,
    ImageGenerationPreset preset = ImageGenerationPreset.pixelsOrganic,
  }) {
    return Navigator.of(context).push<OcrScanOutcome>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => OcrScannerPage(
          returnParsedOnly: returnParsedOnly,
          initialHint: initialHint,
          prefs: prefs,
          preset: preset,
        ),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  ConsumerState<OcrScannerPage> createState() => _OcrScannerPageState();
}

class _OcrScannerPageState extends ConsumerState<OcrScannerPage>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription> _cameras = const [];
  bool _cameraInitializing = false;
  String? _cameraError;

  FlashMode _flashMode = FlashMode.off;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _currentZoom = 1.0;
  double _baseZoomOnScale = 1.0;
  Offset? _focusPoint;
  Timer? _focusHideTimer;

  _ScannerStage _stage = _ScannerStage.viewfinder;
  ImageGenerationPhase _fxPhase = ImageGenerationPhase.photo;
  ReceiptScanHint _scanHint = ReceiptScanHint.auto;

  String? _capturedPath;
  Uint8List? _capturedBytes;
  bool _isCapturing = false;
  bool _disposed = false;

  AiReceiptScanResult? _scanResult;
  OcrIngestionResult? _ingestionResult;

  SharedPreferences? get _prefs {
    if (widget.prefs != null) return widget.prefs;
    try {
      return sharedPreferences;
    } catch (_) {
      return null;
    }
  }

  bool get _supportsCameraPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _scanHint = widget.initialHint;
    WidgetsBinding.instance.addObserver(this);
    if (_supportsCameraPlatform) {
      unawaited(_initCamera());
    } else {
      _cameraError = 'Thiết bị không hỗ trợ camera trực tiếp. Vui lòng chọn ảnh từ thư viện.';
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (!_supportsCameraPlatform || _stage != _ScannerStage.viewfinder) {
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (controller != null && controller.value.isInitialized) {
        _cameraController = null;
        unawaited(controller.dispose());
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraController == null && !_cameraInitializing && mounted) {
        unawaited(_initCamera());
      }
    }
  }

  Future<void> _initCamera() async {
    if (_cameraInitializing || _disposed || !_supportsCameraPlatform) return;
    setState(() {
      _cameraInitializing = true;
      _cameraError = null;
    });

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraError = 'Không tìm thấy camera trên thiết bị.';
          _cameraInitializing = false;
        });
        return;
      }

      final backCam = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      final prev = _cameraController;
      _cameraController = null;
      await prev?.dispose();

      final controller = CameraController(
        backCam,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.jpeg
            : ImageFormatGroup.bgra8888,
      );

      await controller.initialize();
      try {
        await controller.setFocusMode(FocusMode.auto);
      } catch (_) {}
      try {
        await controller.setFlashMode(_flashMode);
      } catch (_) {
        _flashMode = FlashMode.off;
      }

      double minZ = 1.0;
      double maxZ = 1.0;
      try {
        minZ = await controller.getMinZoomLevel();
        maxZ = await controller.getMaxZoomLevel();
      } catch (_) {}

      if (!mounted || _disposed) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _minZoom = minZ;
        _maxZoom = maxZ.clamp(minZ, 8.0);
        _currentZoom = minZ;
        _cameraInitializing = false;
      });
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() {
        _cameraInitializing = false;
        _cameraError =
            'Không thể mở camera. Hãy kiểm tra quyền Camera hoặc chọn ảnh từ thư viện.';
      });
    }
  }

  Future<void> _disposeCameraSafely() async {
    final ctrl = _cameraController;
    _cameraController = null;
    if (ctrl != null) {
      try {
        await ctrl.setFlashMode(FlashMode.off);
      } catch (_) {}
      try {
        await ctrl.dispose();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _focusHideTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final ctrl = _cameraController;
    _cameraController = null;
    if (ctrl != null) {
      unawaited(ctrl.dispose());
    }
    super.dispose();
  }

  Future<void> _cycleFlash() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final next = _flashMode == FlashMode.off
        ? FlashMode.torch
        : (_flashMode == FlashMode.torch ? FlashMode.auto : FlashMode.off);
    try {
      await ctrl.setFlashMode(next);
      if (mounted) {
        setState(() => _flashMode = next);
      }
      HapticService.instance.play(Haptic.toggle);
    } catch (_) {}
  }

  Future<void> _setZoom(double value) async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final clamped = value.clamp(_minZoom, _maxZoom);
    if ((clamped - _currentZoom).abs() < 0.02) return;
    setState(() => _currentZoom = clamped);
    try {
      await ctrl.setZoomLevel(clamped);
    } catch (_) {}
  }

  Future<void> _handleTapToFocus(TapUpDetails details, BoxConstraints box) async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final normalized = Offset(
      (details.localPosition.dx / box.maxWidth).clamp(0.0, 1.0),
      (details.localPosition.dy / box.maxHeight).clamp(0.0, 1.0),
    );
    setState(() => _focusPoint = details.localPosition);
    _focusHideTimer?.cancel();
    _focusHideTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _focusPoint = null);
    });
    try {
      await ctrl.setFocusPoint(normalized);
      await ctrl.setExposurePoint(normalized);
    } catch (_) {}
  }

  Future<void> _capturePhoto() async {
    final ctrl = _cameraController;
    if (_isCapturing || ctrl == null || !ctrl.value.isInitialized) return;
    _isCapturing = true;
    HapticService.instance.play(Haptic.press);
    try {
      final file = await ctrl.takePicture();
      if (_flashMode == FlashMode.torch) {
        try {
          await ctrl.setFlashMode(FlashMode.off);
          _flashMode = FlashMode.off;
        } catch (_) {}
      }
      if (!mounted) return;
      final bytes = await _readSafeBytes(file.path);
      await _startProcessingImage(file.path, bytes: bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không chụp được ảnh. Vui lòng thử lại hoặc chọn ảnh.'),
          ),
        );
      }
    } finally {
      _isCapturing = false;
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isCapturing) return;
    _isCapturing = true;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      final bytes = await _readSafeBytes(picked.path, xfile: picked);
      await _startProcessingImage(picked.path, bytes: bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không mở được thư viện ảnh.'),
          ),
        );
      }
    } finally {
      _isCapturing = false;
    }
  }

  Future<Uint8List?> _readSafeBytes(String path, {XFile? xfile}) async {
    try {
      if (xfile != null) {
        return await xfile.readAsBytes();
      }
      if (!kIsWeb && path.isNotEmpty) {
        final f = File(path);
        if (await f.exists()) {
          return await f.readAsBytes();
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _startProcessingImage(String path, {Uint8List? bytes}) async {
    // Step 1: Show crisp captured photo immediately.
    setState(() {
      _capturedPath = path;
      _capturedBytes = bytes;
      _stage = _ScannerStage.processing;
      _fxPhase = ImageGenerationPhase.photo;
      _scanResult = null;
      _ingestionResult = null;
    });

    // Free camera hardware promptly during processing to minimize RAM & prevent lag.
    unawaited(_disposeCameraSafely());

    // Brief beat on the crisp captured photo so user clearly sees the reversed transition:
    // Captured Photo -> ImageGeneration pixel-mosaic -> recognized transaction.
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    setState(() {
      _fxPhase = ImageGenerationPhase.generating;
    });

    final minAnimStart = DateTime.now();
    ReceiptOcrProvider? localTempProvider;
    try {
      final sharedProvider = _safeReadOcrProvider();
      final ocrProvider = sharedProvider ?? createPlatformReceiptOcrProvider();
      if (sharedProvider == null) localTempProvider = ocrProvider;

      AiReceiptScanResult finalScan;
      OcrIngestionResult? ingestion;

      final db = _safeReadV2Db();
      if (!widget.returnParsedOnly && db != null) {
        final pipeline = ReceiptOcrPipeline(
          db: db,
          provider: ocrProvider,
          prefs: _prefs,
          onLocalMutation: () {
            try {
              ref.read(syncControllerProvider.notifier).notifyLocalMutation();
            } catch (_) {}
          },
        );
        ingestion = await pipeline.processImageToPending(
          path,
          hint: _scanHint,
          preloadedImageBytes: bytes,
        );
        if (ingestion != null) {
          finalScan = AiReceiptScanResult(
            parsed: ingestion.parsed,
            documentKind: ingestion.documentKind,
            direction: ingestion.direction,
            cleanNote: ingestion.entry.sanitizedSnippet,
            usedAi: ingestion.usedAi,
            providerLabel: ingestion.providerLabel,
          );
          try {
            await ref.read(inboxSwipeControllerProvider.notifier).refresh();
            ref.read(v2LastOcrResultProvider.notifier).state = ingestion;
          } catch (_) {}
        } else {
          finalScan = _fallbackErrorScan('Không thể lưu kết quả quét.');
        }
      } else {
        final rawOcr = ocrProvider.supportsOfflineOcr
            ? await ocrProvider.recognizeImage(path)
            : ReceiptOcrRawResult(
                fullText: '',
                lines: const [],
                requiresManualEntry: false,
                imagePath: path,
              );
        List<String> catNames = const [];
        List<String> walletNames = const [];
        if (db != null) {
          try {
            final cats = await db.select(db.categories).get();
            final wallets = await db.select(db.wallets).get();
            catNames = cats.map((c) => c.name).toList();
            walletNames = wallets.map((w) => w.name).toList();
          } catch (_) {}
        }
        final scanner = AiReceiptScanner.fromPrefs(_prefs);
        finalScan = await scanner.scan(
          imagePath: path,
          localOcrRaw: rawOcr,
          hint: _scanHint,
          categoryNames: catNames,
          walletNames: walletNames,
          preloadedImageBytes: bytes,
        );
      }

      // Ensure the ImageGeneration effect plays smoothly for at least ~1.15s
      final elapsed = DateTime.now().difference(minAnimStart);
      const minDuration = Duration(milliseconds: 1150);
      if (elapsed < minDuration) {
        await Future<void>.delayed(minDuration - elapsed);
      }
      if (!mounted) return;

      HapticService.instance.play(Haptic.success);
      setState(() {
        _scanResult = finalScan;
        _ingestionResult = ingestion;
        _fxPhase = ImageGenerationPhase.revealing;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanResult = _fallbackErrorScan('Không đọc được ảnh hóa đơn. Vui lòng thử lại.');
        _fxPhase = ImageGenerationPhase.revealing;
      });
    } finally {
      if (localTempProvider != null) {
        unawaited(localTempProvider.dispose());
      }
    }
  }

  ReceiptOcrProvider? _safeReadOcrProvider() {
    try {
      return ref.read(receiptOcrProvider);
    } catch (_) {
      return null;
    }
  }

  dynamic _safeReadV2Db() {
    try {
      return ref.read(v2DatabaseProvider);
    } catch (_) {
      return null;
    }
  }

  AiReceiptScanResult _fallbackErrorScan(String message) {
    return AiReceiptScanResult(
      parsed: ParsedReceiptResult(
        merchantOrTitle: 'Hóa đơn cần kiểm tra',
        amountMinor: null,
        occurredAt: DateTime.now(),
        confidence: 0.0,
        needsManualReview: true,
        sanitizedSnippet: message,
        warningMessage: message,
      ),
      documentKind: ReceiptDocumentKind.unknown,
      direction: 'expense',
      usedAi: false,
    );
  }

  Future<void> _retake() async {
    setState(() {
      _stage = _ScannerStage.viewfinder;
      _fxPhase = ImageGenerationPhase.photo;
      _capturedPath = null;
      _capturedBytes = null;
      _scanResult = null;
      _ingestionResult = null;
    });
    if (_supportsCameraPlatform) {
      await _initCamera();
    }
  }

  void _confirmAndClose() {
    final res = _scanResult;
    final path = _capturedPath;
    if (res == null || path == null) {
      Navigator.of(context).pop();
      return;
    }
    showDistortionWaveOverlay(
      context,
      type: DistortionWaveType.vertical,
      palette: DistortionWavePalette.ocean,
      waveStyle: DistortionWaveStyle.subtle,
    );
    Navigator.of(context).pop(
      OcrScanOutcome(
        scanResult: res,
        imagePath: path,
        ingestionResult: _ingestionResult,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = isVietnameseLocale(context);
    return Scaffold(
      backgroundColor: _scannerSurfaceBg(context),
      body: SafeArea(
        child: _stage == _ScannerStage.viewfinder
            ? _buildViewfinder(context, isVi)
            : _buildProcessingAndReveal(context, isVi),
      ),
    );
  }

  Widget _buildViewfinder(BuildContext context, bool isVi) {
    final ctrl = _cameraController;
    final hasLivePreview = ctrl != null && ctrl.value.isInitialized;
    final activeSlots = AiProviderConfig.activeSlots(_prefs);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Live camera preview with pinch-to-zoom & tap-to-focus
        if (hasLivePreview)
          LayoutBuilder(
            builder: (ctx, box) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _handleTapToFocus(d, box),
                onScaleStart: (_) => _baseZoomOnScale = _currentZoom,
                onScaleUpdate: (d) {
                  if (d.pointerCount >= 2 && _maxZoom > _minZoom) {
                    unawaited(_setZoom(_baseZoomOnScale * d.scale));
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRect(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: ctrl.value.previewSize?.height ?? box.maxWidth,
                          height: ctrl.value.previewSize?.width ?? box.maxHeight,
                          child: CameraPreview(ctrl),
                        ),
                      ),
                    ),
                    if (_focusPoint != null)
                      Positioned(
                        left: _focusPoint!.dx - 28,
                        top: _focusPoint!.dy - 28,
                        child: IgnorePointer(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _scannerAccent(context),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          )
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: _cameraInitializing
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: _scannerAccent(context)),
                        const SizedBox(height: 14),
                        const Text(
                          'Đang mở camera...',
                          style: TextStyle(color: Colors.white70, fontSize: 14),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_camera_outlined,
                          color: Colors.white54,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _cameraError ?? 'Camera chưa sẵn sàng.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _pickFromGallery,
                          icon: const Icon(Icons.photo_library_rounded),
                          label: Text(isVi ? 'Chọn ảnh từ thư viện' : 'Pick from Gallery'),
                        ),
                        if (_supportsCameraPlatform) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _initCamera,
                            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                            label: Text(
                              isVi ? 'Thử mở lại camera' : 'Retry camera',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),

        // Subtle dark corner framing reticle
        if (hasLivePreview)
          IgnorePointer(
            child: Center(
              child: Container(
                width: MediaQuery.sizeOf(context).width * 0.84,
                height: MediaQuery.sizeOf(context).height * 0.50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.32),
                    width: 1.5,
                  ),
                ),
                child: const _ReticleCorners(),
              ),
            ),
          ),

        // Top bar: close, AI badge, flash toggle
        Positioned(
          top: 10,
          left: 14,
          right: 14,
          child: Row(
            children: [
              _CircleIconBtn(
                icon: Icons.close_rounded,
                tooltip: isVi ? 'Đóng' : 'Close',
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.46),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.18),
                        width: 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: activeSlots.isNotEmpty
                                ? _scannerAccent(context)
                                : Colors.white54,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            activeSlots.isNotEmpty
                                ? (isVi ? 'Quét thông minh' : 'Smart Scan')
                                : (isVi ? 'Quét hóa đơn' : 'Receipt Scan'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _CircleIconBtn(
                icon: _flashMode == FlashMode.torch
                    ? Icons.flash_on_rounded
                    : (_flashMode == FlashMode.auto
                        ? Icons.flash_auto_rounded
                        : Icons.flash_off_rounded),
                active: _flashMode != FlashMode.off,
                tooltip: 'Flash',
                onTap: hasLivePreview ? _cycleFlash : null,
              ),
            ],
          ),
        ),

        // Bottom control deck: bill type chips + zoom controls + shutter + gallery
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.76),
                  Colors.black.withOpacity(0.92),
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Document hint selector: Auto / Bill CK / Mua sắm
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _HintPill(
                      label: isVi ? 'Tự động' : 'Auto',
                      selected: _scanHint == ReceiptScanHint.auto,
                      onTap: () =>
                          setState(() => _scanHint = ReceiptScanHint.auto),
                    ),
                    _HintPill(
                      label: isVi ? 'Bill chuyển khoản' : 'Transfer Bill',
                      selected: _scanHint == ReceiptScanHint.transferBill,
                      onTap: () => setState(
                        () => _scanHint = ReceiptScanHint.transferBill,
                      ),
                    ),
                    _HintPill(
                      label: isVi ? 'Hóa đơn mua sắm' : 'Shopping Bill',
                      selected: _scanHint == ReceiptScanHint.shoppingReceipt,
                      onTap: () => setState(
                        () => _scanHint = ReceiptScanHint.shoppingReceipt,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Zoom controls (slider + quick chips)
                if (hasLivePreview && _maxZoom > _minZoom + 0.1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        Text(
                          '${_currentZoom.toStringAsFixed(1)}x',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: _currentZoom.clamp(_minZoom, _maxZoom),
                              min: _minZoom,
                              max: _maxZoom,
                              activeColor: _scannerAccent(context),
                              inactiveColor: Colors.white24,
                              onChanged: _setZoom,
                            ),
                          ),
                        ),
                        if (_maxZoom >= 2.0)
                          GestureDetector(
                            onTap: () => _setZoom(
                              _currentZoom < 1.8 ? 2.0 : _minZoom,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _currentZoom < 1.8 ? '2x' : '1x',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                const SizedBox(height: 12),

                // Main row: Gallery | Shutter | Switch hint placeholder
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _CircleIconBtn(
                      icon: Icons.photo_library_rounded,
                      size: 52,
                      tooltip: isVi ? 'Thư viện' : 'Gallery',
                      onTap: _pickFromGallery,
                    ),
                    GestureDetector(
                      onTap: hasLivePreview ? _capturePhoto : _pickFromGallery,
                      child: Container(
                        width: 76,
                        height: 76,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3.5),
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                          child: hasLivePreview
                              ? null
                              : const Icon(
                                  Icons.photo_library_rounded,
                                  color: Color(0xFF070B14),
                                ),
                        ),
                      ),
                    ),
                    _CircleIconBtn(
                      icon: _flashMode == FlashMode.torch
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      size: 52,
                      active: _flashMode == FlashMode.torch,
                      tooltip: 'Đèn pin',
                      onTap: hasLivePreview ? _cycleFlash : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProcessingAndReveal(BuildContext context, bool isVi) {
    final res = _scanResult;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          // Top header
          Row(
            children: [
              _CircleIconBtn(
                icon: Icons.close_rounded,
                tooltip: isVi ? 'Đóng' : 'Close',
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _fxPhase == ImageGenerationPhase.done
                      ? (isVi ? 'Đã nhận diện giao dịch' : 'Transaction Detected')
                      : (_fxPhase == ImageGenerationPhase.revealing
                          ? (isVi ? 'Đang hoàn tất...' : 'Finalizing...')
                          : (isVi ? 'AI đang phân tích bill' : 'Analyzing Bill')),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Reversed ImageGeneration effect canvas:
          // Captured photo -> generating pixel-mosaic shader -> recognized card
          Expanded(
            child: ImageGenerationEffect(
              phase: _fxPhase,
              preset: widget.preset,
              imagePath: _capturedPath,
              imageBytes: _capturedBytes,
              borderRadius: BorderRadius.circular(24),
              onRevealComplete: () {
                if (mounted && _stage != _ScannerStage.result) {
                  setState(() {
                    _stage = _ScannerStage.result;
                    _fxPhase = ImageGenerationPhase.done;
                  });
                }
              },
              revealedChild: res == null
                  ? const SizedBox.shrink()
                  : _RecognizedTransactionCard(
                      result: res,
                      imagePath: _capturedPath,
                      imageBytes: _capturedBytes,
                      isVi: isVi,
                      returnParsedOnly: widget.returnParsedOnly,
                      onRetake: _retake,
                      onConfirm: _confirmAndClose,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecognizedTransactionCard extends StatelessWidget {
  final AiReceiptScanResult result;
  final String? imagePath;
  final Uint8List? imageBytes;
  final bool isVi;
  final bool returnParsedOnly;
  final VoidCallback onRetake;
  final VoidCallback onConfirm;

  const _RecognizedTransactionCard({
    required this.result,
    required this.imagePath,
    required this.imageBytes,
    required this.isVi,
    required this.returnParsedOnly,
    required this.onRetake,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final parsed = result.parsed;
    final isIncome = result.direction == 'income';
    final isTransfer = result.documentKind == ReceiptDocumentKind.transferBill;
    final hasAmount = parsed.amountMinor != null && parsed.amountMinor! > 0;
    final ProTokens? pro = context.maybePro;
    final Color themeAccent = _scannerAccent(context);
    final accent = isIncome
        ? (pro?.income ?? const Color(0xFF10B981))
        : (isTransfer ? themeAccent : (pro?.warning ?? const Color(0xFFF59E0B)));
    final dateFmt = DateFormat('dd/MM/yyyy • HH:mm').format(parsed.occurredAt);
    final confPct = (parsed.confidence * 100).round();

    return Container(
      decoration: BoxDecoration(
        color: pro?.isDark == true ? pro!.bgElevated2 : const Color(0xFF121417),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Badges row (always single row)
                  Row(
                    children: [
                      Flexible(
                        child: _InfoChip(
                          icon: isTransfer
                              ? Icons.account_balance_rounded
                              : Icons.receipt_long_rounded,
                          label: isVi
                              ? result.documentKind.displayLabelVi
                              : result.documentKind.displayLabelEn,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: _InfoChip(
                          icon: result.usedAi
                              ? Icons.document_scanner_rounded
                              : Icons.offline_bolt_rounded,
                          label: result.usedAi
                              ? (isVi ? 'Thông minh' : 'Smart')
                              : (isVi ? 'Cục bộ' : 'Local'),
                          color: result.usedAi
                              ? themeAccent
                              : Colors.white60,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _InfoChip(
                        icon: Icons.verified_outlined,
                        label: '$confPct%',
                        color: confPct >= 75
                            ? const Color(0xFF34D399)
                            : const Color(0xFFFBBF24),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Thumbnail preview + Amount
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (imageBytes != null || (imagePath ?? '').isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 64,
                            height: 82,
                            child: imageBytes != null
                                ? Image.memory(imageBytes!, fit: BoxFit.cover)
                                : Image.file(
                                    File(imagePath!),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: Colors.white10,
                                      child: const Icon(
                                        Icons.receipt_rounded,
                                        color: Colors.white54,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isIncome
                                  ? (isVi ? 'TIỀN VÀO' : 'INCOME')
                                  : (isVi ? 'CHI TIÊU' : 'EXPENSE'),
                              style: TextStyle(
                                color: accent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                hasAmount
                                    ? VndAmountMapper.formatVnd(
                                        parsed.amountMinor!,
                                        showSign: true,
                                        isIncome: isIncome,
                                      )
                                    : (isVi ? 'Chưa rõ số tiền' : 'No amount'),
                                style: TextStyle(
                                  color: hasAmount
                                      ? Colors.white
                                      : const Color(0xFFFBBF24),
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Structured details
                  _DetailRow(
                    icon: Icons.storefront_rounded,
                    label: isVi ? 'Tiêu đề / Cửa hàng' : 'Title / Merchant',
                    value: parsed.merchantOrTitle,
                  ),
                  const SizedBox(height: 12),
                  _DetailRow(
                    icon: Icons.schedule_rounded,
                    label: isVi ? 'Thời gian' : 'Date & time',
                    value: dateFmt,
                  ),
                  if ((result.suggestedCategoryHint ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.category_rounded,
                      label: isVi ? 'Danh mục gợi ý' : 'Suggested category',
                      value: result.suggestedCategoryHint!,
                    ),
                  ],
                  const SizedBox(height: 12),
                  _DetailRow(
                    icon: Icons.notes_rounded,
                    label: isVi ? 'Nội dung' : 'Note',
                    value: result.displayNote,
                  ),

                  if (parsed.warningMessage != null &&
                      parsed.warningMessage!.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withOpacity(0.42),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: Color(0xFFFBBF24),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              parsed.warningMessage!,
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Action buttons
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.08)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onRetake,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(isVi ? 'Chụp lại' : 'Retake'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: onConfirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: _scannerAccent(context),
                      foregroundColor: _scannerOnAccent(context),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      returnParsedOnly
                          ? (isVi ? 'Điền vào giao dịch' : 'Fill transaction')
                          : (isVi ? 'Đã đưa vào chờ duyệt' : 'Done & review'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _scannerAccent(context)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.32,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HintPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _HintPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = _scannerAccent(context);
    final Color onAccent = _scannerOnAccent(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? accent : Colors.white.withOpacity(0.20),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? onAccent : Colors.white70,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final bool active;
  final double size;

  const _CircleIconBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.active = false,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = _scannerAccent(context);
    final Color onAccent = _scannerOnAccent(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? accent : Colors.black.withOpacity(0.48),
        shape: CircleBorder(
          side: BorderSide(
            color: active ? accent : Colors.white.withOpacity(0.20),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              color: onTap == null
                  ? Colors.white38
                  : (active ? onAccent : Colors.white),
              size: size * 0.48,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReticleCorners extends StatelessWidget {
  const _ReticleCorners();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ReticleCornersPainter(color: _scannerAccent(context)),
    );
  }
}

class _ReticleCornersPainter extends CustomPainter {
  final Color color;

  const _ReticleCornersPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    const r = 18.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      p,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, 0)
        ..lineTo(size.width - r, 0)
        ..quadraticBezierTo(size.width, 0, size.width, r)
        ..lineTo(size.width, len),
      p,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - len)
        ..lineTo(0, size.height - r)
        ..quadraticBezierTo(0, size.height, r, size.height)
        ..lineTo(len, size.height),
      p,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width - r, size.height)
        ..quadraticBezierTo(size.width, size.height, size.width, size.height - r)
        ..lineTo(size.width, size.height - len),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _ReticleCornersPainter oldDelegate) =>
      oldDelegate.color != color;
}
