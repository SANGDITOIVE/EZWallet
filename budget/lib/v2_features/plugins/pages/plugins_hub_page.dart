import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:budget/core/theme/ez_icon.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/demo/demo_tour_controller.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/pages/plugin_webview_page.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/ginger_cat_unlock_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PluginsHubPage extends StatefulWidget {
  const PluginsHubPage({
    super.key,
    this.initialTab = 0,
    this.initialCategory = PluginStoreCategory.all,
  });

  final int initialTab;
  final PluginStoreCategory initialCategory;

  @override
  State<PluginsHubPage> createState() => _PluginsHubPageState();
}

class _PluginsHubPageState extends State<PluginsHubPage> {
  late final PluginManager _manager;
  late final PluginRegistryService _registryService;

  late int _activeTab = widget.initialTab.clamp(0, 2); // 0 = Đã cài, 1 = Khám phá, 2 = Trạng thái
  late PluginStoreCategory _selectedCategory = widget.initialCategory;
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
    if (DemoModeManager.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        DemoTourController.instance
            .notifyEvent(DemoTourEvents.pluginsHubOpened);
      });
      _refresh(runReconcile: false, fetchCatalog: false);
    } else {
      _refresh(runReconcile: true, fetchCatalog: true);
    }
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
              'Đã khôi phục phiên bản ổn định cho ${report.rolledBackPlugins} tiện ích.';
        } else if (report.markedMissingFiles > 0) {
          banner =
              'Có ${report.markedMissingFiles} tiện ích bị thiếu tệp. Bạn có thể cài lại ngay.';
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
              'Không kết nối được mạng lúc này. Các tiện ích đã cài vẫn dùng bình thường.';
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
              'Đã tạm khóa $autoDisabled tiện ích để bảo vệ an toàn cho bạn.';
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
        _statusBanner = 'Chưa tải được danh sách tiện ích. Hãy thử lại.';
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
      _showToast('Đã cài "${installed.name}".');
      await _refresh();
    } on PluginInstallException catch (e) {
      if (!mounted) return;
      _showToast(e.message);
    } on PluginValidationException catch (e) {
      if (!mounted) return;
      _showToast(e.message);
    } catch (e) {
      if (!mounted) return;
      _showToast('Chưa cài được tiện ích mẫu: $e');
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

    final confirmed = await _showConsentSheet(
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
        isOfficialSigned: true,
      );
      if (PluginCatalogMeta.isAssetPackId(installed.pluginId)) {
        await _manager.markLaunchVerified(installed.pluginId);
        if (installed.pluginId == kPluginIdGingerCat &&
            (existing == null || existing.installState == 'missing_files')) {
          await AssetPackRuntime.toggleDecorationPack(
            installed,
            enable: true,
            manager: _manager,
          );
        } else {
          await AssetPackRuntime.reloadInstalledPackIfActive(
            installed,
            manager: _manager,
          );
        }
      }
      if (!mounted) return;
      _showToast(
        isUpdate
            ? 'Đã cập nhật "${installed.name}".'
            : 'Đã cài "${installed.name}".',
      );
      await _refresh();
    } on PluginRegistryException catch (e) {
      if (!mounted) return;
      _showToast(e.message);
    } on PluginInstallException catch (e) {
      if (!mounted) return;
      _showToast(e.message);
    } on PluginValidationException catch (e) {
      if (!mounted) return;
      _showToast(e.message);
    } catch (_) {
      if (!mounted) return;
      _showToast('Không tải được tiện ích. Hãy kiểm tra mạng và thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadUnlockedGingerCat({
    InstalledPlugin? existing,
  }) async {
    setState(() => _busy = true);
    OfficialPluginRegistry? registry = _registry;
    try {
      if (registry == null) {
        registry = await _registryService.fetchVerifiedRegistry();
        if (mounted) {
          setState(() {
            _registry = registry;
            _catalogError = null;
          });
        }
      }
      OfficialPluginEntry? entry;
      for (final candidate in registry.plugins) {
        if (candidate.id == kPluginIdGingerCat) {
          entry = candidate;
          break;
        }
      }
      if (entry == null) {
        if (mounted) {
          _showToast('Chưa tìm thấy gói Mèo GINGER trên máy chủ lúc này.');
        }
        return;
      }
      if (!mounted) return;
      setState(() => _busy = false);
      await _installFromCatalog(entry, existing: existing);
    } on PluginRegistryException catch (e) {
      if (mounted) _showToast(e.message);
    } catch (_) {
      if (mounted) {
        _showToast('Không kết nối được mạng. Hãy thử lại khi trực tuyến.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showToast(String message) {
    final t = PluginThemeBridge.fromContext(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: t.textPrimary)),
        backgroundColor: t.bgElevated2,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: t.borderSubtle),
        ),
      ),
    );
  }

  Widget _pluginArtwork(
    PluginThemeSnapshot t,
    String pluginId, {
    double size = 48,
    double radius = 14,
    IconData? fallbackOverride,
  }) {
    final String? artPath = PluginCatalogMeta.artAssetPathOf(pluginId);
    final bool isFullColor = PluginCatalogMeta.isFullColorArt(pluginId);
    final IconData fallbackIcon =
        fallbackOverride ?? PluginCatalogMeta.fallbackIconOf(pluginId);
    final double glyphSize =
        (size * (isFullColor ? 0.78 : 0.62)).clamp(24.0, 42.0);

    Widget iconFallback() => Icon(
          fallbackIcon,
          size: (size * 0.44).clamp(18.0, 26.0),
          color: t.textPrimary,
        );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: t.borderSubtle, width: 0.75),
      ),
      alignment: Alignment.center,
      child: artPath != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular((radius - 3).clamp(0.0, 24.0)),
              child: Image.asset(
                artPath,
                width: glyphSize,
                height: glyphSize,
                fit: BoxFit.contain,
                color: isFullColor ? null : t.textPrimary,
                colorBlendMode: isFullColor ? null : BlendMode.srcIn,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => iconFallback(),
              ),
            )
          : iconFallback(),
    );
  }

  Widget _buildAssetPreviewCard(
    PluginThemeSnapshot t,
    String pluginId, {
    InstalledPlugin? installed,
  }) {
    final String? previewUrl = PluginCatalogMeta.previewImageUrlOf(pluginId);
    if (previewUrl == null) return const SizedBox.shrink();

    final meta = PluginCatalogMeta.forId(pluginId);
    final bool isInstalledActive =
        installed != null && AssetPackRuntime.isPluginActive(pluginId);

    Widget offlineFallback() => Container(
          color: t.bgElevated,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _pluginArtwork(t, pluginId, size: 58, radius: 14),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Xem trước khi có mạng',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      meta.shortTagline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: t.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: t.bgElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.borderSubtle, width: 0.75),
            ),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                previewUrl,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      offlineFallback(),
                      const Align(
                        alignment: Alignment.bottomCenter,
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    ],
                  );
                },
                errorBuilder: (_, __, ___) => offlineFallback(),
              ),
            ),
          ),
        ),
        if (isInstalledActive &&
            meta.category == PluginStoreCategory.iconPack) ...[
          const SizedBox(height: 10),
          _buildLiveIconSpecimenRow(t, label: 'Đang hiển thị trực tiếp'),
        ] else if (isInstalledActive &&
            meta.category == PluginStoreCategory.fontPack) ...[
          const SizedBox(height: 10),
          _buildLiveFontSpecimenCard(t, label: 'Đang hiển thị trực tiếp'),
        ],
      ],
    );
  }

  Widget _buildLiveIconSpecimenRow(
    PluginThemeSnapshot t, {
    required String label,
  }) {
    const samples = <(String, String)>[
      ('mi:restaurant', 'Ăn uống'),
      ('mi:local_cafe', 'Cà phê'),
      ('mi:directions_car', 'Xe cộ'),
      ('mi:shopping_bag', 'Mua sắm'),
      ('mi:payments', 'Thu nhập'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.borderSubtle, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: t.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final s in samples)
                Column(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: t.borderSubtle, width: 0.75),
                      ),
                      alignment: Alignment.center,
                      child: EzCategoryGraphic(
                        iconName: s.$1,
                        categoryName: s.$2,
                        size: 21,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.$2,
                      style: TextStyle(fontSize: 10.5, color: t.textSecondary),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveFontSpecimenCard(
    PluginThemeSnapshot t, {
    required String label,
  }) {
    final String activeFont = AssetPackRuntime.effectiveFontFamily;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.borderSubtle, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label · $activeFont',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: t.textTertiary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '12.500.000 ₫  ·  Chi tiêu tháng 12',
            style: TextStyle(
              fontFamily: activeFont,
              fontFamilyFallback: const ['Inter'],
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  /// Full-bleed 16:9 showcase banner using seamlessly extended plugin videos.
  Widget _buildHeroVideoStage(
    BuildContext context,
    PluginThemeSnapshot t,
  ) {
    return SizedBox(
      width: double.infinity,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: FeatureSceneMedia(
          scene: OnboardingMediaScene.pluginsBanner,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          borderRadius: BorderRadius.circular(18),
          borderColor: t.borderSubtle,
          showBottomScrim: false,
        ),
      ),
    );
  }

  Future<bool?> _showConsentSheet({
    required OfficialPluginEntry entry,
    required bool isUpdate,
    String? existingVersion,
    required PermissionEscalationDiff escalation,
  }) {
    final t = PluginThemeBridge.fromContext(context);
    final existing = _findInstalled(entry.id);
    final bool canOpenInstead =
        existing != null && !isUpdate && existing.installState != 'missing_files';

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _pluginArtwork(t, entry.id, size: 52, radius: 14),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: t.textPrimary,
                            ),
                          ),
                          if (entry.description.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              entry.description,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: t.textSecondary,
                                height: 1.38,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (PluginCatalogMeta.previewImageUrlOf(entry.id) != null) ...[
                  const SizedBox(height: 16),
                  _buildAssetPreviewCard(t, entry.id, installed: existing),
                ],
                if (escalation.hasEscalation) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.warningSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bản cập nhật cần thêm quyền',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: t.warning,
                          ),
                        ),
                        if (escalation.addedPermissions.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            escalation.addedPermissions
                                .map(_permissionLabel)
                                .join(' · '),
                            style: TextStyle(fontSize: 12.5, color: t.warning),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (entry.combinesNetworkAndLedgerRead) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.expenseSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: t.expense.withOpacity(0.55)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lưu ý: Vừa xem sổ vừa cập nhật giá online',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: t.expense,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tiện ích này xem tổng tài sản để tính tỷ trọng và gọi giá thị trường công khai. Dữ liệu chỉ dùng ngay trên máy bạn.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: t.expense,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (entry.permissions.isEmpty) ...[
                  Text(
                    'Gói này thay đổi gì?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...PluginCatalogMeta.forId(entry.id).whatChanges.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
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
                                  line,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: t.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (PluginCatalogMeta.forId(entry.id).usageNote != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: t.bgElevated,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: t.borderSubtle, width: 0.75),
                      ),
                      child: Text(
                        PluginCatalogMeta.forId(entry.id).usageNote!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: t.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ] else ...[
                  Text(
                    'Tiện ích này sẽ làm gì',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...entry.permissions.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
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
                                fontSize: 13.5,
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
                    _buildConsentSummary(entry),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: t.textTertiary,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  isUpdate
                      ? 'Phiên bản $existingVersion → ${entry.version} · ${_formatBytes(entry.sizeBytes)}'
                      : 'Phiên bản ${entry.version} · ${_formatBytes(entry.sizeBytes)} · Chính thức',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: t.textTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (entry.networkDomains.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Nguồn giá: ${entry.networkDomains.join(', ')}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: t.textTertiary,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: t.textPrimary,
                            side: BorderSide(color: t.borderStrong),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text(
                            'Đóng',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: t.pillBg,
                            foregroundColor: t.pillFg,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: Text(
                            isUpdate
                                ? 'Cập nhật'
                                : (canOpenInstead ? 'Cài lại' : 'Cài đặt'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showPluginActionsSheet(InstalledPlugin plugin) async {
    final t = PluginThemeBridge.fromContext(context);
    final isMissing = plugin.installState == 'missing_files';
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    final isRevoked = rev != null;
    final canOpen = !isMissing && !isRevoked && plugin.enabled;
    final catalogEntry = _findCatalogEntry(plugin.pluginId);
    final hasUpdate = catalogEntry != null &&
        PluginRegistryService.compareSemver(
              catalogEntry.version,
              plugin.activeVersion,
            ) >
            0 &&
        _registry?.findRevocation(catalogEntry.id, catalogEntry.version) ==
            null;

    final bool canUninstall = plugin.pluginId != kPluginIdGingerCat;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
                  child: Row(
                    children: [
                      _pluginArtwork(t, plugin.pluginId, size: 40, radius: 11),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          plugin.name,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (canOpen)
                  _sheetActionTile(
                    t,
                    icon: Icons.open_in_new_rounded,
                    label: 'plugins.open'.tr(),
                    onTap: () => Navigator.of(ctx).pop('open'),
                  ),
                if (hasUpdate)
                  _sheetActionTile(
                    t,
                    icon: Icons.system_update_rounded,
                    label: 'plugins.update_new'.tr(),
                    color: t.income,
                    onTap: () => Navigator.of(ctx).pop('update'),
                  ),
                if (isMissing &&
                    !isRevoked &&
                    (plugin.pluginId == PluginManager.kSamplePluginId ||
                        catalogEntry != null))
                  _sheetActionTile(
                    t,
                    icon: Icons.download_rounded,
                    label: 'plugins.reinstall'.tr(),
                    onTap: () => Navigator.of(ctx).pop('reinstall'),
                  ),
                if (!isMissing && !isRevoked)
                  _sheetActionTile(
                    t,
                    icon: plugin.enabled
                        ? Icons.pause_circle_outline_rounded
                        : Icons.play_circle_outline_rounded,
                    label: plugin.enabled ? 'Tạm tắt' : 'Bật lại',
                    onTap: () => Navigator.of(ctx).pop('toggle'),
                  ),
                _sheetActionTile(
                  t,
                  icon: Icons.info_outline_rounded,
                  label: 'plugins.info_permissions'.tr(),
                  onTap: () => Navigator.of(ctx).pop('info'),
                ),
                if (canUninstall) ...[
                  Divider(color: t.borderSubtle, height: 12),
                  _sheetActionTile(
                    t,
                    icon: Icons.delete_outline_rounded,
                    label: 'plugins.uninstall'.tr(),
                    color: t.expense,
                    onTap: () => Navigator.of(ctx).pop('uninstall'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    switch (action) {
      case 'open':
        await _openPlugin(plugin);
        break;
      case 'update':
        if (catalogEntry != null) {
          await _installFromCatalog(catalogEntry, existing: plugin);
        }
        break;
      case 'reinstall':
        if (plugin.pluginId == PluginManager.kSamplePluginId) {
          await _installSample(allowReinstallMissing: true);
        } else if (catalogEntry != null) {
          await _installFromCatalog(catalogEntry, existing: plugin);
        }
        break;
      case 'toggle':
        await _toggleEnabled(plugin, !plugin.enabled);
        break;
      case 'info':
        await _showInstalledInfoSheet(plugin);
        break;
      case 'uninstall':
        await _confirmUninstall(plugin);
        break;
    }
  }

  Widget _sheetActionTile(
    PluginThemeSnapshot t, {
    required IconData icon,
    required String label,
    Color? color,
    required VoidCallback onTap,
  }) {
    final effective = color ?? t.textPrimary;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(icon, size: 21, color: effective),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: effective,
        ),
      ),
      onTap: onTap,
    );
  }

  Future<void> _showInstalledInfoSheet(InstalledPlugin plugin) async {
    final t = PluginThemeBridge.fromContext(context);
    PluginManifest? manifest;
    try {
      manifest = PluginManifest.fromJsonString(plugin.manifestJson);
    } catch (_) {}

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _pluginArtwork(t, plugin.pluginId, size: 48, radius: 13),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plugin.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${manifest?.author ?? 'EZWallet'} · Phiên bản ${plugin.activeVersion}',
                            style:
                                TextStyle(fontSize: 13, color: t.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (PluginCatalogMeta.previewImageUrlOf(plugin.pluginId) != null) ...[
                  const SizedBox(height: 14),
                  _buildAssetPreviewCard(t, plugin.pluginId, installed: plugin),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: plugin.isOfficialSigned ? t.incomeSoft : t.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    plugin.isOfficialSigned
                        ? 'Tiện ích chính thức đã xác minh'
                        : 'Gói cài ngoài chưa xác minh',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: plugin.isOfficialSigned ? t.income : t.warning,
                    ),
                  ),
                ),
                if (manifest != null && manifest.combinesNetworkAndLedgerRead) ...[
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
                      'Lưu ý: Tiện ích này vừa đọc tổng sổ tài chính vừa lấy dữ liệu giá qua mạng.',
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
                if (manifest != null && manifest.description.isNotEmpty) ...[
                  Text(
                    manifest.description,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: t.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (manifest != null && manifest.permissions.isEmpty) ...[
                  Text(
                    'Gói này thay đổi gì?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...PluginCatalogMeta.forId(plugin.pluginId).whatChanges.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '• $line',
                            style: TextStyle(fontSize: 13, color: t.textSecondary, height: 1.4),
                          ),
                        ),
                      ),
                  if (PluginCatalogMeta.forId(plugin.pluginId).usageNote != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      PluginCatalogMeta.forId(plugin.pluginId).usageNote!,
                      style: TextStyle(fontSize: 12.5, color: t.textTertiary, height: 1.4),
                    ),
                  ],
                ] else ...[
                  Text(
                    'Quyền đang dùng',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (manifest != null)
                    ...manifest.permissions.map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '• ${_permissionLabel(p)}',
                          style: TextStyle(fontSize: 13, color: t.textSecondary),
                        ),
                      ),
                    ),
                ],
                if (manifest != null && manifest.networkDomains.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Nguồn mạng: ${manifest.networkDomains.join(', ')}',
                    style: TextStyle(fontSize: 12, color: t.textTertiary),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Mã: ${plugin.pluginId}',
                  style: TextStyle(fontSize: 11.5, color: t.textTertiary),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _buildConsentSummary(OfficialPluginEntry entry) {
    if (entry.hasLedgerDraftAccess) {
      return 'Mọi giao dịch mới luôn hỏi lại bạn trước khi lưu. Không thể tự sửa hay xóa dữ liệu cũ.';
    }
    if (entry.hasLedgerReadAccess) {
      return 'Chỉ đọc số liệu để tính toán, không bao giờ tự thêm, sửa hay xóa giao dịch.';
    }
    return 'Không đọc và không đụng tới sổ thu chi của bạn.';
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
      default:
        return perm;
    }
  }

  Future<void> _toggleEnabled(InstalledPlugin plugin, bool enabled) async {
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    if (enabled && rev != null) {
      _showToast('Không thể bật tiện ích này: ${rev.reason}');
      return;
    }
    await database.setPluginEnabled(plugin.pluginId, enabled);
    await _refresh();
  }

  Future<void> _confirmUninstall(InstalledPlugin plugin) async {
    if (plugin.pluginId == kPluginIdGingerCat) return;
    final t = PluginThemeBridge.fromContext(context);
    bool deleteData = false;
    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gỡ "${plugin.name}"?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Bạn có thể cài lại bất cứ lúc nào từ tab Khám phá.',
                      style: TextStyle(fontSize: 13.5, color: t.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: t.expense,
                      value: deleteData,
                      onChanged: (v) =>
                          setSheetState(() => deleteData = v ?? false),
                      title: Text(
                        'Xóa luôn dữ liệu đã lưu bên trong',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Bỏ chọn nếu bạn muốn giữ lại khi cài lại.',
                        style: TextStyle(fontSize: 12.5, color: t.textTertiary),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: t.textPrimary,
                                side: BorderSide(color: t.borderStrong),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: Text('plugins.cancel'.tr()),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: t.expense,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text(
                                'Gỡ bỏ',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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
      _showToast(
        deleteData
            ? 'Đã gỡ và xóa dữ liệu riêng.'
            : 'Đã gỡ tiện ích (giữ lại dữ liệu cũ).',
      );
      await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteOrphanData(
    OrphanedPluginStorageSummary summary,
  ) async {
    final t = PluginThemeBridge.fromContext(context);
    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Xóa dữ liệu cũ?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Xóa vĩnh viễn ${summary.entryCount} mục (${_formatBytes(summary.totalBytes)}) của "${summary.pluginId}".',
                style: TextStyle(fontSize: 13.5, color: t.textSecondary),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.textPrimary,
                          side: BorderSide(color: t.borderStrong),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text('plugins.cancel'.tr()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: t.expense,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text(
                          'Xóa',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true) return;
    await database.clearPluginStorage(summary.pluginId);
    if (!mounted) return;
    _showToast('Đã xóa dữ liệu cũ.');
    await _refresh();
  }

  Future<void> _openPlugin(InstalledPlugin plugin) async {
    try {
      final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
      final role = classifyPackRole(plugin.pluginId, manifest.kind);
      if (isDecorationPackRole(role)) {
        final bool nextEnable = !AssetPackRuntime.isPluginActive(plugin.pluginId);
        await AssetPackRuntime.toggleDecorationPack(
          plugin,
          enable: nextEnable,
          manager: _manager,
        );
        _showToast(
          nextEnable
              ? 'Đã bật "${plugin.name}".'
              : 'Đã tắt "${plugin.name}".',
        );
        if (mounted) setState(() {});
        return;
      }
      if (manifest.kind == PluginKind.iconPack) {
        final active =
            AssetPackRuntime.activeIconPack.value.pluginId == plugin.pluginId;
        if (active) {
          await AssetPackRuntime.deactivateIconPack();
          _showToast('Đã tắt gói icon — trở về EzLucide mặc định.');
        } else {
          await AssetPackRuntime.activateIconPack(plugin, manager: _manager);
          _showToast('Đã áp dụng gói icon "${plugin.name}".');
        }
        if (mounted) setState(() {});
        return;
      }
      if (manifest.kind == PluginKind.fontPack) {
        final active =
            AssetPackRuntime.activeFontPack.value.pluginId == plugin.pluginId;
        if (active) {
          await AssetPackRuntime.deactivateFontPack();
          _showToast('Đã tắt gói font — trở về Inter mặc định.');
        } else {
          await AssetPackRuntime.activateFontPack(plugin, manager: _manager);
          _showToast('Đã áp dụng font "${plugin.name}" cho toàn bộ ứng dụng.');
        }
        if (mounted) setState(() {});
        return;
      }
    } catch (e) {
      _showToast('Không thể áp dụng gói tài nguyên: $e');
      return;
    }
    if (DemoModeManager.isActive &&
        plugin.pluginId == PluginManager.kSamplePluginId) {
      DemoTourController.instance
          .notifyEvent(DemoTourEvents.pluginDemoPreviewed);
      await _showDemoPluginPreviewSheet(plugin);
      return;
    }
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    if (rev != null) {
      _showToast('Tiện ích tạm bị khóa: ${rev.reason}');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PluginWebViewPage(plugin: plugin),
      ),
    );
    await _refresh();
  }

  Future<void> _showDemoPluginPreviewSheet(InstalledPlugin plugin) async {
    final t = PluginThemeBridge.fromContext(context);
    final isVi = isVietnameseLocale(context);
    List<Map<String, dynamic>> items = [
      {
        'text': isVi ? 'Kiểm tra ngân sách cuối tuần' : 'Check weekend budget',
        'done': true,
      },
      {
        'text':
            isVi ? 'Soát lại danh mục cổ phiếu QNT/LMA' : 'Review QNT/LMA holdings',
        'done': false,
      },
    ];
    try {
      final raw = await database.getPluginStorageValue(plugin.pluginId, 'notes');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['items'] is List) {
          items = (decoded['items'] as List)
              .whereType<Map>()
              .map((e) => <String, dynamic>{
                    'text': (e['text'] ?? '').toString(),
                    'done': e['done'] == true,
                  })
              .toList();
        }
      }
    } catch (_) {}
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      plugin.name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isVi ? 'Bản xem thử cục bộ' : 'Local preview',
                      style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle),
                    for (int i = 0; i < items.length; i++) ...[
                      InkWell(
                        onTap: () {
                          setSheetState(() {
                            items[i]['done'] = !(items[i]['done'] == true);
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Icon(
                                items[i]['done'] == true
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 20,
                                color: items[i]['done'] == true
                                    ? t.income
                                    : t.textTertiary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  items[i]['text'].toString(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: t.textPrimary,
                                    decoration: items[i]['done'] == true
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (i < items.length - 1)
                        Divider(
                          height: 0.75,
                          thickness: 0.75,
                          color: t.borderSubtle,
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  InstalledPlugin? _findInstalled(String pluginId) {
    for (final p in _plugins) {
      if (p.pluginId == pluginId) return p;
    }
    return null;
  }

  OfficialPluginEntry? _findCatalogEntry(String pluginId) {
    final list = _registry?.plugins;
    if (list == null) return null;
    for (final e in list) {
      if (e.id == pluginId) return e;
    }
    return null;
  }

  Widget _surfaceWrapper({
    required BuildContext context,
    required PluginThemeSnapshot t,
    required Widget child,
    EdgeInsetsGeometry? margin,
    EdgeInsetsGeometry? padding,
  }) {
    final ProTokens? pro = context.maybePro;
    if (pro != null) {
      return ProElevatedSurface(
        margin: margin,
        padding: padding,
        borderRadius: BorderRadius.circular(t.cardRadius),
        child: child,
      );
    }
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.borderSubtle),
      ),
      child: child,
    );
  }

  Widget _buildSegmentedPill(PluginThemeSnapshot t) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        children: [
          _buildSegmentItem(
            t,
            label: _plugins.isEmpty ? 'Đã cài' : 'Đã cài (${_plugins.length})',
            selected: _activeTab == 0,
            onTap: () => setState(() => _activeTab = 0),
          ),
          _buildSegmentItem(
            t,
            label: 'plugins.explore'.tr(),
            selected: _activeTab == 1,
            onTap: () => setState(() => _activeTab = 1),
          ),
          _buildSegmentItem(
            t,
            label: 'Trạng thái',
            selected: _activeTab == 2,
            onTap: () => setState(() => _activeTab = 2),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentItem(
    PluginThemeSnapshot t, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? t.pillBg : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: selected ? t.pillFg : t.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilters(PluginThemeSnapshot t) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: PluginStoreCategory.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, idx) {
          final cat = PluginStoreCategory.values[idx];
          final selected = _selectedCategory == cat;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = cat),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? t.pillBg : t.bgElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? Colors.transparent : t.borderSubtle,
                ),
              ),
              child: Text(
                cat.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? t.pillFg : t.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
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
          'Tiện ích',
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.35,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'plugins.refresh'.tr(),
            onPressed: _busy
                ? null
                : () => _refresh(runReconcile: true, fetchCatalog: true),
            icon: Icon(Icons.refresh_rounded, color: t.textPrimary),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _buildSegmentedPill(t),
          ),
          if (_busy)
            LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: Colors.transparent,
              color: t.accent,
            ),
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: t.accent,
                    ),
                  )
                : RefreshIndicator(
                    color: t.accent,
                    backgroundColor: t.bgElevated2,
                    onRefresh: () =>
                        _refresh(runReconcile: true, fetchCatalog: true),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      children: [
                        if (_statusBanner != null) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: t.warningSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _statusBanner!,
                              style: TextStyle(
                                fontSize: 13,
                                color: t.warning,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                        if (_activeTab == 0)
                          ..._buildInstalledTab(context, t)
                        else if (_activeTab == 1)
                          ..._buildCatalogTab(context, t)
                        else
                          ..._buildStatusTab(context, t),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildInstalledTab(BuildContext context, PluginThemeSnapshot t) {
    final hasSampleInstalled =
        _plugins.any((p) => p.pluginId == PluginManager.kSamplePluginId);

    if (_plugins.isEmpty && _orphaned.isEmpty) {
      return [
        _surfaceWrapper(
          context: context,
          t: t,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
          child: Column(
            children: [
              _buildHeroVideoStage(context, t),
              const SizedBox(height: 18),
              Text(
                'Thêm tiện ích bạn cần',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.25,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Chia tiền, tính lãi kép, lương net, sổ vàng và nhiều công cụ nhỏ ngay trong ứng dụng.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: t.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.pillBg,
                    foregroundColor: t.pillFg,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => setState(() => _activeTab = 1),
                  child: const Text(
                    'Khám phá tiện ích',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (DemoModeManager.isActive && !hasSampleInstalled) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy ? null : () => _installSample(),
                  child: Text(
                    'Cài nhanh bản mẫu',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: t.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ];
    }

    return [
      if (_plugins.isNotEmpty)
        _surfaceWrapper(
          context: context,
          t: t,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(t.cardRadius),
            child: Column(
              children: [
                for (int i = 0; i < _plugins.length; i++) ...[
                  _buildInstalledRow(t, _plugins[i]),
                  if (i < _plugins.length - 1)
                    Divider(
                      height: 0.75,
                      thickness: 0.75,
                      indent: 72,
                      color: t.borderSubtle,
                    ),
                ],
              ],
            ),
          ),
        ),
      if (_orphaned.isNotEmpty) ...[
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Dữ liệu cũ chưa xóa',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: t.textTertiary,
            ),
          ),
        ),
        _surfaceWrapper(
          context: context,
          t: t,
          child: Column(
            children: [
              for (int i = 0; i < _orphaned.length; i++) ...[
                _buildOrphanRow(t, _orphaned[i]),
                if (i < _orphaned.length - 1)
                  Divider(
                    height: 0.75,
                    thickness: 0.75,
                    indent: 16,
                    color: t.borderSubtle,
                  ),
              ],
            ],
          ),
        ),
      ],
    ];
  }

  Widget _buildInstalledRow(PluginThemeSnapshot t, InstalledPlugin plugin) {
    final bool isMissing = plugin.installState == 'missing_files';
    final rev = _registry?.findRevocation(plugin.pluginId, plugin.activeVersion);
    final bool isRevoked = rev != null;
    final bool canOpen = !isMissing && !isRevoked && plugin.enabled;
    final catalogEntry = _findCatalogEntry(plugin.pluginId);
    final hasUpdate = catalogEntry != null &&
        PluginRegistryService.compareSemver(
              catalogEntry.version,
              plugin.activeVersion,
            ) >
            0 &&
        !isRevoked;

    String description = '';
    try {
      final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
      description = manifest.description;
    } catch (_) {}
    if (description.isEmpty) {
      description = PluginCatalogMeta.forId(plugin.pluginId).shortTagline;
    }

    final bool isActivePack = AssetPackRuntime.isPluginActive(plugin.pluginId);
    String? statusNote;
    Color? statusColor;
    if (isRevoked) {
      statusNote = 'Đã khóa';
      statusColor = t.expense;
    } else if (isMissing) {
      statusNote = 'Thiếu tệp';
      statusColor = t.expense;
    } else if (!plugin.enabled) {
      statusNote = 'Đang tắt';
      statusColor = t.textTertiary;
    } else if (hasUpdate) {
      statusNote = 'Bản mới';
      statusColor = t.income;
    } else if (isActivePack) {
      statusNote = 'Đang dùng';
      statusColor = t.income;
    }

    return DemoTourTarget(
      id: DemoTourTargetIds.pluginsSampleRow,
      enabled: plugin.pluginId == PluginManager.kSamplePluginId,
      borderRadius: 14,
      child: InkWell(
        onTap: canOpen
            ? () => _openPlugin(plugin)
            : () => _showPluginActionsSheet(plugin),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _pluginArtwork(t, plugin.pluginId, size: 46, radius: 13),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            plugin.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: canOpen ? t.textPrimary : t.textSecondary,
                            ),
                          ),
                        ),
                        if (statusNote != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusNote,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: t.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'plugins.options'.tr(),
                onPressed: _busy ? null : () => _showPluginActionsSheet(plugin),
                icon: Icon(Icons.more_horiz_rounded, color: t.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrphanRow(
    PluginThemeSnapshot t,
    OrphanedPluginStorageSummary summary,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.pluginId,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${summary.entryCount} mục · ${_formatBytes(summary.totalBytes)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: t.textTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _confirmDeleteOrphanData(summary),
            child: Text(
              'Xóa',
              style: TextStyle(
                color: t.expense,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildCatalogTab(BuildContext context, PluginThemeSnapshot t) {
    final hasSampleInstalled =
        _plugins.any((p) => p.pluginId == PluginManager.kSamplePluginId);

    if (_loadingCatalog && _registry == null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: CircularProgressIndicator(strokeWidth: 2.2, color: t.accent),
          ),
        ),
      ];
    }

    final widgets = <Widget>[
      _buildHeroVideoStage(context, t),
      const SizedBox(height: 16),
      _buildCategoryFilters(t),
      const SizedBox(height: 14),
    ];

    if (_catalogError != null) {
      widgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: t.warningSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _catalogError!,
            style: TextStyle(fontSize: 12.5, color: t.warning, height: 1.4),
          ),
        ),
      );
    }

    final visibleEntries = (_registry?.plugins ?? const <OfficialPluginEntry>[])
        .where((e) =>
            (DemoModeManager.isActive &&
                e.id == PluginManager.kSamplePluginId) ||
            !PluginCatalogMeta.isHiddenInCatalog(e.id))
        .where((e) =>
            _selectedCategory == PluginStoreCategory.all ||
            PluginCatalogMeta.categoryOf(e.id) == _selectedCategory)
        .toList();

    if (visibleEntries.isNotEmpty) {
      widgets.add(
        _surfaceWrapper(
          context: context,
          t: t,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(t.cardRadius),
            child: Column(
              children: [
                for (int i = 0; i < visibleEntries.length; i++) ...[
                  _buildCatalogRow(context, t, visibleEntries[i]),
                  if (i < visibleEntries.length - 1)
                    Divider(
                      height: 0.75,
                      thickness: 0.75,
                      indent: 80,
                      color: t.borderSubtle,
                    ),
                ],
              ],
            ),
          ),
        ),
      );
    } else if (_registry == null) {
      widgets.add(
        _surfaceWrapper(
          context: context,
          t: t,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                'Chưa tải được danh sách tiện ích.',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 42,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.pillBg,
                    foregroundColor: t.pillFg,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _busy
                      ? null
                      : () => _refresh(runReconcile: false, fetchCatalog: true),
                  child: Text('plugins.retry'.tr()),
                ),
              ),
              if (DemoModeManager.isActive && !hasSampleInstalled) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy ? null : () => _installSample(),
                  child: Text('plugins.install_sample'.tr()),
                ),
              ],
            ],
          ),
        ),
      );
    } else {
      widgets.add(
        _surfaceWrapper(
          context: context,
          t: t,
          padding: const EdgeInsets.all(20),
          child: Text(
            'Chưa có tiện ích nào trong nhóm này.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: t.textSecondary),
          ),
        ),
      );
    }

    return widgets;
  }

  List<Widget> _buildStatusTab(BuildContext context, PluginThemeSnapshot t) {
    final List<InstalledPlugin> categoryIconPacks = <InstalledPlugin>[];
    final List<InstalledPlugin> fontPacks = <InstalledPlugin>[];
    final List<InstalledPlugin> decorPacks = <InstalledPlugin>[];

    for (final plugin in _plugins) {
      if (!plugin.enabled || plugin.installState == 'missing_files') continue;
      PluginKind kind = PluginKind.app;
      try {
        kind = PluginManifest.fromJsonString(plugin.manifestJson).kind;
      } catch (_) {}
      final role = classifyPackRole(plugin.pluginId, kind);
      if (role == AssetPackRole.categoryIcons) {
        categoryIconPacks.add(plugin);
      } else if (role == AssetPackRole.font) {
        fontPacks.add(plugin);
      } else if (isDecorationPackRole(role)) {
        decorPacks.add(plugin);
      }
    }

    Widget radioRow({
      required String title,
      required String subtitle,
      required bool selected,
      required VoidCallback onTap,
      Widget? leading,
    }) {
      return InkWell(
        onTap: _busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (leading != null) ...[
                leading,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: t.textTertiary),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? EzLucide.circleCheck : Icons.circle_outlined,
                size: 21,
                color: selected ? t.income : t.textTertiary,
              ),
            ],
          ),
        ),
      );
    }

    Widget sectionExploreLink(String label, PluginStoreCategory cat) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () {
            setState(() {
              _selectedCategory = cat;
              _activeTab = 1;
            });
          },
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: t.accent,
            ),
          ),
        ),
      );
    }

    return [
      AnimatedBuilder(
        animation: Listenable.merge([
          AssetPackRuntime.activeIconPack,
          AssetPackRuntime.activeFontPack,
          AssetPackRuntime.activeDecorations,
          AssetPackRuntime.gingerCatUnlocked,
        ]),
        builder: (context, _) {
          final activeIcon = AssetPackRuntime.activeIconPack.value;
          final activeFont = AssetPackRuntime.activeFontPack.value;
          final activeDecors = AssetPackRuntime.activeDecorations.value;
          final showMergeWarning = AssetPackRuntime.hasCombinedVisualOverlays;
          final InstalledPlugin? installedGinger =
              _findInstalled(kPluginIdGingerCat);
          final bool showGingerDownloadRow =
              (AssetPackRuntime.isGingerCatUnlocked &&
                      installedGinger == null) ||
                  (installedGinger != null &&
                      installedGinger.installState == 'missing_files');

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showMergeWarning) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.warningSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: t.warning.withOpacity(0.4),
                      width: 0.75,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(EzLucide.alertTriangle, size: 18, color: t.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Đang bật kết hợp nhiều gói đồ họa / trang trí cùng lúc. Một số màn hình có thể hiển thị chưa tối ưu — bạn có thể tắt bất kỳ lúc nào tại đây.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: t.warning,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Gói Icon danh mục (tối đa 1 bộ)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: t.textSecondary,
                  ),
                ),
              ),
              _surfaceWrapper(
                context: context,
                t: t,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: _buildLiveIconSpecimenRow(
                        t,
                        label: activeIcon.isActive
                            ? 'Đang dùng: ${activeIcon.name}'
                            : 'Đang dùng: EzLucide (Mặc định)',
                      ),
                    ),
                    radioRow(
                      title: 'EzLucide (Mặc định)',
                      subtitle: 'Nét mảnh đơn sắc, đồng bộ toàn bộ tab',
                      selected: !activeIcon.isActive,
                      onTap: () async {
                        await AssetPackRuntime.deactivateIconPack();
                        if (mounted) setState(() {});
                      },
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: t.bgElevated,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: t.borderSubtle, width: 0.75),
                        ),
                        alignment: Alignment.center,
                        child: Icon(EzLucide.layoutGrid, size: 20, color: t.textPrimary),
                      ),
                    ),
                    for (final pack in categoryIconPacks) ...[
                      Divider(height: 0.75, thickness: 0.75, indent: 66, color: t.borderSubtle),
                      radioRow(
                        title: pack.name,
                        subtitle: PluginCatalogMeta.forId(pack.pluginId).shortTagline,
                        selected: activeIcon.pluginId == pack.pluginId,
                        leading: _pluginArtwork(t, pack.pluginId, size: 40, radius: 11),
                        onTap: () async {
                          try {
                            await AssetPackRuntime.activateIconPack(pack, manager: _manager);
                            if (mounted) {
                              _showToast('Đã áp dụng gói icon "${pack.name}".');
                              setState(() {});
                            }
                          } catch (e) {
                            if (mounted) _showToast('Không thể bật gói icon: $e');
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              sectionExploreLink('Khám phá thêm gói Icon', PluginStoreCategory.iconPack),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Gói Font chữ (tối đa 1 bộ)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: t.textSecondary,
                  ),
                ),
              ),
              _surfaceWrapper(
                context: context,
                t: t,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                      child: _buildLiveFontSpecimenCard(t, label: 'Mẫu chữ đang dùng'),
                    ),
                    radioRow(
                      title: 'Inter (Mặc định)',
                      subtitle: 'Hỗ trợ đầy đủ tiếng Việt & số rõ nét',
                      selected: !activeFont.isCustomActive,
                      onTap: () async {
                        await AssetPackRuntime.deactivateFontPack();
                        if (mounted) setState(() {});
                      },
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: t.bgElevated,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: t.borderSubtle, width: 0.75),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Aa',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    for (final pack in fontPacks) ...[
                      Divider(height: 0.75, thickness: 0.75, indent: 66, color: t.borderSubtle),
                      radioRow(
                        title: pack.name,
                        subtitle: PluginCatalogMeta.forId(pack.pluginId).shortTagline,
                        selected: activeFont.pluginId == pack.pluginId,
                        leading: _pluginArtwork(t, pack.pluginId, size: 40, radius: 11),
                        onTap: () async {
                          try {
                            await AssetPackRuntime.activateFontPack(pack, manager: _manager);
                            if (mounted) {
                              _showToast('Đã áp dụng font "${pack.name}".');
                              setState(() {});
                            }
                          } catch (e) {
                            if (mounted) _showToast('Không thể bật font: $e');
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              sectionExploreLink('Khám phá thêm gói Font', PluginStoreCategory.fontPack),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Đồ họa 3D & Trang trí (bật kết hợp được)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: t.textSecondary,
                  ),
                ),
              ),
              _surfaceWrapper(
                context: context,
                t: t,
                child: (decorPacks.isEmpty && !showGingerDownloadRow)
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Chưa cài gói Đồ họa 3D hoặc Trang Trí Lễ Hội nào.',
                          style: TextStyle(fontSize: 13, color: t.textSecondary),
                        ),
                      )
                    : Column(
                        children: [
                          for (int i = 0; i < decorPacks.length; i++) ...[
                            Builder(
                              builder: (_) {
                                final pack = decorPacks[i];
                                final isOn = activeDecors.containsKey(pack.pluginId);
                                final catalogEntry = _findCatalogEntry(pack.pluginId);
                                final hasUpdate = catalogEntry != null &&
                                    PluginRegistryService.compareSemver(
                                          catalogEntry.version,
                                          pack.activeVersion,
                                        ) >
                                        0 &&
                                    _registry?.findRevocation(
                                          catalogEntry.id,
                                          catalogEntry.version,
                                        ) ==
                                        null;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      _pluginArtwork(t, pack.pluginId, size: 40, radius: 11),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              pack.name,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w600,
                                                color: t.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              PluginCatalogMeta.forId(pack.pluginId).shortTagline,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 12, color: t.textTertiary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (hasUpdate)
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _installFromCatalog(
                                                    catalogEntry,
                                                    existing: pack,
                                                  ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: t.income,
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                            minimumSize: const Size(0, 36),
                                          ),
                                          child: const Text(
                                            'Cập nhật',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      Switch.adaptive(
                                        value: isOn,
                                        activeColor: t.accent,
                                        onChanged: (next) async {
                                          try {
                                            await AssetPackRuntime.toggleDecorationPack(
                                              pack,
                                              enable: next,
                                              manager: _manager,
                                            );
                                            if (mounted) setState(() {});
                                          } catch (e) {
                                            if (mounted) {
                                              _showToast('Không thể đổi trạng thái: $e');
                                            }
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (i < decorPacks.length - 1 || showGingerDownloadRow)
                              Divider(
                                height: 0.75,
                                thickness: 0.75,
                                indent: 66,
                                color: t.borderSubtle,
                              ),
                          ],
                          if (showGingerDownloadRow)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  _pluginArtwork(t, kPluginIdGingerCat, size: 40, radius: 11),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Mèo GINGER',
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                            color: t.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          installedGinger != null
                                              ? 'Thiếu tệp trên máy — kết nối mạng để tải lại.'
                                              : 'Đã mở khóa — kết nối mạng để tải gói về máy.',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 12, color: t.textTertiary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _downloadUnlockedGingerCat(
                                              existing: installedGinger,
                                            ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: t.accent,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      minimumSize: const Size(0, 36),
                                    ),
                                    child: Text(
                                      installedGinger != null ? 'Tải lại' : 'Tải gói',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (kDebugMode)
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () async {
                                              setState(() => _busy = true);
                                              try {
                                                final res =
                                                    await GingerCatUnlockService(
                                                  manager: _manager,
                                                  registryService:
                                                      PluginRegistryService(),
                                                ).installDebugBundledV110();
                                                await _refresh(
                                                  runReconcile: false,
                                                  fetchCatalog: false,
                                                );
                                                if (mounted) {
                                                  _showToast(
                                                    res.message ??
                                                        'Đã cài Mèo GINGER v1.1.0 cục bộ (Debug).',
                                                  );
                                                }
                                              } finally {
                                                if (mounted) {
                                                  setState(() => _busy = false);
                                                }
                                              }
                                            },
                                      style: TextButton.styleFrom(
                                        foregroundColor: t.textSecondary,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        minimumSize: const Size(0, 36),
                                      ),
                                      child: const Text(
                                        'Cài cục bộ',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              sectionExploreLink('Khám phá Đồ họa & Trang trí', PluginStoreCategory.decor),
            ],
          );
        },
      ),
    ];
  }

  Widget _buildCatalogRow(
    BuildContext context,
    PluginThemeSnapshot t,
    OfficialPluginEntry entry,
  ) {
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

    final bool showInstallAction =
        !isRevoked && (!isInstalled || hasUpdate || isMissing);
    final bool isAssetPack = PluginCatalogMeta.isAssetPackId(entry.id);
    final bool isActivePack =
        isInstalled && AssetPackRuntime.isPluginActive(entry.id);
    final String buttonLabel = hasUpdate
        ? 'Cập nhật'
        : isMissing
            ? 'Cài lại'
            : isRevoked
                ? 'Đã khóa'
                : isInstalled
                    ? (isAssetPack
                        ? (isActivePack ? 'Đang dùng' : 'Bật')
                        : 'Mở')
                    : 'Cài';

    final String subtitle = entry.description.isNotEmpty
        ? entry.description
        : PluginCatalogMeta.forId(entry.id).shortTagline;

    return InkWell(
      onTap: isRevoked
          ? null
          : () => showInstallAction
              ? _installFromCatalog(entry, existing: existing)
              : _showInstalledInfoSheet(existing!),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            _pluginArtwork(t, entry.id, size: 52, radius: 14),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.15,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: t.textSecondary,
                      height: 1.38,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 34,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isRevoked
                      ? t.bgElevated
                      : (showInstallAction ? t.pillBg : t.bgElevated),
                  foregroundColor: isRevoked
                      ? t.expense
                      : (showInstallAction ? t.pillFg : t.textPrimary),
                  elevation: 0,
                  minimumSize: const Size(58, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  side: (!showInstallAction && !isRevoked)
                      ? BorderSide(color: t.borderSubtle)
                      : BorderSide.none,
                ),
                onPressed: (_busy || isRevoked)
                    ? null
                    : showInstallAction
                        ? () => _installFromCatalog(entry, existing: existing)
                        : (existing != null && existing.enabled
                            ? () => _openPlugin(existing)
                            : null),
                child: Text(
                  buttonLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
