import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/pages/plugin_webview_page.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:flutter/material.dart';

class PluginsHubPage extends StatefulWidget {
  const PluginsHubPage({super.key});

  @override
  State<PluginsHubPage> createState() => _PluginsHubPageState();
}

class _PluginsHubPageState extends State<PluginsHubPage> {
  late final PluginManager _manager;
  late final PluginRegistryService _registryService;

  bool _loading = true;
  bool _loadingCatalog = false;
  bool _busy = false;
  String? _statusBanner;
  String? _catalogError;
  OfficialPluginRegistry? _registry;
  List<InstalledPlugin> _plugins = const [];
  List<OrphanedPluginStorageSummary> _orphaned = const [];

  @override
  void initState() {
    super.initState();
    _manager = PluginManager(database);
    _registryService = PluginRegistryService();
    _refresh(runReconcile: true, fetchCatalog: true);
  }

  Future<void> _refresh({
    bool runReconcile = false,
    bool fetchCatalog = false,
  }) async {
    if (mounted) {
      setState(() {
        _loading = true;
        if (fetchCatalog) _loadingCatalog = true;
      });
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

      OfficialPluginRegistry? registry = _registry;
      String? catalogError = _catalogError;
      if (fetchCatalog) {
        try {
          registry = await _registryService.fetchVerifiedRegistry();
          catalogError = null;
        } on PluginRegistryException catch (e) {
          catalogError = e.message;
        } catch (_) {
          catalogError =
              'Không thể tải danh mục plugin chính thức lúc này (đang ngoại tuyến). Các plugin đã cài vẫn dùng bình thường.';
        }
      }

      var plugins = await database.getAllInstalledPlugins();
      if (registry != null) {
        int autoDisabled = 0;
        for (final plugin in plugins) {
          final rev =
              registry.findRevocation(plugin.pluginId, plugin.activeVersion);
          if (rev != null && plugin.enabled) {
            await database.setPluginEnabled(plugin.pluginId, false);
            autoDisabled++;
          }
        }
        if (autoDisabled > 0) {
          plugins = await database.getAllInstalledPlugins();
          banner =
              'Đã tự động tắt $autoDisabled plugin nằm trong danh sách thu hồi vì lý do an toàn.';
        }
      }

      final orphaned = await database.listOrphanedPluginStorageSummaries();
      if (!mounted) return;
      setState(() {
        _plugins = plugins;
        _orphaned = orphaned;
        _registry = registry;
        _catalogError = catalogError;
        _statusBanner = banner;
        _loading = false;
        _loadingCatalog = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusBanner = 'Không thể kiểm tra plugin: $e';
        _loading = false;
        _loadingCatalog = false;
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

  Future<void> _installFromCatalog(
    OfficialPluginEntry entry, {
    InstalledPlugin? existing,
  }) async {
    PluginManifest? installedManifest;
    if (existing != null) {
      try {
        installedManifest = PluginManifest.fromJsonString(existing.manifestJson);
      } catch (_) {}
    }
    final escalation =
        PluginRegistryService.computeEscalation(installedManifest, entry);
    final isUpdate = existing != null &&
        PluginRegistryService.compareSemver(
              entry.version,
              existing.activeVersion,
            ) >
            0;

    final confirmed = await _showConsentDialog(
      entry: entry,
      isUpdate: isUpdate,
      existingVersion: existing?.activeVersion,
      escalation: escalation,
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      final bytes = await _registryService.downloadAndVerifyPlugin(entry);
      final installed = await _manager.installFromBytes(
        bytes,
        allowReinstallMissing:
            existing != null && existing.installState == 'missing_files',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isUpdate
                ? 'Đã cập nhật "${installed.name}" lên v${installed.activeVersion}.'
                : 'Đã cài "${installed.name}" v${installed.activeVersion}.',
          ),
        ),
      );
      await _refresh();
    } on PluginRegistryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Xác minh thất bại: ${e.message}')),
      );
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
        SnackBar(content: Text('Lỗi tải plugin: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _showConsentDialog({
    required OfficialPluginEntry entry,
    required bool isUpdate,
    String? existingVersion,
    required PermissionEscalationDiff escalation,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            isUpdate ? 'Cập nhật "${entry.name}"?' : 'Cài đặt "${entry.name}"?',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Chính thức · EZWallet · Đã xác minh chữ ký',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isUpdate
                      ? 'Phiên bản: v$existingVersion → v${entry.version}'
                      : 'Phiên bản: v${entry.version}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                if (entry.reviewedAt.isNotEmpty)
                  Text(
                    'Ngày kiểm duyệt: ${entry.reviewedAt}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                const SizedBox(height: 12),
                if (escalation.hasEscalation) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.error.withOpacity(0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cảnh báo: Bản cập nhật xin thêm quyền mới',
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.error,
                              ),
                        ),
                        if (escalation.addedPermissions.isNotEmpty)
                          Text(
                            'Quyền mới: ${escalation.addedPermissions.map(_permissionLabel).join(', ')}',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        if (escalation.addedDomains.isNotEmpty)
                          Text(
                            'Tên miền mới: ${escalation.addedDomains.join(', ')}',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Quyền sử dụng',
                  style: Theme.of(ctx)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                ...entry.permissions.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '• ${_permissionLabel(p)}',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
                ),
                if (entry.networkDomains.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Tên miền mạng được phép',
                    style: Theme.of(ctx)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  ...entry.networkDomains.map(
                    (d) => Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '• $d',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tên miền được phép sẽ nhận yêu cầu từ plugin. Plugin không có quyền đọc hay tạo giao dịch trong sổ EZWallet.',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface.withOpacity(0.7),
                        ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Text(
                    'Hoàn toàn offline — không truy cập mạng và không đọc hay tạo giao dịch trong sổ EZWallet.',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface.withOpacity(0.7),
                        ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isUpdate ? 'Xác nhận cập nhật' : 'Xác nhận cài đặt'),
            ),
          ],
        );
      },
    );
  }

  String _permissionLabel(String perm) {
    switch (perm) {
      case 'storage.own':
        return 'Lưu dữ liệu riêng trong vùng cô lập của plugin';
      case 'theme.read':
        return 'Đọc chế độ sáng/tối của ứng dụng';
      case 'network.public':
        return 'Gọi dữ liệu công khai qua cổng kiểm soát tên miền của app';
      default:
        return perm;
    }
  }

  Future<void> _toggleEnabled(InstalledPlugin plugin, bool enabled) async {
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    if (enabled && rev != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể bật plugin đã bị thu hồi: ${rev.reason}')),
      );
      return;
    }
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
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    if (rev != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Plugin đã bị thu hồi: ${rev.reason}')),
      );
      return;
    }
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

