import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/pages/plugin_webview_page.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:flutter/material.dart';

class PluginsHubPage extends StatefulWidget {
  const PluginsHubPage({super.key});

  @override
  State<PluginsHubPage> createState() => _PluginsHubPageState();
}

class _PluginsHubPageState extends State<PluginsHubPage> {
  late final PluginManager _manager;
  bool _loading = true;
  bool _busy = false;
  String? _statusBanner;
  List<InstalledPlugin> _plugins = const [];
  List<OrphanedPluginStorageSummary> _orphaned = const [];

  @override
  void initState() {
    super.initState();
    _manager = PluginManager(database);
    _refresh(runReconcile: true);
  }

  Future<void> _refresh({bool runReconcile = false}) async {
    if (mounted) {
      setState(() => _loading = true);
    }
    try {
      String? banner;
      if (runReconcile) {
        final report = await _manager.reconcile();
        if (report.rolledBackPlugins > 0) {
          banner =
              'Đã tự động quay về phiên bản cũ ổn định cho ${report.rolledBackPlugins} plugin.';
        } else if (report.markedMissingFiles > 0) {
          banner =
              'Phát hiện ${report.markedMissingFiles} plugin thiếu tệp hoặc sai checksum. Vui lòng cài lại đúng phiên bản.';
        }
      }
      final plugins = await database.getAllInstalledPlugins();
      final orphaned = await database.listOrphanedPluginStorageSummaries();
      if (!mounted) return;
      setState(() {
        _plugins = plugins;
        _orphaned = orphaned;
        _statusBanner = banner;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusBanner = 'Không thể kiểm tra plugin: $e';
        _loading = false;
      });
    }
  }

