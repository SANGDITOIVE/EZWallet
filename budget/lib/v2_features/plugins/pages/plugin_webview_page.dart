import 'dart:async';
import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_host_channel.dart';
import 'package:budget/v2_features/plugins/services/plugin_js_bridge.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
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

    final bridge = PluginJsBridge(
      pluginId: _plugin.pluginId,
      version: _plugin.activeVersion,
      permissions: _manifest.permissions,
      db: database,
      networkProxy: networkProxy,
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

  Future<void> _reloadPlugin() async {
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
        return 'Lưu dữ liệu riêng trong vùng cô lập của plugin';
      case 'theme.read':
        return 'Đồng bộ giao diện sáng/tối và màu Pro của ứng dụng';
      case 'network.public':
        return 'Gọi dữ liệu công khai qua cổng kiểm soát tên miền của app';
      default:
        return perm;
    }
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
                            ? 'Trực tuyến qua cổng kiểm soát tên miền'
                            : 'Hoàn toàn offline (không truy cập mạng)',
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
            tooltip: 'Tùy chọn plugin',
            color: t.bgElevated2,
            icon: Icon(Icons.more_vert_rounded, color: t.textPrimary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: t.borderSubtle),
            ),
            onSelected: (value) {
              if (value == 'reload') {
                _reloadPlugin();
              } else if (value == 'info') {
                _showInfoSheet(t);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'reload',
                child: Row(
                  children: [
                    Icon(Icons.refresh_rounded, size: 18, color: t.textPrimary),
                    const SizedBox(width: 10),
                    Text('Tải lại', style: TextStyle(color: t.textPrimary)),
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
