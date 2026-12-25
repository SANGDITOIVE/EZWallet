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
      themeContextProvider: () {
        final brightness = Theme.of(context).brightness;
        return {
          'isDark': brightness == Brightness.dark,
          'themeMode': brightness == Brightness.dark ? 'dark' : 'light',
        };
      },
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

  @override
  void dispose() {
    _startupTimer?.cancel();
    _bridgeChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!PluginHostChannel.isSupportedPlatform) {
      return Scaffold(
        appBar: AppBar(title: Text(_plugin.name)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Hệ thống Plugin hiện chỉ hỗ trợ trên Android.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _plugin.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              _manifest.hasNetworkAccess
                  ? 'v${_plugin.activeVersion} · Trực tuyến (${_manifest.networkDomains.length} tên miền)'
                  : 'v${_plugin.activeVersion} · Offline',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface.withOpacity(0.65),
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _reloadPlugin,
          ),
        ],
      ),
      body: _errorCode != null
          ? _buildErrorView(context)
          : AndroidView(
              key: ValueKey('plugin_wv_${_plugin.pluginId}_${_plugin.activeVersion}_$_viewGeneration'),
              viewType: 'com.sangditoive.ezwallet/plugin_sandbox_webview',
              onPlatformViewCreated: _onPlatformViewCreated,
              creationParams: <String, dynamic>{
                'pluginId': _plugin.pluginId,
                'version': _plugin.activeVersion,
                'entryPath': _manifest.entry,
              },
              creationParamsCodec: const StandardMessageCodec(),
            ),
    );
  }

  Widget _buildErrorView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bool isUnsupportedWebView = _errorCode == 'UNSUPPORTED_WEBVIEW';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isUnsupportedWebView
                  ? Icons.security_rounded
                  : Icons.error_outline_rounded,
              size: 52,
              color: scheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              isUnsupportedWebView
                  ? 'Không thể mở Plugin ($_errorCode)'
                  : 'Plugin gặp sự cố khi mở ($_errorCode)',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? '',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface.withOpacity(0.75),
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                if (_rolledBack) {
                  Navigator.of(context).pop(true);
                } else {
                  Navigator.of(context).pop(false);
                }
              },
              icon: const Icon(Icons.arrow_back_rounded),
              label: Text(_rolledBack ? 'Quay lại danh sách' : 'Đóng'),
            ),
          ],
        ),
      ),
    );
  }
}

// Keep jsonEncode referenced if needed by callers inspecting bridge schema.
String encodePluginError(String code, String message) =>
    jsonEncode({'ok': false, 'error': {'code': code, 'message': message}});