  Future<void> _installSample({bool allowReinstallMissing = false}) async {
    setState(() => _busy = true);
    try {
      final installed = await _manager.installBundledSample(
        allowReinstallMissing: allowReinstallMissing,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã cài "${installed.name}" v${installed.activeVersion}.',
          ),
        ),
      );
      await _refresh();
    } on PluginInstallException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } on PluginValidationException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi cài plugin mẫu: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleEnabled(InstalledPlugin plugin, bool enabled) async {
    await database.setPluginEnabled(plugin.pluginId, enabled);
    await _refresh();
  }

  Future<void> _confirmUninstall(InstalledPlugin plugin) async {
    bool deleteData = false;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text('Gỡ "${plugin.name}"?'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ứng dụng sẽ xóa gói cài đặt của plugin này khỏi thiết bị.',
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: deleteData,
                    onChanged: (v) =>
                        setDialogState(() => deleteData = v ?? false),
                    title: const Text(
                      'Xóa toàn bộ dữ liệu đã lưu của plugin này',
                    ),
                    subtitle: const Text(
                      'Nếu bỏ chọn, dữ liệu vẫn được giữ trong mục "Dữ liệu plugin đã gỡ".',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Gỡ bỏ'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _manager.uninstall(plugin.pluginId, deleteData: deleteData);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleteData
                ? 'Đã gỡ plugin và xóa toàn bộ dữ liệu riêng.'
                : 'Đã gỡ plugin (dữ liệu riêng được giữ lại).',
          ),
        ),
      );
      await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteOrphanData(
    OrphanedPluginStorageSummary summary,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa dữ liệu plugin đã gỡ?'),
        content: Text(
          'Xóa vĩnh viễn ${summary.entryCount} mục (${_formatBytes(summary.totalBytes)}) của plugin "${summary.pluginId}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa dữ liệu'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await database.clearPluginStorage(summary.pluginId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã xóa dữ liệu của "${summary.pluginId}".'),
      ),
    );
    await _refresh();
  }

  Future<void> _openPlugin(InstalledPlugin plugin) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PluginWebViewPage(plugin: plugin),
      ),
    );
    await _refresh();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasSampleInstalled =
        _plugins.any((p) => p.pluginId == PluginManager.kSamplePluginId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tiện ích mở rộng (Plugins)'),
        actions: [
          IconButton(
            tooltip: 'Kiểm tra lại',
            onPressed: _busy ? null : () => _refresh(runReconcile: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  color: scheme.secondaryContainer.withOpacity(0.55),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: scheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 20,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Chế độ Offline Cô lập (Giai đoạn 0)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Chỉ chạy trên Android. Mỗi plugin có vùng lưu trữ riêng, không có kết nối mạng và không đọc hay tạo giao dịch trong sổ tài chính của bạn.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_statusBanner != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: BorderSide(color: scheme.error.withOpacity(0.4))
                          .toBorder(),
                    ),
                    child: Text(
                      _statusBanner!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!hasSampleInstalled) ...[
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _installSample(),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Cài plugin mẫu (Sổ tay Offline)'),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'PLUGIN ĐÃ CÀI',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: scheme.onSurface.withOpacity(0.65),
                      ),
                ),
                const SizedBox(height: 8),
                if (_plugins.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Chưa có plugin nào được cài đặt. Bạn có thể cài plugin mẫu "Sổ tay Offline" ở trên để thử nghiệm.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ..._plugins.map((plugin) => _buildPluginCard(context, plugin)),
                const SizedBox(height: 22),
                Text(
                  'DỮ LIỆU PLUGIN ĐÃ GỠ',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: scheme.onSurface.withOpacity(0.65),
                      ),
                ),
                const SizedBox(height: 8),
                if (_orphaned.isEmpty)
                  Text(
                    'Không có dữ liệu tồn đọng từ plugin đã gỡ.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface.withOpacity(0.6),
                        ),
                  )
                else
                  ..._orphaned.map((s) => _buildOrphanCard(context, s)),
              ],
            ),
    );
  }

  Widget _buildPluginCard(BuildContext context, InstalledPlugin plugin) {
    final scheme = Theme.of(context).colorScheme;
    final bool isMissing = plugin.installState == 'missing_files';
    final bool canOpen = !isMissing && plugin.enabled;
    String description = '';
    try {
      description = PluginManifest.fromJsonString(plugin.manifestJson).description;
    } catch (_) {}

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isMissing ? scheme.error.withOpacity(0.6) : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: canOpen ? () => _openPlugin(plugin) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.extension_rounded,
                    color: canOpen ? scheme.primary : scheme.outline,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plugin.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${plugin.pluginId} · v${plugin.activeVersion}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface.withOpacity(0.65),
                              ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: plugin.enabled,
                    onChanged: isMissing
                        ? null
                        : (v) => _toggleEnabled(plugin, v),
                  ),
                ],
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              if (isMissing) ...[
                const SizedBox(height: 10),
                Text(
                  'Thiếu tệp hoặc checksum không khớp (có thể do khôi phục từ máy khác). Dữ liệu riêng vẫn được bảo toàn.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canOpen)
                    FilledButton.tonalIcon(
                      onPressed: () => _openPlugin(plugin),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Mở plugin'),
                    ),
                  if (isMissing &&
                      plugin.pluginId == PluginManager.kSamplePluginId)
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _installSample(allowReinstallMissing: true),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Cài lại đúng phiên bản'),
                    ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _confirmUninstall(plugin),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Gỡ bỏ'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrphanCard(
    BuildContext context,
    OrphanedPluginStorageSummary summary,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ListTile(
        leading: const Icon(Icons.storage_rounded),
        title: Text(summary.pluginId),
        subtitle: Text(
          '${summary.entryCount} mục · ${_formatBytes(summary.totalBytes)}',
        ),
        trailing: TextButton(
          onPressed: () => _confirmDeleteOrphanData(summary),
          child: const Text('Xóa dữ liệu'),
        ),
      ),
    );
  }
}

extension on BorderSide {
  BoxBorder toBorder() => Border.fromBorderSide(this);
}
