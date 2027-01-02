import 'dart:convert';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/auth/auth_service.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_context_export_service.dart';
import 'package:budget/v2_features/mcp/mcp_settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum McpConnectMode { remote, local }

enum McpRemoteClient {
  gemini('Gemini'),
  claude('Claude'),
  chatgpt('ChatGPT'),
  desktopRemote('Cursor / Antigravity');

  const McpRemoteClient(this.label);
  final String label;
}

enum McpClientTarget {
  claude('Claude', 'claude_desktop_config.json'),
  cursor('Cursor', '.cursor/mcp.json'),
  antigravity('Antigravity', 'mcp_config.json'),
  geminiCli('Gemini CLI', '~/.gemini/settings.json');

  const McpClientTarget(this.label, this.configFileHint);
  final String label;
  final String configFileHint;
}

/// Pure helper producing ready-to-paste MCP server configuration JSON.
class McpConfigBuilder {
  const McpConfigBuilder._();

  static const String authCommand = 'npm run auth';
  static const String httpServerCommand = 'npm run start:http';
  static const String defaultServerEntry =
      'path/to/EZWallet/mcp_server/dist/src/index.js';

  static String buildRemoteConfigJson(String remoteUrl) {
    final Map<String, dynamic> root = <String, dynamic>{
      'mcpServers': <String, dynamic>{
        'ezwallet': <String, dynamic>{'url': remoteUrl},
      },
    };
    return const JsonEncoder.withIndent('  ').convert(root);
  }

  static String buildConfigJson(
    McpClientTarget target, {
    String serverEntryPath = defaultServerEntry,
  }) {
    final Map<String, dynamic> serverDef = <String, dynamic>{
      'command': 'node',
      'args': <String>[serverEntryPath],
    };
    final Map<String, dynamic> root = switch (target) {
      McpClientTarget.claude => <String, dynamic>{
          'mcpServers': <String, dynamic>{'ezwallet': serverDef},
        },
      McpClientTarget.cursor => <String, dynamic>{
          'mcpServers': <String, dynamic>{'ezwallet': serverDef},
        },
      McpClientTarget.antigravity => <String, dynamic>{
          'mcpServers': <String, dynamic>{'ezwallet': serverDef},
        },
      McpClientTarget.geminiCli => <String, dynamic>{
          'mcpServers': <String, dynamic>{'ezwallet': serverDef},
        },
    };
    return const JsonEncoder.withIndent('  ').convert(root);
  }
}

enum _RemoteHealthState { idle, checking, ready, oauthPending, unreachable }

/// Minimalist dedicated settings page for connecting external AI clients via MCP.
class McpConnectPage extends ConsumerStatefulWidget {
  const McpConnectPage({super.key});

  @override
  ConsumerState<McpConnectPage> createState() => _McpConnectPageState();
}

class _McpConnectPageState extends ConsumerState<McpConnectPage> {
  McpConnectMode _mode = McpConnectMode.remote;
  McpRemoteClient _remoteClient = McpRemoteClient.gemini;
  McpClientTarget _target = McpClientTarget.claude;

  String _remoteUrl = kDefaultRemoteMcpUrl;
  bool _isCustomUrl = false;
  _RemoteHealthState _healthState = _RemoteHealthState.idle;
  int? _healthToolsCount;

  @override
  void initState() {
    super.initState();
    _loadSavedRemoteUrl();
  }

  Future<void> _loadSavedRemoteUrl() async {
    final repo = McpSettingsRepository(database);
    final custom = await repo.getCustomRemoteUrl();
    if (!mounted) return;
    setState(() {
      _remoteUrl = custom ?? kDefaultRemoteMcpUrl;
      _isCustomUrl = custom != null;
    });
  }

  Future<void> _copy(String text, String toast) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticService.instance.play(Haptic.success);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(toast),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  Future<void> _share(String text, String subject) async {
    HapticService.instance.play(Haptic.tap);
    await Share.share(text, subject: subject);
  }

