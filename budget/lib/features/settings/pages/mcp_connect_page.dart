import 'dart:convert';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/auth/auth_service.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_context_export_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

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
  static const String defaultServerEntry = 'path/to/EZWallet/mcp_server/dist/src/index.js';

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

/// Minimalist dedicated settings page for connecting external AI clients via MCP.
class McpConnectPage extends ConsumerStatefulWidget {
  const McpConnectPage({super.key});

  @override
  ConsumerState<McpConnectPage> createState() => _McpConnectPageState();
}

class _McpConnectPageState extends ConsumerState<McpConnectPage> {
  McpClientTarget _target = McpClientTarget.claude;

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

  Future<void> _share(String text) async {
    HapticService.instance.play(Haptic.tap);
    await Share.share(text, subject: 'EZWallet MCP (${_target.label})');
  }

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final AuthViewState authState = ref.watch(authControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final bool isVi = isVietnameseLocale(context);
    final String snippet = McpConfigBuilder.buildConfigJson(_target);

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
        SettingGroupCard(
          title: isVi ? 'Cài đặt nhanh' : 'Quick setup',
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
                          onPressed: () => _share(snippet),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SettingGroupCard(
          title: isVi ? 'Công cụ hỗ trợ' : 'Tools',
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