  InstalledPlugin? _findInstalled(String pluginId) {
    for (final p in _plugins) {
      if (p.pluginId == pluginId) return p;
    }
    return null;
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
            tooltip: 'Kiểm tra lại & làm mới danh mục',
            onPressed: _busy
                ? null
                : () => _refresh(runReconcile: true, fetchCatalog: true),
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
                              Icons.verified_user_outlined,
                              size: 20,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Plugin chính thức có chữ ký (Giai đoạn 1)',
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
                          'Chỉ chạy trên Android. Mọi gói từ kho chính thức được xác minh chữ ký ECDSA P-256. WebView luôn offline; plugin có quyền mạng chỉ gọi qua cổng kiểm soát tên miền và không đọc hay tạo giao dịch trong sổ tài chính.',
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
                const SizedBox(height: 18),
                Text(
                  'KHO PLUGIN CHÍNH THỨC (EZWALLET)',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: scheme.onSurface.withOpacity(0.65),
                      ),
                ),
                const SizedBox(height: 8),
                if (_loadingCatalog && _registry == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_registry != null && _registry!.plugins.isNotEmpty)
                  ..._registry!.plugins
                      .map((entry) => _buildCatalogCard(context, entry))
                else
                  Card(
                    margin: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _catalogError ??
                                'Chưa có plugin nào trong danh mục chính thức.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (!hasSampleInstalled) ...[
                            const SizedBox(height: 10),
                            FilledButton.tonalIcon(
                              onPressed: _busy ? null : () => _installSample(),
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: const Text(
                                'Cài plugin mẫu tích hợp sẵn (Sổ tay Offline)',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (_catalogError != null && _registry != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _catalogError!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                  ),
                ],
                if (_busy) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 20),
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
                        'Chưa có plugin nào được cài đặt. Bạn có thể chọn một plugin chính thức ở mục trên.',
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

  Widget _buildCatalogCard(BuildContext context, OfficialPluginEntry entry) {
    final scheme = Theme.of(context).colorScheme;
    final existing = _findInstalled(entry.id);
    final isInstalled = existing != null;
    final isRevoked = _registry?.findRevocation(entry.id, entry.version) != null;
    final hasUpdate = isInstalled &&
        PluginRegistryService.compareSemver(
              entry.version,
              existing.activeVersion,
            ) >
            0;
    final isMissing = isInstalled && existing.installState == 'missing_files';

    final String statusLabel;
    final Color statusColor;
    if (isRevoked) {
      statusLabel = 'Đã thu hồi';
      statusColor = scheme.error;
    } else if (hasUpdate) {
      statusLabel = 'Có bản cập nhật';
      statusColor = scheme.primary;
    } else if (isMissing) {
      statusLabel = 'Thiếu tệp';
      statusColor = scheme.error;
    } else if (isInstalled) {
      statusLabel = 'Đã cài';
      statusColor = Colors.green;
    } else {
      statusLabel = 'Chưa cài';
      statusColor = scheme.onSurface.withOpacity(0.65);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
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
                  entry.hasNetworkAccess
                      ? Icons.public_rounded
                      : Icons.offline_pin_outlined,
                  color: scheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              entry.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ],
                      ),
                      Text(
                        'v${entry.version} · ${_formatBytes(entry.sizeBytes)} · ${entry.hasNetworkAccess ? "Mạng giới hạn (${entry.networkDomains.length} tên miền)" : "Offline"}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurface.withOpacity(0.65),
                            ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            if (entry.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                entry.description,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (entry.networkDomains.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Tên miền: ${entry.networkDomains.join(', ')}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withOpacity(0.7),
                    ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!isRevoked && (!isInstalled || hasUpdate || isMissing))
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _installFromCatalog(entry, existing: existing),
                    icon: Icon(
                      hasUpdate
                          ? Icons.system_update_rounded
                          : Icons.download_rounded,
                      size: 18,
                    ),
                    label: Text(
                      hasUpdate
                          ? 'Cập nhật v${entry.version}'
                          : isMissing
                              ? 'Cài lại'
                              : 'Cài đặt',
                    ),
                  ),
                if (isInstalled &&
                    !isMissing &&
                    existing.enabled &&
                    _registry?.findRevocation(
                          existing.pluginId,
                          existing.activeVersion,
                        ) ==
                        null)
                  FilledButton.tonalIcon(
                    onPressed: () => _openPlugin(existing),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Mở'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPluginCard(BuildContext context, InstalledPlugin plugin) {
    final scheme = Theme.of(context).colorScheme;
    final bool isMissing = plugin.installState == 'missing_files';
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    final bool isRevoked = rev != null;
    final bool canOpen = !isMissing && !isRevoked && plugin.enabled;
    String description = '';
    bool hasNetwork = false;
    int domainCount = 0;
    try {
      final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
      description = manifest.description;
      hasNetwork = manifest.hasNetworkAccess;
      domainCount = manifest.networkDomains.length;
    } catch (_) {}

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: (isMissing || isRevoked)
              ? scheme.error.withOpacity(0.6)
              : scheme.outlineVariant,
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
                          '${plugin.pluginId} · v${plugin.activeVersion} · ${hasNetwork ? "Mạng giới hạn ($domainCount tên miền)" : "Offline"}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface.withOpacity(0.65),
                              ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: plugin.enabled,
                    onChanged: (isMissing || isRevoked)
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
              if (isRevoked) ...[
                const SizedBox(height: 10),
                Text(
                  'Plugin đã bị thu hồi và tự động vô hiệu hóa: ${rev.reason}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ] else if (isMissing) ...[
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
                      !isRevoked &&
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