  Future<void> _checkRemoteHealth() async {
    final healthUrl = deriveHealthUrl(_remoteUrl);
    if (healthUrl.isEmpty) return;
    HapticService.instance.play(Haptic.tap);
    setState(() {
      _healthState = _RemoteHealthState.checking;
      _healthToolsCount = null;
    });
    try {
      final res = await http
          .get(Uri.parse(healthUrl))
          .timeout(const Duration(seconds: 6));
      if (!mounted) return;
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final ok = decoded['ok'] == true;
        final oauthReady = decoded['oauthConfigured'] == true;
        final tools = (decoded['tools'] as num?)?.toInt();
        if (ok) {
          HapticService.instance.play(
            oauthReady ? Haptic.success : Haptic.select,
          );
          setState(() {
            _healthState = oauthReady
                ? _RemoteHealthState.ready
                : _RemoteHealthState.oauthPending;
            _healthToolsCount = tools;
          });
          return;
        }
      }
      HapticService.instance.play(Haptic.error);
      setState(() => _healthState = _RemoteHealthState.unreachable);
    } catch (_) {
      if (!mounted) return;
      HapticService.instance.play(Haptic.error);
      setState(() => _healthState = _RemoteHealthState.unreachable);
    }
  }

  Future<void> _openConnectFallback() async {
    final connectUrl = deriveConnectUrl(_remoteUrl);
    if (connectUrl.isEmpty) return;
    HapticService.instance.play(Haptic.tap);
    final uri = Uri.parse(connectUrl);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      await _copy(connectUrl, connectUrl);
    }
  }

  Future<void> _editRemoteUrlDialog(bool isVi) async {
    HapticService.instance.play(Haptic.tap);
    final controller = TextEditingController(
      text: _isCustomUrl ? _remoteUrl : '',
    );
    final String? result = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        final t = SettingsVisualTokens.of(dialogCtx);
        return AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            isVi ? 'URL Remote MCP' : 'Remote MCP URL',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: kDefaultRemoteMcpUrl,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isVi
                    ? 'Để trống để dùng server mặc định của EZWallet.'
                    : 'Leave blank to use default EZWallet server.',
                style: TextStyle(fontSize: 12, color: t.textSecondary),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(''),
              child: Text(isVi ? 'Mặc định' : 'Reset'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(isVi ? 'Hủy' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(controller.text),
              child: Text(isVi ? 'Lưu' : 'Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null) return;

    final repo = McpSettingsRepository(database);
    final rawTrimmed = result.trim();
    if (rawTrimmed.isNotEmpty && normalizeRemoteMcpUrl(rawTrimmed).isEmpty) {
      HapticService.instance.play(Haptic.error);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isVi ? 'URL không hợp lệ' : 'Invalid URL'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final saved = await repo.setCustomRemoteUrl(rawTrimmed);
    HapticService.instance.play(Haptic.success);
    if (!mounted) return;
    setState(() {
      _remoteUrl = saved;
      _isCustomUrl = saved != kDefaultRemoteMcpUrl;
      _healthState = _RemoteHealthState.idle;
      _healthToolsCount = null;
    });
  }

  Widget _buildModeSwitcher(SettingsVisualTokens t, bool isVi) {
    Widget seg(McpConnectMode mode, String label, IconData icon) {
      final selected = _mode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (_mode == mode) return;
            HapticService.instance.play(Haptic.select);
            setState(() => _mode = mode);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? t.primaryButtonBg : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? t.primaryButtonFg : t.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? t.primaryButtonFg : t.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: t.borderSubtle, width: 0.75),
      ),
      child: Row(
        children: <Widget>[
          seg(
            McpConnectMode.remote,
            isVi ? 'Web / Điện thoại' : 'Web / Mobile',
            Icons.cloud_outlined,
          ),
          seg(
            McpConnectMode.local,
            isVi ? 'Máy tính (Local)' : 'Desktop (Local)',
            Icons.computer_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildHealthChip(bool isVi) {
    return switch (_healthState) {
      _RemoteHealthState.idle => SettingStatusChip(
          label: _isCustomUrl
              ? (isVi ? 'Tùy chỉnh' : 'Custom')
              : 'Cloudflare',
          tone: SettingChipTone.neutral,
          icon: Icons.public_rounded,
        ),
      _RemoteHealthState.checking => SettingStatusChip(
          label: isVi ? 'Đang kiểm tra' : 'Checking',
          tone: SettingChipTone.neutral,
          icon: Icons.hourglass_top_rounded,
        ),
      _RemoteHealthState.ready => SettingStatusChip(
          label: isVi
              ? 'Sẵn sàng · ${_healthToolsCount ?? 12} công cụ'
              : 'Ready · ${_healthToolsCount ?? 12} tools',
          tone: SettingChipTone.healthy,
          icon: Icons.check_circle_outline_rounded,
        ),
      _RemoteHealthState.oauthPending => SettingStatusChip(
          label: isVi ? 'Cần bật OAuth' : 'OAuth setup needed',
          tone: SettingChipTone.neutral,
          icon: Icons.lock_clock_outlined,
        ),
      _RemoteHealthState.unreachable => SettingStatusChip(
          label: isVi ? 'Không kết nối được' : 'Unreachable',
          tone: SettingChipTone.neutral,
          icon: Icons.error_outline_rounded,
        ),
    };
  }

  Widget _buildRemoteCard(SettingsVisualTokens t, bool isVi) {
    final remoteSnippet = McpConfigBuilder.buildRemoteConfigJson(_remoteUrl);

    final String clientGuide = switch (_remoteClient) {
      McpRemoteClient.gemini => isVi
          ? 'Connected Apps → + Custom MCP → dán URL'
          : 'Connected Apps → + Custom MCP → paste URL',
      McpRemoteClient.claude => isVi
          ? 'Settings → Connectors → Add custom connector → dán URL → đăng nhập Google.'
          : 'Settings → Connectors → Add custom connector → paste URL → sign in Google.',
      McpRemoteClient.chatgpt => isVi
          ? 'Settings → Connectors → Create → dán URL → đăng nhập Google.'
          : 'Settings → Connectors → Create → paste URL → sign in Google.',
      McpRemoteClient.desktopRemote => isVi
          ? 'Dán cấu hình JSON bên dưới vào Cursor / Antigravity.'
          : 'Paste the JSON config below into Cursor / Antigravity.',
    };

    return SettingGroupCard(
      title: isVi ? 'Remote MCP (HTTPS)' : 'Remote MCP (HTTPS)',
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _buildHealthChip(isVi),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: isVi ? 'Đổi URL' : 'Edit URL',
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: t.textSecondary,
                    ),
                    onPressed: () => _editRemoteUrlDialog(isVi),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: t.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.borderSubtle, width: 0.75),
                ),
                child: SelectableText(
                  _remoteUrl,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SettingsButton(
                      label: isVi ? 'Sao chép URL' : 'Copy URL',
                      icon: Icons.copy_rounded,
                      role: SettingsButtonRole.primary,
                      onPressed: () => _copy(
                        _remoteUrl,
                        isVi ? 'Đã sao chép URL MCP' : 'MCP URL copied',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SettingsButton(
                      label: isVi ? 'Kiểm tra' : 'Test',
                      icon: Icons.wifi_tethering_rounded,
                      role: SettingsButtonRole.secondary,
                      isBusy: _healthState == _RemoteHealthState.checking,
                      onPressed: _checkRemoteHealth,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final item in McpRemoteClient.values)
                    ChoiceChip(
                      label: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _remoteClient == item
                              ? t.primaryButtonFg
                              : t.textPrimary,
                        ),
                      ),
                      selected: _remoteClient == item,
                      selectedColor: t.primaryButtonBg,
                      backgroundColor: t.surfaceElevated,
                      side: BorderSide(color: t.borderSubtle, width: 0.75),
                      onSelected: (_) {
                        HapticService.instance.play(Haptic.select);
                        setState(() => _remoteClient = item);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                clientGuide,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: t.textPrimary,
                ),
              ),
              if (_remoteClient == McpRemoteClient.gemini) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  isVi
                      ? 'Chưa có nút Custom MCP? Dùng Xuất dữ liệu ngay bên dưới.'
                      : 'No Custom MCP button yet? Use Export Context Now below.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: t.textSecondary,
                  ),
                ),
              ],
              if (_remoteClient == McpRemoteClient.desktopRemote) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.borderSubtle, width: 0.75),
                  ),
                  child: SelectableText(
                    remoteSnippet,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SettingsButton(
                        label: isVi ? 'Sao chép' : 'Copy',
                        icon: Icons.copy_rounded,
                        role: SettingsButtonRole.primary,
                        onPressed: () => _copy(
                          remoteSnippet,
                          isVi ? 'Đã sao chép cấu hình' : 'Config copied',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SettingsButton(
                        label: isVi ? 'Chia sẻ' : 'Share',
                        icon: Icons.share_outlined,
                        role: SettingsButtonRole.secondary,
                        onPressed: () => _share(
                          remoteSnippet,
                          'EZWallet Remote MCP',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle),
        SettingRow.nav(
          title: isVi ? 'Token dự phòng' : 'Fallback Token',
          description: isVi
              ? 'Lấy Bearer Token qua trình duyệt'
              : 'Get Bearer Token in browser',
          icon: Icons.key_outlined,
          onTap: _openConnectFallback,
        ),
      ],
    );
  }

  Widget _buildLocalCard(SettingsVisualTokens t, bool isVi) {
    final String snippet = McpConfigBuilder.buildConfigJson(_target);

    return SettingGroupCard(
      title: isVi ? 'Cài đặt nhanh (Local PC)' : 'Quick setup (Local PC)',
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Text(
          'Self-host HTTP/SSE: ${McpConfigBuilder.httpServerCommand}',
          style: TextStyle(fontSize: 11.5, color: t.textSecondary),
        ),
      ),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isVi ? '1. Đăng nhập Drive (PC)' : '1. Sign in Drive (PC)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(
                  color: t.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.borderSubtle, width: 0.75),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        McpConfigBuilder.authCommand,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: isVi ? 'Sao chép' : 'Copy',
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 18,
                        color: t.textSecondary,
                      ),
                      onPressed: () => _copy(
                        McpConfigBuilder.authCommand,
                        isVi ? 'Đã sao chép lệnh' : 'Command copied',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isVi ? '2. Dán cấu hình vào AI' : '2. Paste config into AI',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final McpClientTarget item in McpClientTarget.values)
                    ChoiceChip(
                      label: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _target == item
                              ? t.primaryButtonFg
                              : t.textPrimary,
                        ),
                      ),
                      selected: _target == item,
                      selectedColor: t.primaryButtonBg,
                      backgroundColor: t.surfaceElevated,
                      side: BorderSide(color: t.borderSubtle, width: 0.75),
                      onSelected: (_) {
                        HapticService.instance.play(Haptic.select);
                        setState(() => _target = item);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _target.configFileHint,
                style: TextStyle(
                  fontSize: 11.5,
                  color: t.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.borderSubtle, width: 0.75),
                ),
                child: SelectableText(
                  snippet,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: t.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SettingsButton(
                      label: isVi ? 'Sao chép' : 'Copy',
                      icon: Icons.copy_rounded,
                      role: SettingsButtonRole.primary,
                      onPressed: () => _copy(
                        snippet,
                        isVi
                            ? 'Đã sao chép cấu hình ${_target.label}'
                            : 'Copied ${_target.label} config',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SettingsButton(
                      label: isVi ? 'Chia sẻ' : 'Share',
                      icon: Icons.share_outlined,
                      role: SettingsButtonRole.secondary,
                      onPressed: () => _share(
                        snippet,
                        'EZWallet MCP (${_target.label})',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final AuthViewState authState = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final bool isVi = isVietnameseLocale(context);

    final List<String> toolLabels = isVi
        ? const <String>[
            'Tổng quan chi tiêu',
            'Tìm giao dịch',
            'Gói định kỳ',
            'Ngân sách',
            'Ví & Danh mục',
            'Chờ duyệt',
            'Xuất Markdown',
            'Ghi chi tiêu (Inbox)',
            'Cổ phiếu',
            'Plugins',
            'Dự báo dòng tiền',
            'Khấu trừ thuế',
          ]
        : const <String>[
            'Spending summary',
            'Query transactions',
            'Subscriptions',
            'Budgets',
            'Wallets & categories',
            'Pending inbox',
            'Export Markdown',
            'Add expense (Inbox)',
            'Stocks',
            'Plugins',
            'Cash flow',
            'Tax tags',
          ];

    return SettingsScaffold(
      title: isVi ? 'Kết nối AI (MCP)' : 'Connect AI (MCP)',
      children: <Widget>[
        SettingGroupCard(
          children: <Widget>[
            SettingRow(
              title: 'Google Drive',
              description: '/FinanceOS_Sync/',
              icon: Icons.cloud_outlined,
              trailing: SettingStatusChip(
                label: authState.canSync
                    ? (isVi ? 'Sẵn sàng' : 'Ready')
                    : (isVi ? 'Chưa kết nối' : 'Not connected'),
                tone: authState.canSync
                    ? SettingChipTone.healthy
                    : SettingChipTone.neutral,
                icon: authState.canSync
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_off_rounded,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: SettingsButton(
                label: authState.canSync
                    ? (syncState.phase == SyncUiPhase.syncing
                        ? (isVi ? 'Đang đồng bộ...' : 'Syncing...')
                        : (isVi ? 'Đồng bộ' : 'Sync'))
                    : (isVi ? 'Kết nối' : 'Connect'),
                icon: authState.canSync
                    ? Icons.sync_rounded
                    : Icons.login_rounded,
                role: authState.canSync
                    ? SettingsButtonRole.secondary
                    : SettingsButtonRole.primary,
                isBusy: syncState.phase == SyncUiPhase.syncing,
                onPressed: () {
                  HapticService.instance.play(Haptic.tap);
                  if (authState.canSync) {
                    ref.read(syncControllerProvider.notifier).onPullToRefresh();
                  } else {
                    ref.read(authControllerProvider.notifier).signIn();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildModeSwitcher(t, isVi),
        const SizedBox(height: 14),
        if (_mode == McpConnectMode.remote)
          _buildRemoteCard(t, isVi)
        else
          _buildLocalCard(t, isVi),
        const SizedBox(height: 14),
        SettingGroupCard(
          title: isVi ? 'Công cụ hỗ trợ (12)' : 'Tools (12)',
          footer: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              isVi
                  ? 'Dữ liệu nằm trên Drive của bạn · Ghi sổ luôn qua Inbox.'
                  : 'Data stays in your Drive · Writes always go to Inbox.',
              style: TextStyle(fontSize: 11.5, color: t.textSecondary),
            ),
          ),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final String label in toolLabels)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceElevated,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: t.borderSubtle, width: 0.75),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SettingGroupCard(
          children: <Widget>[
            SettingRow.nav(
              title: isVi ? 'Xuất dữ liệu ngay' : 'Export Context Now',
              description: 'Markdown / JSON',
              icon: Icons.file_upload_outlined,
              onTap: () {
                HapticService.instance.play(Haptic.tap);
                AiContextExportService.showExportSheet(context, db: database);
              },
            ),
          ],
        ),
      ],
    );
  }
}
