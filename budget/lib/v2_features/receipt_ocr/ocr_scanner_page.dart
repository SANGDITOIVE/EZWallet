import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import '../../struct/databaseGlobal.dart';
import '../../v2_core/ai/ai_receipt_scanner.dart';
import '../../v2_core/localization/v2_locale.dart';
import '../../v2_core/widgets/distortion_wave.dart';
import '../../v2_core/widgets/image_generation_effect.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../../v2_data/sync/delta_sync_engine.dart';
import '../inbox_swipe/inbox_swipe_controller.dart';
import 'adjustable_scan_frame.dart';
import 'ocr_image_cropper.dart';
import 'receipt_ocr_factory.dart';
import 'receipt_ocr_provider.dart';
import 'share_intent_bridge.dart';
import 'vn_receipt_post_processor.dart';
import 'vn_stock_order_post_processor.dart';

Color _scannerAccent(BuildContext context) {
  final ProTokens? pro = context.maybePro;
  if (pro != null) return pro.brandLime;
  return Theme.of(context).colorScheme.primary;
}

Color _scannerOnAccent(BuildContext context) {
  final Color accent = _scannerAccent(context);
  return accent.computeLuminance() > 0.5
      ? const Color(0xFF0A0B0D)
      : Colors.white;
}

Color _scannerSurfaceBg(BuildContext context) {
  final ProTokens? pro = context.maybePro;
  if (pro != null) return pro.isDark ? pro.bgBase : const Color(0xFF09090B);
  return const Color(0xFF0B0D10);
}

/// Returned when [OcrScannerPage] runs in `returnParsedOnly` mode (e.g. from
/// AddTransactionPage or AddStockTradeSheet) so callers can prefill forms directly.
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
  galleryCrop,
  processing,
  result,
}

/// Custom in-app camera scanner for bank transfer bills, shopping receipts,
/// AND Vietnam matched stock order screenshots.
///
/// Fixes included (v5.14):
/// 1. Gallery import reliability (`singleTop` launchMode in AndroidManifest +
///    `_pickingFromGallery` lifecycle guard + temp file materialization +
///    `retrieveLostData()` recovery).
/// 2. Single Flash button in top bar (duplicate bottom-right button removed and
///    replaced with frame reset).
/// 3. Interactive draggable & resizable [AdjustableScanFrame] with real
///    `dart:ui` image cropping for both camera captures and gallery screenshots.
class OcrScannerPage extends ConsumerStatefulWidget {
  final bool returnParsedOnly;
  final bool autoReturnOnResult;
  final ReceiptScanHint initialHint;
  final SharedPreferences? prefs;
  final ImageGenerationPreset preset;
  final String? initialGalleryPath;
  final Uint8List? initialGalleryBytes;
  final void Function(BuildContext context, ParsedStockOrder order)?
      onOpenStockOrderPrefill;

  const OcrScannerPage({
    super.key,
    this.returnParsedOnly = false,
    this.autoReturnOnResult = false,
    this.initialHint = ReceiptScanHint.auto,
    this.prefs,
    this.preset = ImageGenerationPreset.pixelsOrganic,
    this.initialGalleryPath,
    this.initialGalleryBytes,
    this.onOpenStockOrderPrefill,
  });

