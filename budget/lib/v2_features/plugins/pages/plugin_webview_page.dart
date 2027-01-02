import 'dart:async';
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_core/ai/ai_receipt_scanner.dart';
import 'package:budget/v2_features/cashflow/device_calendar_bridge.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_ai_bridge_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_host_channel.dart';
import 'package:budget/v2_features/plugins/services/plugin_js_bridge.dart';
import 'package:budget/v2_features/plugins/services/plugin_ledger_read_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';
import 'package:budget/v2_features/plugins/services/plugin_proposal_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_proposal_sheets.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PluginWebViewPage extends StatefulWidget {
  final InstalledPlugin plugin;

  const PluginWebViewPage({
    super.key,
    required this.plugin,
  });

  @override
  State<PluginWebViewPage> createState() => _PluginWebViewPageState();
}

class _PluginWebViewPageState extends State<PluginWebViewPage> {
  static const Duration _startupTimeout = Duration(seconds: 8);

  late final PluginManager _manager;
  late final PluginManifest _manifest;
  late InstalledPlugin _plugin;
  PluginAiBridgeService? _aiBridgeService;
  MethodChannel? _bridgeChannel;
  Timer? _startupTimer;

  bool _readyReceived = false;
  String? _errorCode;
  String? _errorMessage;
  bool _rolledBack = false;
  int _viewGeneration = 0;

  @override
  void initState() {
    super.initState();
    _manager = PluginManager(database);
    _plugin = widget.plugin;
    _manifest = PluginManifest.fromJsonString(_plugin.manifestJson);
    _startTimeoutIfUnverified();
  }

  void _startTimeoutIfUnverified() {
    _startupTimer?.cancel();
    if (!_plugin.activeVerified) {
      _startupTimer = Timer(_startupTimeout, () {
        if (!mounted || _readyReceived || _errorCode != null) return;
        _handleStartupFailure(
          'STARTUP_TIMEOUT',
          'Plugin không phản hồi tín hiệu sẵn sàng trong ${_startupTimeout.inSeconds} giây.',
        );
      });
    }
  }

  Future<void> _handleStartupFailure(String code, String message) async {
    bool didRollback = false;
    if (!_plugin.activeVerified &&
        _plugin.previousVersion != null &&
        _plugin.previousVersion!.isNotEmpty) {
      try {
        final report = await _manager.reconcile(rollbackUnverified: true);
        didRollback = report.rolledBackPlugins > 0;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _errorCode = code;
      _errorMessage = didRollback
          ? '$message\n\nĐã tự động quay về phiên bản cũ ${_plugin.previousVersion} để đảm bảo ổn định.'
          : message;
      _rolledBack = didRollback;
    });
  }

  void _onPlatformViewCreated(int viewId) {
    final channel =
        MethodChannel('com.sangditoive.ezwallet/plugin_bridge_$viewId');
    _bridgeChannel = channel;

    final PluginNetworkProxy? networkProxy = _manifest.hasNetworkAccess
        ? PluginNetworkProxy(allowedDomains: _manifest.networkDomains)
        : null;

    final ledgerReadService = _manifest.hasLedgerReadAccess
        ? PluginLedgerReadService(database)
        : null;

    final proposalService = _manifest.hasLedgerDraftAccess
        ? PluginProposalService(database)
        : null;

    final aiBridgeService = _manifest.hasAiAccess
        ? (_aiBridgeService ??= PluginAiBridgeService(
            prefs: sharedPreferences,
            consentRequester: ({
              required String providerLabel,
              required String purpose,
            }) {
              return showPluginAiConsentSheet(
                context,
                pluginName: _plugin.name,
                providerLabel: providerLabel,
                purpose: purpose,
              );
            },
          ))
        : null;

    final bridge = PluginJsBridge(
      pluginId: _plugin.pluginId,
      pluginName: _plugin.name,
      version: _plugin.activeVersion,
      isOfficialSigned: _plugin.isOfficialSigned,
      permissions: _manifest.permissions,
      db: database,
      networkProxy: networkProxy,
      ledgerReadService: ledgerReadService,
      proposalService: proposalService,
      aiBridgeService: aiBridgeService,
      receiptOcrScanner: _manifest.hasOcrReceiptAccess
          ? _scanReceiptItemsForPlugin
          : null,
      onHaptic: _playPluginHaptic,
      onAddCalendarEvent: (ev) => DeviceCalendarBridge.openInsertEventFromMap(ev),
      singleProposalConfirmer: (proposal) async {
        final wallets = await database.getAllWallets();
        final categories = await database.getAllCategories();
        if (!mounted) return null;
        final confirmed = await showPluginSingleProposalSheet(
          context,
          pluginName: _plugin.name,
          proposal: proposal,
          wallets: wallets,
          categories: categories,
        );
        if (confirmed != null) {
          HapticService.instance.play(Haptic.success);
        } else {
          HapticService.instance.play(Haptic.tap);
        }
        return confirmed;
      },
      batchProposalConfirmer: (items, dupCount) async {
        if (!mounted) return false;
        final ok = await showPluginBatchProposalSheet(
          context,
          pluginName: _plugin.name,
          proposals: items,
          duplicateCount: dupCount,
        );
        if (ok) {
          HapticService.instance.play(Haptic.success);
        } else {
          HapticService.instance.play(Haptic.tap);
        }
        return ok;
      },
      onBatchQueued: (insertedCount) {
        if (!mounted) return;
        final t = PluginThemeBridge.fromContext(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã gửi $insertedCount giao dịch vào Inbox chờ duyệt.',
              style: TextStyle(color: t.textPrimary),
            ),
            backgroundColor: t.bgElevated2,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: t.borderSubtle),
            ),
            action: SnackBarAction(
              label: 'plugins.open_inbox_now'.tr(),
              textColor: t.income,
              onPressed: () {
                if (!mounted) return;
                Navigator.of(context).push(
                  ProPageRoute<void>(
                    builder: (_) => Scaffold(
                      backgroundColor: t.bgBase,
                      appBar: AppBar(
                        backgroundColor: t.bgBase,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        iconTheme: IconThemeData(color: t.textPrimary),
                        title: Text(
                          'Duyệt giao dịch',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      body: const InboxSwipePage(showTitle: false),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
      themeContextProvider: () =>
          PluginThemeBridge.fromContext(context).toContextMap(),
      onReady: () async {
        _readyReceived = true;
        _startupTimer?.cancel();
        if (!_plugin.activeVerified) {
          await _manager.markLaunchVerified(_plugin.pluginId);
          final refreshed = await database.getInstalledPlugin(_plugin.pluginId);
          if (mounted && refreshed != null) {
            setState(() => _plugin = refreshed);
          }
        }
      },
    );

    channel.setMethodCallHandler((MethodCall call) async {
      switch (call.method) {
        case 'onBridgeMessage':
          final args = call.arguments as Map<Object?, Object?>?;
          final payload = (args?['payload'] as String?) ?? '';
          final reply = await bridge.handleRawMessage(payload);
          await channel.invokeMethod<bool>(
            'replyToPlugin',
            {'payload': reply},
          );
          return null;

        case 'onSandboxError':
          final args = call.arguments as Map<Object?, Object?>?;
          final code = (args?['code'] as String?) ?? 'SANDBOX_ERROR';
          final message = (args?['message'] as String?) ??
              'Không thể khởi chạy vùng cô lập plugin.';
          _startupTimer?.cancel();
          if (code == 'UNSUPPORTED_WEBVIEW') {
            if (mounted) {
              setState(() {
                _errorCode = code;
                _errorMessage = message;
              });
            }
          } else {
            await _handleStartupFailure(code, message);
          }
          return null;

        case 'onSecurityEvent':
        case 'onHostInfo':
          return null;
      }
      return null;
    });

    unawaited(channel.invokeMethod<bool>('start'));
  }

  void _playPluginHaptic(String type) {
    final Haptic haptic = switch (type) {
      'select' => Haptic.select,
      'toggle' => Haptic.toggle,
      'press' => Haptic.press,
      'success' => Haptic.success,
      'warning' => Haptic.warning,
      'error' => Haptic.error,
      'drag' => Haptic.drag,
      'snap' => Haptic.snap,
      _ => Haptic.tap,
    };
    HapticService.instance.play(haptic);
  }

  Future<void> _reloadPlugin() async {
    HapticService.instance.play(Haptic.tap);
    _startupTimer?.cancel();
    _readyReceived = false;
    setState(() {
      _errorCode = null;
      _errorMessage = null;
      _viewGeneration++;
    });
    _startTimeoutIfUnverified();
  }

  String _permissionLabel(String perm) {
    switch (perm) {
      case 'storage.own':
        return 'Lưu ghi chú và thiết lập riêng trên máy';
      case 'theme.read':
        return 'Theo màu sáng/tối của EZWallet';
      case 'network.public':
        return 'Cập nhật dữ liệu giá công khai qua mạng';
      case 'ledger.summary.read':
        return 'Xem tổng thu chi, ví, ngân sách và mục tiêu (không sửa)';
      case 'ledger.transactions.read':
        return 'Xem lịch sử giao dịch để thống kê (không sửa hoặc xóa)';
      case 'ledger.draft.create':
        return 'Gợi ý tạo giao dịch (chỉ lưu khi bạn đồng ý)';
      case 'ai.invoke':
        return 'Dùng AI từ khóa bạn đã cài (không xem được khóa)';
      case 'ocr.receipt.read':
        return 'Mở máy quét hóa đơn để tách món chia tiền';
      default:
        return perm;
    }
  }

  Future<Map<String, dynamic>?> _scanReceiptItemsForPlugin() async {
    if (!mounted) return null;
    final outcome = await OcrScannerPage.open(
      context,
      returnParsedOnly: true,
      autoReturnOnResult: true,
      initialHint: ReceiptScanHint.shoppingReceipt,
      prefs: sharedPreferences,
    );
    if (outcome == null) return null;
    final scan = outcome.scanResult;
    final rawText = (scan.rawOcrText ?? '').trim();
    final extracted = _extractReceiptLineItems(rawText);
    final items = extracted.items.isNotEmpty
        ? extracted.items
        : <Map<String, dynamic>>[
            if ((scan.parsed.amountMinor ?? 0) > 0)
              {
                'name': scan.parsed.merchantOrTitle.trim().isNotEmpty
                    ? scan.parsed.merchantOrTitle.trim()
                    : 'Hóa đơn',
                'qty': 1,
                'price': scan.parsed.amountMinor!,
              },
          ];
    return {
      'merchant': scan.parsed.merchantOrTitle,
      'total': scan.parsed.amountMinor ?? 0,
      'tax': extracted.tax,
      'tip': extracted.tip,
      'shipping': extracted.shipping,
      'items': items,
    };
  }

  static ({
    List<Map<String, dynamic>> items,
    int tax,
    int tip,
    int shipping,
  }) _extractReceiptLineItems(String rawText) {
    final items = <Map<String, dynamic>>[];
    int tax = 0;
    int tip = 0;
    int shipping = 0;
    if (rawText.isEmpty) {
      return (items: items, tax: tax, tip: tip, shipping: shipping);
    }

    final lines = rawText.split(RegExp(r'\r?\n'));
    final trailingAmount = RegExp(r'^(.*?)\s+(\d{1,3}(?:[.,]\d{3})+|\d{4,7})\s*(?:đ|d|vnd)?$', caseSensitive: false);
    final qtyPrefix = RegExp(r'^(\d+)\s*[xX*]\s*(.+)$');
    final skipWords = RegExp(r'\b(tổng|tong|total|subtotal|tạm tính|tam tinh|tiền mặt|tien mat|tiền thừa|tien thua|change|paid|thanh toán|thanh toan|giảm|giam|discount)\b', caseSensitive: false);

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.length < 4) continue;
      final m = trailingAmount.firstMatch(line);
      if (m == null) continue;
      final label = (m.group(1) ?? '').trim();
      final digits = (m.group(2) ?? '').replaceAll(RegExp(r'[.,]'), '');
      final val = int.tryParse(digits) ?? 0;
      if (label.isEmpty || val < 1000 || val > 50000000) continue;

      final lower = label.toLowerCase();
      if (lower.contains('vat') || lower.contains('thuế') || lower.contains('tax')) {
        tax += val;
        continue;
      }
      if (lower.contains('tip') || lower.contains('phí phục vụ') || lower.contains('service')) {
        tip += val;
        continue;
      }
      if (lower.contains('ship') || lower.contains('giao hàng') || lower.contains('delivery') || lower.contains('phí giao')) {
        shipping += val;
        continue;
      }
      if (skipWords.hasMatch(lower)) continue;

      int qty = 1;
      String name = label;
      final qm = qtyPrefix.firstMatch(label);
      if (qm != null) {
        qty = (int.tryParse(qm.group(1)!) ?? 1).clamp(1, 50);
        name = (qm.group(2) ?? label).trim();
      }
      items.add({
        'name': name.length > 60 ? name.substring(0, 60) : name,
        'qty': qty,
        'price': val,
      });
      if (items.length >= 40) break;
    }
    return (items: items, tax: tax, tip: tip, shipping: shipping);
  }

  Future<void> _showGuideSheet(PluginThemeSnapshot t) async {
    await showPluginUsageGuideSheet(
      context,
      pluginId: _plugin.pluginId,
      pluginName: _plugin.name,
      description: _manifest.description,
    );
  }

  Future<void> _showInfoSheet(PluginThemeSnapshot t) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _plugin.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_manifest.author.isNotEmpty ? _manifest.author : 'EZWallet'} · v${_plugin.activeVersion}',
                  style: TextStyle(
                    fontSize: 13,
                    color: t.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _plugin.isOfficialSigned ? t.incomeSoft : t.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _plugin.isOfficialSigned
                        ? 'Đã ký chính thức EZWallet'
                        : 'Gói cài cục bộ / chưa ký chính thức',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _plugin.isOfficialSigned ? t.income : t.warning,
                    ),
                  ),
                ),
                if (_manifest.combinesNetworkAndLedgerRead) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.expenseSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: t.expense.withOpacity(0.5)),
                    ),
                    child: Text(
                      'Cảnh báo: Plugin này vừa đọc dữ liệu sổ tài chính vừa có quyền truy cập tên miền công khai đã khai báo.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: t.expense,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trạng thái kết nối',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: t.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _manifest.hasNetworkAccess
                            ? 'Có cập nhật dữ liệu từ mạng'
                            : 'Chạy ngoại tuyến trên máy',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _manifest.hasNetworkAccess
                              ? t.income
                              : t.textPrimary,
                        ),
                      ),
                      if (_manifest.networkDomains.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Tên miền được phép',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: t.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ..._manifest.networkDomains.map(
                          (d) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              d,
                              style: TextStyle(
                                fontSize: 13,
                                color: t.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'QUYỀN ĐÃ CẤP',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: t.textTertiary,
                  ),
                ),
                const SizedBox(height: 6),
                ..._manifest.permissions.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: t.textTertiary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _permissionLabel(p),
                            style: TextStyle(
                              fontSize: 13,
                              color: t.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_manifest.hasAiAccess &&
                    (_aiBridgeService?.isSessionApproved ?? false)) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.expense,
                        side: BorderSide(color: t.expense.withOpacity(0.45)),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        _aiBridgeService?.revokeSessionApproval();
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Đã thu hồi quyền AI trong phiên của "${_plugin.name}".',
                              style: TextStyle(color: t.textPrimary),
                            ),
                            backgroundColor: t.bgElevated2,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      child: const Text(
                        'Thu hồi quyền AI trong phiên',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Mã định danh: ${_plugin.pluginId}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: t.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _startupTimer?.cancel();
    _bridgeChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = PluginThemeBridge.fromContext(context);
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: t.isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: t.bgBase,
      systemNavigationBarIconBrightness:
          t.isDark ? Brightness.light : Brightness.dark,
    );

    if (!PluginHostChannel.isSupportedPlatform) {
      return Scaffold(
        backgroundColor: t.bgBase,
        appBar: AppBar(
          backgroundColor: t.bgBase,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle: overlayStyle,
          iconTheme: IconThemeData(color: t.textPrimary),
          title: Text(
            _plugin.name,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Hệ thống Plugin hiện chỉ hỗ trợ trên Android.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textSecondary, fontSize: 14),
            ),
          ),
        ),
      );
    }

    final String themeCss = t.buildInjectedCss();
    final String themeFingerprint =
        '${t.isPro}_${t.proStyle}_${t.isDark}_${t.bgColorArgb}';

    return Scaffold(
      backgroundColor: t.bgBase,
      appBar: AppBar(
        backgroundColor: t.bgBase,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: overlayStyle,
        iconTheme: IconThemeData(color: t.textPrimary),
        titleSpacing: 0,
        title: Text(
          _plugin.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'plugins.webview_options'.tr(),
            color: t.bgElevated2,
            icon: Icon(Icons.more_vert_rounded, color: t.textPrimary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: t.borderSubtle),
            ),
            onSelected: (value) {
              HapticService.instance.play(Haptic.select);
              if (value == 'guide') {
                _showGuideSheet(t);
              } else if (value == 'reload') {
                _reloadPlugin();
              } else if (value == 'info') {
                _showInfoSheet(t);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'guide',
                child: Row(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 18,
                      color: t.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Hướng dẫn sử dụng',
                      style: TextStyle(color: t.textPrimary),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'reload',
                child: Row(
                  children: [
                    Icon(Icons.refresh_rounded, size: 18, color: t.textPrimary),
                    const SizedBox(width: 10),
                    Text('plugins.reload'.tr(), style: TextStyle(color: t.textPrimary)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'info',
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: t.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Thông tin & Quyền',
                      style: TextStyle(color: t.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _errorCode != null
          ? _buildErrorView(context, t)
          : ColoredBox(
              color: t.bgBase,
              child: AndroidView(
                key: ValueKey(
                  'plugin_wv_${_plugin.pluginId}_${_plugin.activeVersion}_${_viewGeneration}_$themeFingerprint',
                ),
                viewType: 'com.sangditoive.ezwallet/plugin_sandbox_webview',
                onPlatformViewCreated: _onPlatformViewCreated,
                creationParams: <String, dynamic>{
                  'pluginId': _plugin.pluginId,
                  'version': _plugin.activeVersion,
                  'entryPath': _manifest.entry,
                  'bgColorArgb': t.bgColorArgb,
                  'themeCss': themeCss,
                },
                creationParamsCodec: const StandardMessageCodec(),
              ),
            ),
    );
  }

  Widget _buildErrorView(BuildContext context, PluginThemeSnapshot t) {
    final bool isUnsupportedWebView = _errorCode == 'UNSUPPORTED_WEBVIEW';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: t.expenseSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isUnsupportedWebView
                      ? Icons.shield_outlined
                      : Icons.error_outline_rounded,
                  size: 24,
                  color: t.expense,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isUnsupportedWebView
                    ? 'Không thể mở Plugin'
                    : 'Plugin gặp sự cố khi mở',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage ?? '',
                style: TextStyle(
                  fontSize: 13.5,
                  color: t.textSecondary,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              if (_errorCode != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Mã: $_errorCode',
                  style: TextStyle(fontSize: 11.5, color: t.textTertiary),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.pillBg,
                    foregroundColor: t.pillFg,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(_rolledBack);
                  },
                  child: Text(
                    _rolledBack ? 'Quay lại danh sách' : 'Đóng',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Keep jsonEncode referenced if needed by callers inspecting bridge schema.
String encodePluginError(String code, String message) =>
    jsonEncode({'ok': false, 'error': {'code': code, 'message': message}});