  static Future<OcrScanOutcome?> open(
    BuildContext context, {
    bool returnParsedOnly = false,
    bool autoReturnOnResult = false,
    ReceiptScanHint initialHint = ReceiptScanHint.auto,
    SharedPreferences? prefs,
    ImageGenerationPreset preset = ImageGenerationPreset.pixelsOrganic,
    String? initialGalleryPath,
    Uint8List? initialGalleryBytes,
    void Function(BuildContext context, ParsedStockOrder order)?
        onOpenStockOrderPrefill,
  }) {
    return Navigator.of(context).push<OcrScanOutcome>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => OcrScannerPage(
          returnParsedOnly: returnParsedOnly,
          autoReturnOnResult: autoReturnOnResult,
          initialHint: initialHint,
          prefs: prefs,
          preset: preset,
          initialGalleryPath: initialGalleryPath,
          initialGalleryBytes: initialGalleryBytes,
          onOpenStockOrderPrefill: onOpenStockOrderPrefill,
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

  // Interactive scan/crop frame in normalized [0..1] coordinates.
  Rect _cameraFrame = ScanFramePresets.billVertical;
  Rect _galleryCropFrame = ScanFramePresets.full;
  Size _viewfinderSize = Size.zero;
  Size _galleryPreviewSize = Size.zero;

  _ScannerStage _stage = _ScannerStage.viewfinder;
  ImageGenerationPhase _fxPhase = ImageGenerationPhase.photo;
  ReceiptScanHint _scanHint = ReceiptScanHint.auto;

  String? _galleryRawPath;
  Uint8List? _galleryRawBytes;
  Size? _galleryImageSize;

  String? _capturedPath;
  Uint8List? _capturedBytes;
  bool _isCapturing = false;
  bool _pickingFromGallery = false;
  bool _disposed = false;

  AiReceiptScanResult? _scanResult;
  OcrIngestionResult? _ingestionResult;
  bool _hasScanError = false;
  bool _autoConfirmed = false;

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
    if (_scanHint == ReceiptScanHint.stockTradeOrder) {
      _cameraFrame = ScanFramePresets.stockOrder;
    }
    WidgetsBinding.instance.addObserver(this);
    if (DemoModeManager.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        DemoTourController.instance
            .notifyEvent(DemoTourEvents.receiptScannerOpened);
      });
    } else if (widget.initialGalleryBytes != null &&
        widget.initialGalleryBytes!.isNotEmpty) {
      unawaited(
        _enterGalleryCropStage(
          widget.initialGalleryPath ?? '',
          widget.initialGalleryBytes!,
        ),
      );
    } else if ((widget.initialGalleryPath ?? '').isNotEmpty) {
      unawaited(_loadInitialGalleryPath(widget.initialGalleryPath!));
    } else if (_supportsCameraPlatform) {
      unawaited(_recoverLostPickerImageAndInitCamera());
    } else {
      _cameraError =
          'Thiết bị không hỗ trợ camera trực tiếp. Vui lòng chọn ảnh từ thư viện.';
    }
  }

  Future<void> _runDemoSampleScan(bool isVi) async {
    HapticService.instance.play(Haptic.select);
    setState(() {
      _stage = _ScannerStage.processing;
      _fxPhase = ImageGenerationPhase.generating;
      _hasScanError = false;
      _capturedPath = 'demo_sample_receipt.png';
    });
    await Future<void>.delayed(const Duration(milliseconds: 950));
    if (!mounted || _disposed) return;

    final sampleResult = AiReceiptScanResult(
      parsed: ParsedReceiptResult(
        merchantOrTitle: isVi ? 'Siêu thị Xanh' : 'Green Market',
        amountMinor: 145000,
        occurredAt: DateTime.now(),
        confidence: 0.96,
        needsManualReview: false,
        sanitizedSnippet: isVi
            ? 'Rau củ, sữa tươi · Tổng cộng: 145.000₫ (mô phỏng)'
            : 'Produce, fresh milk · Total: 145,000 VND (simulated)',
      ),
      documentKind: ReceiptDocumentKind.shoppingReceipt,
      direction: 'expense',
      usedAi: false,
      suggestedCategoryHint: isVi ? 'Đi chợ' : 'Groceries',
    );
    HapticService.instance.play(Haptic.success);
    setState(() {
      _scanResult = sampleResult;
      _fxPhase = ImageGenerationPhase.revealing;
    });
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted || _disposed) return;
    Navigator.of(context).pop(
      OcrScanOutcome(
        scanResult: sampleResult,
        imagePath: 'demo_sample_receipt.png',
      ),
    );
  }

  Future<void> _loadInitialGalleryPath(String rawPath) async {
    try {
      final bytes = await _readSafeBytes(rawPath);
      if (bytes != null && bytes.isNotEmpty && mounted && !_disposed) {
        final safePath =
            await _writeTempImage(bytes, ext: _safeExt(rawPath)) ?? rawPath;
        await _enterGalleryCropStage(safePath, bytes);
        return;
      }
    } catch (_) {}
    if (_supportsCameraPlatform && mounted && !_disposed) {
      await _initCamera();
    } else if (mounted && !_disposed) {
      setState(() {
        _cameraError = 'Không đọc được ảnh từ thư viện. Vui lòng chọn lại.';
      });
    }
  }

  Future<void> _recoverLostPickerImageAndInitCamera() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final lost = await ImagePicker().retrieveLostData();
        if (!lost.isEmpty && lost.file != null && mounted && !_disposed) {
          final bytes = await _readSafeBytes(lost.file!.path, xfile: lost.file);
          if (bytes != null && bytes.isNotEmpty) {
            await _enterGalleryCropStage(lost.file!.path, bytes);
            return;
          }
        }
      } catch (_) {}
    }
    await _initCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Do NOT tear down or race-reinit camera while system gallery picker is open.
    if (_pickingFromGallery) return;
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
    if (_pickingFromGallery || _stage != _ScannerStage.viewfinder) return;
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

      if (!mounted || _disposed || _stage != _ScannerStage.viewfinder) {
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
    } catch (_) {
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

  void _resetFramePreset() {
    HapticService.instance.play(Haptic.tap);
    setState(() {
      _cameraFrame = _scanHint == ReceiptScanHint.stockTradeOrder
          ? ScanFramePresets.stockOrder
          : ScanFramePresets.billVertical;
    });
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

      final rawBytes = await _readSafeBytes(file.path, xfile: file);
      Uint8List? finalBytes = rawBytes;
      String finalPath = file.path;

      // Apply exact interactive frame crop onto the captured camera photo.
      if (rawBytes != null &&
          rawBytes.isNotEmpty &&
          _viewfinderSize.width > 0 &&
          _viewfinderSize.height > 0) {
        final imgSize = await decodeImageSize(rawBytes);
        if (imgSize != null) {
          final viewportPx = Rect.fromLTWH(
            _cameraFrame.left * _viewfinderSize.width,
            _cameraFrame.top * _viewfinderSize.height,
            _cameraFrame.width * _viewfinderSize.width,
            _cameraFrame.height * _viewfinderSize.height,
          );
          final normCrop = mapViewportRectToCoverImageNormalized(
            viewportFrame: viewportPx,
            viewportSize: _viewfinderSize,
            imageSize: imgSize,
          );
          final cropped = await cropImageBytesNormalized(
            sourceBytes: rawBytes,
            normalizedRect: normCrop,
          );
          if (cropped != null && cropped.isNotEmpty) {
            finalBytes = cropped;
            finalPath = await _writeTempImage(cropped, ext: 'png') ?? file.path;
          }
        }
      }

      if (!mounted) return;
      await _startProcessingImage(finalPath, bytes: finalBytes);
    } catch (e) {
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
    if (_isCapturing || _pickingFromGallery) return;
    _isCapturing = true;
    _pickingFromGallery = true;
    try {
      // Release camera before spawning system gallery picker to avoid RAM pressure.
      await _disposeCameraSafely();
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 1800,
      );
      if (picked == null) {
        // User cancelled gallery picker — re-open camera cleanly.
        if (mounted && _stage == _ScannerStage.viewfinder && _supportsCameraPlatform) {
          _pickingFromGallery = false;
          unawaited(_initCamera());
        }
        return;
      }

      final bytes = await _readSafeBytes(picked.path, xfile: picked);
      if (bytes == null || bytes.isEmpty) {
        throw StateError('Empty image bytes from gallery');
      }
      // Materialize into a guaranteed readable temp path for ML Kit OCR.
      final safePath =
          await _writeTempImage(bytes, ext: _safeExt(picked.path)) ?? picked.path;

      if (!mounted) return;
      await _enterGalleryCropStage(safePath, bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể mở hoặc đọc ảnh từ thư viện ($e).'),
          ),
        );
        if (_stage == _ScannerStage.viewfinder && _supportsCameraPlatform) {
          _pickingFromGallery = false;
          unawaited(_initCamera());
        }
      }
    } finally {
      _pickingFromGallery = false;
      _isCapturing = false;
    }
  }

  Future<void> _enterGalleryCropStage(String path, Uint8List bytes) async {
    final sz = await decodeImageSize(bytes);
    if (!mounted) return;
    setState(() {
      _galleryRawPath = path;
      _galleryRawBytes = bytes;
      _galleryImageSize = sz;
      _galleryCropFrame = _scanHint == ReceiptScanHint.stockTradeOrder
          ? ScanFramePresets.stockOrder
          : ScanFramePresets.full;
      _stage = _ScannerStage.galleryCrop;
    });
  }

  Future<void> _confirmGalleryCrop({bool useFullImage = false}) async {
    final rawBytes = _galleryRawBytes;
    final rawPath = _galleryRawPath;
    if (rawBytes == null || rawPath == null) return;

    Uint8List finalBytes = rawBytes;
    String finalPath = rawPath;

    if (!useFullImage &&
        _galleryImageSize != null &&
        _galleryPreviewSize.width > 0 &&
        _galleryPreviewSize.height > 0) {
      final viewportPx = Rect.fromLTWH(
        _galleryCropFrame.left * _galleryPreviewSize.width,
        _galleryCropFrame.top * _galleryPreviewSize.height,
        _galleryCropFrame.width * _galleryPreviewSize.width,
        _galleryCropFrame.height * _galleryPreviewSize.height,
      );
      final normCrop = mapViewportRectToContainImageNormalized(
        viewportFrame: viewportPx,
        viewportSize: _galleryPreviewSize,
        imageSize: _galleryImageSize!,
      );
      final cropped = await cropImageBytesNormalized(
        sourceBytes: rawBytes,
        normalizedRect: normCrop,
      );
      if (cropped != null && cropped.isNotEmpty) {
        finalBytes = cropped;
        finalPath = await _writeTempImage(cropped, ext: 'png') ?? rawPath;
      }
    }
    if (!mounted) return;
    await _startProcessingImage(finalPath, bytes: finalBytes);
  }

  Future<Uint8List?> _readSafeBytes(String path, {XFile? xfile}) async {
    try {
      if (xfile != null) {
        final data = await xfile.readAsBytes();
        if (data.isNotEmpty) return data;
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

  Future<String?> _writeTempImage(Uint8List bytes, {String ext = 'png'}) async {
    if (kIsWeb) return null;
    try {
      final dir = await getTemporaryDirectory();
      final out = File(
        '${dir.path}/ezwallet_ocr_${DateTime.now().microsecondsSinceEpoch}.$ext',
      );
      await out.writeAsBytes(bytes, flush: true);
      return out.path;
    } catch (_) {
      return null;
    }
  }

  String _safeExt(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'jpg';
    if (lower.endsWith('.webp')) return 'webp';
    return 'png';
  }

  Future<void> _startProcessingImage(String path, {Uint8List? bytes}) async {
    setState(() {
      _capturedPath = path;
      _capturedBytes = bytes;
      _stage = _ScannerStage.processing;
      _fxPhase = ImageGenerationPhase.photo;
      _scanResult = null;
      _ingestionResult = null;
      _hasScanError = false;
      _autoConfirmed = false;
    });

    unawaited(_disposeCameraSafely());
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
      Set<String>? knownSymbols;
      if (db != null) {
        try {
          final rows = await db.select(db.stockSymbolsCache).get();
          if (rows.isNotEmpty) {
            knownSymbols = rows.map<String>((r) => r.symbol.toUpperCase()).toSet();
          }
        } catch (_) {}
      }

      // Matched stock orders shouldn't be silently shoved into shopping pending inbox.
      // When autoReturnOnResult is true, skip pending insertion and return directly
      // so the caller opens the editable confirmation popup immediately.
      final shouldUseDirectScan = widget.returnParsedOnly ||
          widget.autoReturnOnResult ||
          _scanHint == ReceiptScanHint.stockTradeOrder ||
          db == null;

      if (!shouldUseDirectScan) {
        final rawOcr = ocrProvider.supportsOfflineOcr
            ? await ocrProvider.recognizeImage(path)
            : ReceiptOcrRawResult(
                fullText: '',
                lines: const [],
                requiresManualEntry: false,
                imagePath: path,
              );
        final looksLikeStockOrder =
            VnStockOrderPostProcessor.looksLikeStockOrder(rawOcr.fullText);

        if (looksLikeStockOrder) {
          List<String> catNames = const [];
          List<String> walletNames = const [];
          try {
            final cats = await db.select(db.categories).get();
            final wallets = await db.select(db.wallets).get();
            catNames = cats.map<String>((c) => c.name).toList();
            walletNames = wallets.map<String>((w) => w.name).toList();
          } catch (_) {}
          final scanner = AiReceiptScanner.fromPrefs(_prefs);
          finalScan = await scanner.scan(
            imagePath: path,
            localOcrRaw: rawOcr,
            hint: _scanHint,
            categoryNames: catNames,
            walletNames: walletNames,
            knownStockSymbols: knownSymbols,
            preloadedImageBytes: bytes,
          );
        } else {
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
            _hasScanError = true;
            finalScan = _fallbackErrorScan('Không thể lưu kết quả quét.');
          }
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
            catNames = cats.map<String>((c) => c.name).toList();
            walletNames = wallets.map<String>((w) => w.name).toList();
          } catch (_) {}
        }
        final scanner = AiReceiptScanner.fromPrefs(_prefs);
        finalScan = await scanner.scan(
          imagePath: path,
          localOcrRaw: rawOcr,
          hint: _scanHint,
          categoryNames: catNames,
          walletNames: walletNames,
          knownStockSymbols: knownSymbols,
          preloadedImageBytes: bytes,
        );
      }

      final elapsed = DateTime.now().difference(minAnimStart);
      const minDuration = Duration(milliseconds: 1100);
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasScanError = true;
        _scanResult = _fallbackErrorScan('Không đọc được ảnh. Vui lòng thử lại.');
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
        merchantOrTitle: 'Chứng từ cần kiểm tra',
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
      _galleryRawPath = null;
      _galleryRawBytes = null;
      _scanResult = null;
      _ingestionResult = null;
      _hasScanError = false;
      _autoConfirmed = false;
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
    if (!widget.returnParsedOnly &&
        res.documentKind == ReceiptDocumentKind.stockTradeOrder &&
        res.stockOrder != null &&
        widget.onOpenStockOrderPrefill != null) {
      final order = res.stockOrder!;
      final nav = Navigator.of(context);
      final ctx = nav.context;
      nav.pop(
        OcrScanOutcome(
          scanResult: res,
          imagePath: path,
          ingestionResult: _ingestionResult,
        ),
      );
      widget.onOpenStockOrderPrefill!(ctx, order);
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
            : (_stage == _ScannerStage.galleryCrop
                ? _buildGalleryCropStage(context, isVi)
                : _buildProcessingAndReveal(context, isVi)),
      ),
    );
  }

  Widget _buildGalleryCropStage(BuildContext context, bool isVi) {
    final bytes = _galleryRawBytes;
    return Column(
      children: [
        // Top bar: clean single row (back | title | reset)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Row(
            children: [
              _CircleIconBtn(
                icon: Icons.arrow_back_rounded,
                tooltip: isVi ? 'Quay lại' : 'Back',
                onTap: _retake,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isVi ? 'Chọn vùng quét' : 'Crop area',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(
                  () => _galleryCropFrame = ScanFramePresets.full,
                ),
                child: Text(
                  isVi ? 'Đặt lại' : 'Reset',
                  style: TextStyle(color: _scannerAccent(context)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: bytes == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: LayoutBuilder(
                    builder: (_, box) {
                      _galleryPreviewSize = Size(box.maxWidth, box.maxHeight);
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(bytes, fit: BoxFit.contain),
                          AdjustableScanFrame(
                            normalizedRect: _galleryCropFrame,
                            accentColor: _scannerAccent(context),
                            onChanged: (next) =>
                                setState(() => _galleryCropFrame = next),
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHintSelectorRow(isVi, forGallery: true),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _confirmGalleryCrop(
                    useFullImage: _galleryCropFrame == ScanFramePresets.full,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _scannerAccent(context),
                    foregroundColor: _scannerOnAccent(context),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    _galleryCropFrame == ScanFramePresets.full
                        ? Icons.document_scanner_rounded
                        : Icons.crop_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _galleryCropFrame == ScanFramePresets.full
                        ? (isVi ? 'Quét ảnh này' : 'Scan image')
                        : (isVi ? 'Quét vùng đã chọn' : 'Scan selection'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHintSelectorRow(bool isVi, {bool forGallery = false}) {
    void selectMode(ReceiptScanHint hint) {
      setState(() {
        _scanHint = hint;
        final preset = hint == ReceiptScanHint.stockTradeOrder
            ? ScanFramePresets.stockOrder
            : (hint == ReceiptScanHint.auto
                ? (forGallery
                    ? ScanFramePresets.full
                    : ScanFramePresets.billVertical)
                : ScanFramePresets.billVertical);
        if (forGallery) {
          _galleryCropFrame = preset;
        } else {
          _cameraFrame = preset;
        }
      });
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withOpacity(0.14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HintPill(
              label: isVi ? 'Tự động' : 'Auto',
              selected: _scanHint == ReceiptScanHint.auto,
              onTap: () => selectMode(ReceiptScanHint.auto),
            ),
            const SizedBox(width: 4),
            _HintPill(
              label: isVi ? 'Bill' : 'Bill',
              selected: _scanHint == ReceiptScanHint.transferBill,
              onTap: () => selectMode(ReceiptScanHint.transferBill),
            ),
            const SizedBox(width: 4),
            _HintPill(
              label: isVi ? 'Hóa đơn' : 'Receipt',
              selected: _scanHint == ReceiptScanHint.shoppingReceipt,
              onTap: () => selectMode(ReceiptScanHint.shoppingReceipt),
            ),
            const SizedBox(width: 4),
            _HintPill(
              label: isVi ? 'Lệnh CK' : 'Order',
              selected: _scanHint == ReceiptScanHint.stockTradeOrder,
              onTap: () => selectMode(ReceiptScanHint.stockTradeOrder),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDemoSampleReceiptView(BuildContext context, bool isVi) {
    final accent = _scannerAccent(context);
    final onAccent = _scannerOnAccent(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 68, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: accent.withOpacity(0.7),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isVi ? 'Siêu thị Xanh' : 'Green Market',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isVi
                              ? 'Hóa đơn mẫu (mô phỏng)'
                              : 'Sample receipt (simulated)',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1, color: Color(0xFFCBD5E1)),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isVi ? 'Rau củ tươi' : 'Fresh produce',
                              style: const TextStyle(
                                color: Color(0xFF334155),
                                fontSize: 13.5,
                              ),
                            ),
                            const Text(
                              '95.000₫',
                              style: TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isVi ? 'Sữa tươi tiệt trùng' : 'Fresh milk',
                              style: const TextStyle(
                                color: Color(0xFF334155),
                                fontSize: 13.5,
                              ),
                            ),
                            const Text(
                              '50.000₫',
                              style: TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1, color: Color(0xFFCBD5E1)),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isVi ? 'Tổng cộng' : 'Total',
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              '145.000₫',
                              style: TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  DemoTourTarget(
                    id: DemoTourTargetIds.receiptDemoSampleBtn,
                    borderRadius: 16,
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _runDemoSampleScan(isVi),
                        child: Text(
                          isVi
                              ? 'Dùng hóa đơn mẫu'
                              : 'Use sample receipt',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 10,
          left: 14,
          child: _CircleIconBtn(
            icon: Icons.close_rounded,
            tooltip: isVi ? 'Đóng' : 'Close',
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }

  Widget _buildViewfinder(BuildContext context, bool isVi) {
    if (DemoModeManager.isActive) {
      return _buildDemoSampleReceiptView(context, isVi);
    }
    final ctrl = _cameraController;
    final hasLivePreview = ctrl != null && ctrl.value.isInitialized;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Live camera preview with pinch-to-zoom & tap-to-focus
        if (hasLivePreview)
          LayoutBuilder(
            builder: (ctx, box) {
              _viewfinderSize = Size(box.maxWidth, box.maxHeight);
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
                          label: Text(
                            isVi ? 'Chọn ảnh từ thư viện' : 'Pick from Gallery',
                          ),
                        ),
                        if (_supportsCameraPlatform) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _initCamera,
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: Colors.white70,
                            ),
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

        // Interactive draggable & resizable scan frame
        if (hasLivePreview)
          AdjustableScanFrame(
            normalizedRect: _cameraFrame,
            accentColor: _scannerAccent(context),
            safeBoundsPadding: const EdgeInsets.only(
              top: 60,
              bottom: 190,
              left: 8,
              right: 8,
            ),
            onChanged: (next) => setState(() => _cameraFrame = next),
          ),

        // Top bar: clean Close (left) & single Flash toggle (right)
        Positioned(
          top: 10,
          left: 14,
          right: 14,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _CircleIconBtn(
                icon: Icons.close_rounded,
                tooltip: isVi ? 'Đóng' : 'Close',
                onTap: () => Navigator.of(context).pop(),
              ),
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

        // Bottom control deck: single clean mode strip + zoom slider + Gallery | Shutter | Reset frame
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
                _buildHintSelectorRow(isVi, forGallery: false),
                const SizedBox(height: 10),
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
                const SizedBox(height: 10),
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
                    // Balanced right control: Reset / refit frame (no duplicate flash!)
                    _CircleIconBtn(
                      icon: Icons.crop_free_rounded,
                      size: 52,
                      tooltip: isVi ? 'Đặt lại khung' : 'Reset frame',
                      onTap: hasLivePreview ? _resetFramePreset : null,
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
    final isStockOrder =
        res?.documentKind == ReceiptDocumentKind.stockTradeOrder;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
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
                      ? (isStockOrder
                          ? (isVi ? 'Đã nhận diện lệnh khớp' : 'Stock Order Detected')
                          : (isVi ? 'Đã nhận diện giao dịch' : 'Transaction Detected'))
                      : (_fxPhase == ImageGenerationPhase.revealing
                          ? (isVi ? 'Đang hoàn tất...' : 'Finalizing...')
                          : (isVi ? 'Đang phân tích ảnh' : 'Analyzing image')),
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
          Expanded(
            child: ImageGenerationEffect(
              phase: _fxPhase,
              preset: widget.preset,
              imagePath: _capturedPath,
              imageBytes: _capturedBytes,
              borderRadius: BorderRadius.circular(24),
              onRevealComplete: () {
                if (!mounted) return;
                if (widget.autoReturnOnResult &&
                    res != null &&
                    !_hasScanError &&
                    !_autoConfirmed) {
                  _autoConfirmed = true;
                  _confirmAndClose();
                  return;
                }
                if (_stage != _ScannerStage.result) {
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
    final stockOrder = result.stockOrder;
    final isStockOrder =
        result.documentKind == ReceiptDocumentKind.stockTradeOrder &&
            stockOrder != null;
    final isIncome = result.direction == 'income';
    final isTransfer = result.documentKind == ReceiptDocumentKind.transferBill;
    final hasAmount = parsed.amountMinor != null && parsed.amountMinor! > 0;
    final ProTokens? pro = context.maybePro;
    final Color themeAccent = _scannerAccent(context);
    final accent = isStockOrder
        ? (stockOrder.side == 'sell'
            ? const Color(0xFFEF4444)
            : const Color(0xFF22C55E))
        : (isIncome
            ? (pro?.income ?? const Color(0xFF10B981))
            : (isTransfer ? themeAccent : (pro?.warning ?? const Color(0xFFF59E0B))));
    final dateFmt = DateFormat('dd/MM/yyyy • HH:mm')
        .format(isStockOrder ? stockOrder.occurredAt : parsed.occurredAt);
    final confPct = ((isStockOrder ? stockOrder.confidence : parsed.confidence) * 100)
        .round();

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
                  Row(
                    children: [
                      Flexible(
                        child: _InfoChip(
                          icon: isStockOrder
                              ? Icons.candlestick_chart_rounded
                              : (isTransfer
                                  ? Icons.account_balance_rounded
                                  : Icons.receipt_long_rounded),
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
                          color: result.usedAi ? themeAccent : Colors.white60,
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
                              isStockOrder
                                  ? (stockOrder.side == 'sell'
                                      ? (isVi ? 'LỆNH BÁN' : 'SELL ORDER')
                                      : (isVi ? 'LỆNH MUA' : 'BUY ORDER'))
                                  : (isIncome
                                      ? (isVi ? 'TIỀN VÀO' : 'INCOME')
                                      : (isVi ? 'CHI TIÊU' : 'EXPENSE')),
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
                                isStockOrder
                                    ? '${stockOrder.symbol ?? '?'} · ${stockOrder.quantity ?? '?'} cp'
                                    : (hasAmount
                                        ? VndAmountMapper.formatVnd(
                                            parsed.amountMinor!,
                                            showSign: true,
                                            isIncome: isIncome,
                                          )
                                        : (isVi ? 'Chưa rõ số tiền' : 'No amount')),
                                style: TextStyle(
                                  color: (isStockOrder || hasAmount)
                                      ? Colors.white
                                      : const Color(0xFFFBBF24),
                                  fontSize: 28,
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
                  if (isStockOrder) ...[
                    _DetailRow(
                      icon: Icons.attach_money_rounded,
                      label: isVi ? 'Giá khớp / cổ phiếu' : 'Matched price',
                      value: stockOrder.priceVnd != null
                          ? VndAmountMapper.formatVnd(stockOrder.priceVnd!)
                          : (isVi ? 'Cần nhập lại' : 'Needs input'),
                    ),
                    const SizedBox(height: 12),
                    if (stockOrder.grossAmountVnd != null) ...[
                      _DetailRow(
                        icon: Icons.summarize_rounded,
                        label: isVi ? 'Tổng giá trị khớp' : 'Gross value',
                        value: VndAmountMapper.formatVnd(stockOrder.grossAmountVnd!),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (stockOrder.feeVnd != null || stockOrder.taxVnd != null) ...[
                      _DetailRow(
                        icon: Icons.percent_rounded,
                        label: isVi ? 'Phí / Thuế' : 'Fee / Tax',
                        value:
                            '${stockOrder.feeVnd != null ? 'Phí ${VndAmountMapper.formatVnd(stockOrder.feeVnd!)}' : ''}'
                            '${stockOrder.feeVnd != null && stockOrder.taxVnd != null ? ' · ' : ''}'
                            '${stockOrder.taxVnd != null ? 'Thuế ${VndAmountMapper.formatVnd(stockOrder.taxVnd!)}' : ''}',
                      ),
                      const SizedBox(height: 12),
                    ],
                    if ((stockOrder.brokerBrandId ?? '').isNotEmpty) ...[
                      _DetailRow(
                        icon: Icons.business_rounded,
                        label: isVi ? 'Công ty chứng khoán' : 'Broker',
                        value: stockOrder.brokerBrandId!.toUpperCase(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _DetailRow(
                      icon: Icons.schedule_rounded,
                      label: isVi ? 'Thời gian khớp' : 'Executed at',
                      value: dateFmt,
                    ),
                  ] else ...[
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
                  ],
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
                      isStockOrder
                          ? (isVi ? 'Điền vào sổ lệnh' : 'Fill stock order')
                          : (returnParsedOnly
                              ? (isVi ? 'Điền vào giao dịch' : 'Fill transaction')
                              : (isVi ? 'Đã đưa vào chờ duyệt' : 'Done & review')),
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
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
            fontSize: 11.5,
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
