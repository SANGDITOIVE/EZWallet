import 'dart:convert';
import 'dart:io';

import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/classic_icon_mapping.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

const String kSettingActiveIconPackId = 'activeIconPackPluginId';
const String kSettingActiveFontPackId = 'activeFontPackPluginId';
const String kSettingActiveDecorPackIds = 'activeDecorPackPluginIds';
const String kSettingGingerCatUnlocked = 'gingerCatUnlocked';
const String kDefaultFontFamily = 'Inter';
const String kDefaultMonoFontFamily = 'Inconsolata';

const String kPluginIdPro3d = 'icon-pack-pro-3d';
const String kPluginIdFestiveFun = 'icon-pack-festive-fun';
const String kPluginIdClassicColor = 'icon-pack-classic-color';
const String kPluginIdMaterialSymbols = 'icon-pack-material-symbols';
const String kPluginIdGingerCat = 'decor-ginger-cat';

/// Functional role of an asset pack plugin for mutual-exclusion rules.
enum AssetPackRole {
  categoryIcons, // Hard max 1 active at a time
  pro3d, // Independent toggleable overlay
  festive, // Independent toggleable decoration
  gingerCat, // Independent hidden decorative Easter egg
  font, // Max 1 active at a time
  other,
}

bool isDecorationPackRole(AssetPackRole role) =>
    role == AssetPackRole.pro3d ||
    role == AssetPackRole.festive ||
    role == AssetPackRole.gingerCat;

AssetPackRole classifyPackRole(String pluginId, PluginKind kind) {
  if (pluginId == kPluginIdPro3d) return AssetPackRole.pro3d;
  if (pluginId == kPluginIdFestiveFun) return AssetPackRole.festive;
  if (pluginId == kPluginIdGingerCat) return AssetPackRole.gingerCat;
  if (kind == PluginKind.iconPack) return AssetPackRole.categoryIcons;
  if (kind == PluginKind.fontPack) return AssetPackRole.font;
  return AssetPackRole.other;
}

/// Resolved state for an independent decoration / graphic pack
/// (e.g. `icon-pack-pro-3d`, `icon-pack-festive-fun`).
@immutable
class ActiveDecorationPackState {
  final String pluginId;
  final String name;
  final String version;
  final AssetPackRole role;
  final String versionDirPath;
  final Map<String, String> imagePaths; // filename or stem -> absolute file path

  const ActiveDecorationPackState({
    required this.pluginId,
    required this.name,
    required this.version,
    required this.role,
    required this.versionDirPath,
    this.imagePaths = const <String, String>{},
  });

  File? resolveImageFile(String rawName) {
    final cleaned = rawName
        .trim()
        .replaceFirst('assets/categories/', '')
        .replaceFirst('assets/pro_3d/', '')
        .replaceFirst('assets/icons/fun/', '')
        .replaceFirst('poses/', '');
    final direct = imagePaths[cleaned];
    if (direct != null) {
      final f = File(direct);
      if (f.existsSync()) return f;
    }
    final stem = cleaned.replaceAll('.png', '').replaceAll('.webp', '');
    final byStem =
        imagePaths[stem] ?? imagePaths['$stem.png'] ?? imagePaths['$stem.webp'];
    if (byStem != null) {
      final f = File(byStem);
      if (f.existsSync()) return f;
    }
    return null;
  }
}

/// Resolved state for the currently active category `icon_pack` plugin (hard max 1 active).
/// When `null` / `pluginId == null`, the entire app uses built-in monochrome `EzLucide`.
@immutable
class ActiveIconPackState {
  final String? pluginId;
  final String? name;
  final String? version;
  final String? style; // 'font' | 'images'
  final String? fontFamily;
  final String? versionDirPath;
  final Map<String, int> glyphCodepoints; // semantic/category id -> codepoint
  final Map<String, String> imagePaths; // category stem/id -> absolute file path

  const ActiveIconPackState({
    this.pluginId,
    this.name,
    this.version,
    this.style,
    this.fontFamily,
    this.versionDirPath,
    this.glyphCodepoints = const <String, int>{},
    this.imagePaths = const <String, String>{},
  });

  static const ActiveIconPackState none = ActiveIconPackState();

  bool get isActive => pluginId != null && pluginId!.isNotEmpty;

  /// Returns the Unicode codepoint for a font-based icon pack glyph.
  /// Avoids non-constant `IconData(...)` construction so Flutter's release
  /// icon tree-shaker remains fully enabled.
  int? resolveFontCodepoint(String id) {
    if (!isActive || style != 'font' || fontFamily == null) return null;
    return glyphCodepoints[id];
  }

  /// Resolves a font codepoint for any category iconName / categoryName using
  /// unified semantic ID normalization (`CategoryIconResolver.normalizeId`).
  int? resolveCategoryFontCodepoint({
    String? iconName,
    String? categoryName,
    bool isIncome = false,
    bool isLoan = false,
    bool isGoal = false,
  }) {
    if (!isActive || style != 'font' || fontFamily == null) return null;
    final String normalized = CategoryIconResolver.normalizeId(
      iconName,
      categoryName: categoryName,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
    );
    final int? direct = glyphCodepoints[normalized];
    if (direct != null) return direct;

    final String suggested = CategoryIconResolver.normalizeId(
      null,
      categoryName: categoryName,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
    );
    return glyphCodepoints[suggested] ??
        glyphCodepoints[isIncome ? 'income' : 'other'];
  }

  File? resolveImageFile(String rawName) {
    if (!isActive || style != 'images') return null;
    final cleaned = rawName
        .trim()
        .replaceFirst('assets/categories/', '')
        .replaceFirst('assets/pro_3d/', '')
        .replaceFirst('assets/icons/fun/', '')
        .replaceFirst('poses/', '');
    final direct = imagePaths[cleaned];
    if (direct != null) {
      final f = File(direct);
      if (f.existsSync()) return f;
    }
    final stem = cleaned.replaceAll('.png', '').replaceAll('.webp', '');
    final byStem =
        imagePaths[stem] ?? imagePaths['$stem.png'] ?? imagePaths['$stem.webp'];
    if (byStem != null) {
      final f = File(byStem);
      if (f.existsSync()) return f;
    }
    return null;
  }

  /// Resolves a classic-color / image icon pack file for ANY category,
  /// supporting legacy PNG names (`cutlery.png`), modern `mi:<id>` vector IDs,
  /// bare semantic IDs, and Vietnamese/English category name fallback.
  File? resolveCategoryImageFile({
    String? iconName,
    String? categoryName,
    bool isIncome = false,
    bool isLoan = false,
    bool isGoal = false,
  }) {
    if (!isActive || style != 'images') return null;

    if (iconName != null && iconName.trim().isNotEmpty) {
      final direct = resolveImageFile(iconName);
      if (direct != null) return direct;
    }

    final String normalized = CategoryIconResolver.normalizeId(
      iconName,
      categoryName: categoryName,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
    );
    final String? mappedStem = kSemanticToClassicColorPng[normalized];
    if (mappedStem != null) {
      final mapped = resolveImageFile(mappedStem);
      if (mapped != null) return mapped;
    }

    final directNormalized = resolveImageFile(normalized);
    if (directNormalized != null) return directNormalized;

    final String suggested = CategoryIconResolver.normalizeId(
      null,
      categoryName: categoryName,
      isIncome: isIncome,
      isLoan: isLoan,
      isGoal: isGoal,
    );
    final String? suggestedStem = kSemanticToClassicColorPng[suggested];
    if (suggestedStem != null) {
      final fallback = resolveImageFile(suggestedStem);
      if (fallback != null) return fallback;
    }

    final String groupStem =
        kSemanticToClassicColorPng[isIncome ? 'income' : 'other'] ?? 'box';
    return resolveImageFile(groupStem);
  }
}

/// Resolved state for the currently active `font_pack` plugin (max 1 active).
/// When inactive, `effectiveFontFamily` is always `'Inter'`.
@immutable
class ActiveFontPackState {
  final String? pluginId;
  final String? name;
  final String? version;
  final String effectiveFontFamily;

  const ActiveFontPackState({
    this.pluginId,
    this.name,
    this.version,
    this.effectiveFontFamily = kDefaultFontFamily,
  });

  static const ActiveFontPackState defaultInter = ActiveFontPackState();

  bool get isCustomActive =>
      pluginId != null &&
      pluginId!.isNotEmpty &&
      effectiveFontFamily != kDefaultFontFamily;
}

/// Single source of truth for Icon Pack, Font Pack & Decoration Pack activation.
/// - Category Icon Packs (`icon-pack-classic-color`, `icon-pack-material-symbols`): HARD max 1 active.
/// - Font Packs (`font-pack-*`): max 1 active.
/// - Decorations/Graphics (`icon-pack-pro-3d`, `icon-pack-festive-fun`): independent toggles,
///   can be combined/merged with a compatibility warning surfaced by `hasCombinedVisualOverlays`.
class AssetPackRuntime {
  AssetPackRuntime._();

  static final ValueNotifier<ActiveIconPackState> activeIconPack =
      ValueNotifier<ActiveIconPackState>(ActiveIconPackState.none);

  static final ValueNotifier<ActiveFontPackState> activeFontPack =
      ValueNotifier<ActiveFontPackState>(ActiveFontPackState.defaultInter);

  static final ValueNotifier<Map<String, ActiveDecorationPackState>>
      activeDecorations = ValueNotifier<Map<String, ActiveDecorationPackState>>(
    const <String, ActiveDecorationPackState>{},
  );

  static final ValueNotifier<bool> gingerCatUnlocked =
      ValueNotifier<bool>(false);

  static final Set<String> _loadedFontFamilies = <String>{};

  static String get effectiveFontFamily =>
      activeFontPack.value.effectiveFontFamily;

  static bool get isPro3dActive =>
      activeDecorations.value.containsKey(kPluginIdPro3d);

  static bool get isFestiveActive =>
      activeDecorations.value.containsKey(kPluginIdFestiveFun);

  static bool get isGingerCatActive =>
      activeDecorations.value.containsKey(kPluginIdGingerCat);

  static bool get isGingerCatUnlocked =>
      appStateSettings[kSettingGingerCatUnlocked] == true ||
      gingerCatUnlocked.value;

  static bool isPluginActive(String pluginId) {
    if (activeIconPack.value.pluginId == pluginId) return true;
    if (activeFontPack.value.pluginId == pluginId) return true;
    if (activeDecorations.value.containsKey(pluginId)) return true;
    return false;
  }

  static int get _visualOverlayDecorCount => activeDecorations.value.keys
      .where((id) => id != kPluginIdGingerCat)
      .length;

  /// True when multiple decoration overlays are combined or a decoration overlay
  /// is merged on top of a custom category icon pack.
  /// `decor-ginger-cat` is intentionally excluded from triggering this warning.
  static bool get hasCombinedVisualOverlays =>
      _visualOverlayDecorCount >= 2 ||
      (_visualOverlayDecorCount > 0 && activeIconPack.value.isActive);

  static Future<void> markGingerCatUnlocked({
    bool persistSetting = true,
  }) async {
    appStateSettings[kSettingGingerCatUnlocked] = true;
    gingerCatUnlocked.value = true;
    if (persistSetting) {
      try {
        await updateSettings(
          kSettingGingerCatUnlocked,
          true,
          updateGlobalState: false,
        );
      } catch (_) {
        // Safe in headless unit tests where SharedPreferences isn't initialized.
      }
      await _recordAssetPackPrefsSafe();
    }
  }

  static File? resolvePro3dImage(String rawName) {
    final pack = activeDecorations.value[kPluginIdPro3d];
    if (pack == null) return null;
    return pack.resolveImageFile(rawName);
  }

  static File? resolveFestiveImage(String rawName) {
    final pack = activeDecorations.value[kPluginIdFestiveFun];
    if (pack == null) return null;
    return pack.resolveImageFile(rawName);
  }

  static File? resolveGingerCatImage(String rawName) {
    final pack = activeDecorations.value[kPluginIdGingerCat];
    if (pack == null) return null;
    return pack.resolveImageFile(rawName);
  }

  static List<String> _parseDecorIds(Object? raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final str = (raw?.toString() ?? '').trim();
    if (str.isEmpty) return const <String>[];
    return str
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static Future<void> restoreFromSettings({
    required FinanceDatabase db,
    required PluginManager manager,
  }) async {
    gingerCatUnlocked.value =
        appStateSettings[kSettingGingerCatUnlocked] == true;

    final List<String> decorIds =
        _parseDecorIds(appStateSettings[kSettingActiveDecorPackIds]).toList();

    final iconId = (appStateSettings[kSettingActiveIconPackId] as String?)?.trim();
    if (iconId != null && iconId.isNotEmpty) {
      final row = await db.getInstalledPlugin(iconId);
      if (row != null && row.enabled && row.installState != 'missing_files') {
        final role = classifyPackRole(row.pluginId, PluginKind.iconPack);
        if (isDecorationPackRole(role)) {
          // Migrate legacy single-slot selection into independent decoration map.
          if (!decorIds.contains(row.pluginId)) {
            decorIds.add(row.pluginId);
          }
          activeIconPack.value = ActiveIconPackState.none;
          await updateSettings(
            kSettingActiveIconPackId,
            '',
            updateGlobalState: true,
          );
        } else {
          try {
            await activateIconPack(row, manager: manager, persistSetting: false);
          } catch (_) {
            await deactivateIconPack(persistSetting: true);
          }
        }
      } else {
        activeIconPack.value = ActiveIconPackState.none;
      }
    } else {
      activeIconPack.value = ActiveIconPackState.none;
    }

    final Map<String, ActiveDecorationPackState> restoredDecors =
        <String, ActiveDecorationPackState>{};
    for (final id in decorIds.toSet()) {
      final row = await db.getInstalledPlugin(id);
      if (row == null || !row.enabled || row.installState == 'missing_files') {
        continue;
      }
      try {
        final state = await _loadDecorationPackState(row, manager: manager);
        restoredDecors[id] = state;
      } catch (_) {
        // Ignore broken/missing decoration pack on boot.
      }
    }
    activeDecorations.value = Map.unmodifiable(restoredDecors);

    final fontId = (appStateSettings[kSettingActiveFontPackId] as String?)?.trim();
    if (fontId != null && fontId.isNotEmpty) {
      final row = await db.getInstalledPlugin(fontId);
      if (row != null && row.enabled && row.installState != 'missing_files') {
        try {
          await activateFontPack(row, manager: manager, persistSetting: false);
        } catch (_) {
          await deactivateFontPack(persistSetting: true);
        }
      } else {
        activeFontPack.value = ActiveFontPackState.defaultInter;
      }
    } else {
      activeFontPack.value = ActiveFontPackState.defaultInter;
    }
  }

  static Future<ActiveDecorationPackState> _loadDecorationPackState(
    InstalledPlugin plugin, {
    required PluginManager manager,
  }) async {
    final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
    final role = classifyPackRole(plugin.pluginId, manifest.kind);
    final rootDir = await manager.getRootDir();
    final versionDir =
        Directory(p.join(rootDir.path, plugin.pluginId, plugin.activeVersion));
    if (!await versionDir.exists()) {
      throw const PluginInstallException(
        'MISSING_PACK_FILES',
        'Không tìm thấy tệp của gói trang trí trên thiết bị.',
      );
    }

    final Map<String, String> imageMap = await _scanPackImages(
      versionDir: versionDir,
      manifest: manifest,
    );

    return ActiveDecorationPackState(
      pluginId: plugin.pluginId,
      name: plugin.name,
      version: plugin.activeVersion,
      role: role,
      versionDirPath: versionDir.path,
      imagePaths: Map.unmodifiable(imageMap),
    );
  }

  static Future<Map<String, String>> _scanPackImages({
    required Directory versionDir,
    required PluginManifest manifest,
  }) async {
    final Map<String, String> imageMap = <String, String>{};
    final mappingRel = (manifest.pack['mappingFile'] as String?) ?? manifest.entry;
    final mappingFile = File(p.join(versionDir.path, mappingRel));
    Map<String, dynamic> packJson = const {};
    if (await mappingFile.exists()) {
      final decoded = jsonDecode(await mappingFile.readAsString());
      if (decoded is Map) {
        packJson = Map<String, dynamic>.from(decoded);
      }
    }

    final assetDirRel = (manifest.pack['assetDir'] as String?)?.trim() ?? 'icons';
    final assetDir = Directory(p.join(versionDir.path, assetDirRel));
    if (await assetDir.exists()) {
      await for (final entity in assetDir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        final stem = p.basenameWithoutExtension(entity.path);
        imageMap[name] = entity.path;
        imageMap[stem] = entity.path;
      }
    }
    final iconsMap = packJson['icons'];
    if (iconsMap is Map) {
      for (final entry in iconsMap.entries) {
        final val = entry.value?.toString();
        if (val != null && val.isNotEmpty) {
          final candidate = File(p.join(versionDir.path, val));
          if (await candidate.exists()) {
            imageMap[entry.key.toString()] = candidate.path;
          }
        }
      }
    }
    final posesMap = packJson['poses'];
    if (posesMap is Map) {
      for (final entry in posesMap.entries) {
        final val = entry.value?.toString();
        if (val != null && val.isNotEmpty) {
          final candidate = File(p.join(versionDir.path, val));
          if (await candidate.exists()) {
            imageMap[entry.key.toString()] = candidate.path;
          }
        }
      }
    }
    return imageMap;
  }

  static Future<void> toggleDecorationPack(
    InstalledPlugin plugin, {
    required bool enable,
    required PluginManager manager,
    bool persistSetting = true,
  }) async {
    final next = Map<String, ActiveDecorationPackState>.from(
      activeDecorations.value,
    );
    if (enable) {
      next[plugin.pluginId] =
          await _loadDecorationPackState(plugin, manager: manager);
    } else {
      next.remove(plugin.pluginId);
    }
    activeDecorations.value = Map.unmodifiable(next);

    if (persistSetting) {
      final sortedIds = next.keys.toList()..sort();
      await updateSettings(
        kSettingActiveDecorPackIds,
        sortedIds.join(','),
        updateGlobalState: true,
      );
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> activateIconPack(
    InstalledPlugin plugin, {
    required PluginManager manager,
    bool persistSetting = true,
  }) async {
    final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
    if (manifest.kind != PluginKind.iconPack) {
      throw const PluginInstallException(
        'WRONG_PLUGIN_KIND',
        'Tiện ích này không phải gói icon.',
      );
    }
    final role = classifyPackRole(plugin.pluginId, manifest.kind);
    if (isDecorationPackRole(role)) {
      await toggleDecorationPack(
        plugin,
        enable: true,
        manager: manager,
        persistSetting: persistSetting,
      );
      return;
    }

    final rootDir = await manager.getRootDir();
    final versionDir =
        Directory(p.join(rootDir.path, plugin.pluginId, plugin.activeVersion));
    if (!await versionDir.exists()) {
      throw const PluginInstallException(
        'MISSING_PACK_FILES',
        'Không tìm thấy tệp của gói icon trên thiết bị.',
      );
    }

    final style = (manifest.pack['style'] as String?) ?? 'images';
    final Map<String, int> glyphMap = <String, int>{};
    Map<String, String> imageMap = <String, String>{};
    String? loadedFamily;

    final mappingRel = (manifest.pack['mappingFile'] as String?) ?? manifest.entry;
    final mappingFile = File(p.join(versionDir.path, mappingRel));
    Map<String, dynamic> packJson = const {};
    if (await mappingFile.exists()) {
      final decoded = jsonDecode(await mappingFile.readAsString());
      if (decoded is Map) {
        packJson = Map<String, dynamic>.from(decoded);
      }
    }

    if (style == 'font') {
      final family = (manifest.pack['fontFamily'] as String?)?.trim() ??
          'EzPack_${plugin.pluginId}';
      final fontRel = (manifest.pack['fontFile'] as String?)?.trim();
      if (fontRel == null || fontRel.isEmpty) {
        throw const PluginInstallException(
          'MISSING_PACK_ASSET',
          'Gói icon font thiếu đường dẫn fontFile.',
        );
      }
      final fontFile = File(p.join(versionDir.path, fontRel));
      if (!await fontFile.exists()) {
        throw PluginInstallException(
          'MISSING_PACK_ASSET',
          'Không tìm thấy tệp font icon $fontRel.',
        );
      }
      await _loadFontFamilyOnce(family, [fontFile]);
      loadedFamily = family;
      final glyphs = packJson['glyphs'];
      if (glyphs is Map) {
        for (final entry in glyphs.entries) {
          final v = entry.value;
          if (v is int) {
            glyphMap[entry.key.toString()] = v;
          } else if (v is String) {
            final parsed = int.tryParse(v.replaceFirst('0x', ''), radix: 16) ??
                int.tryParse(v);
            if (parsed != null) glyphMap[entry.key.toString()] = parsed;
          }
        }
      }
    } else {
      imageMap = await _scanPackImages(
        versionDir: versionDir,
        manifest: manifest,
      );
    }

    // Hard mutual exclusion: replaces any previously active category icon pack.
    activeIconPack.value = ActiveIconPackState(
      pluginId: plugin.pluginId,
      name: plugin.name,
      version: plugin.activeVersion,
      style: style,
      fontFamily: loadedFamily,
      versionDirPath: versionDir.path,
      glyphCodepoints: Map.unmodifiable(glyphMap),
      imagePaths: Map.unmodifiable(imageMap),
    );

    if (persistSetting) {
      await updateSettings(
        kSettingActiveIconPackId,
        plugin.pluginId,
        updateGlobalState: true,
      );
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> deactivateIconPack({bool persistSetting = true}) async {
    activeIconPack.value = ActiveIconPackState.none;
    if (persistSetting) {
      await updateSettings(
        kSettingActiveIconPackId,
        '',
        updateGlobalState: true,
      );
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> activateFontPack(
    InstalledPlugin plugin, {
    required PluginManager manager,
    bool persistSetting = true,
  }) async {
    final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
    if (manifest.kind != PluginKind.fontPack) {
      throw const PluginInstallException(
        'WRONG_PLUGIN_KIND',
        'Tiện ích này không phải gói font.',
      );
    }
    final rootDir = await manager.getRootDir();
    final versionDir =
        Directory(p.join(rootDir.path, plugin.pluginId, plugin.activeVersion));
    final family = (manifest.pack['fontFamily'] as String?)?.trim() ??
        'EzFont_${plugin.pluginId}';
    final regularRel = (manifest.pack['regular'] as String?)?.trim();
    final boldRel = (manifest.pack['bold'] as String?)?.trim();

    final files = <File>[];
    if (regularRel != null && regularRel.isNotEmpty) {
      final f = File(p.join(versionDir.path, regularRel));
      if (!await f.exists()) {
        throw PluginInstallException(
          'MISSING_PACK_ASSET',
          'Không tìm thấy tệp font thường ($regularRel).',
        );
      }
      files.add(f);
    }
    if (boldRel != null && boldRel.isNotEmpty) {
      final f = File(p.join(versionDir.path, boldRel));
      if (await f.exists()) files.add(f);
    }
    if (files.isEmpty) {
      throw const PluginInstallException(
        'MISSING_PACK_ASSET',
        'Gói font không chứa tệp .ttf/.otf nào.',
      );
    }

    await _loadFontFamilyOnce(family, files);

    activeFontPack.value = ActiveFontPackState(
      pluginId: plugin.pluginId,
      name: plugin.name,
      version: plugin.activeVersion,
      effectiveFontFamily: family,
    );

    if (persistSetting) {
      await updateSettings(
        kSettingActiveFontPackId,
        plugin.pluginId,
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
      await updateSettings(
        'font',
        family,
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> deactivateFontPack({
    bool persistSetting = true,
    String fallbackFont = kDefaultFontFamily,
  }) async {
    activeFontPack.value = ActiveFontPackState.defaultInter;
    if (persistSetting) {
      await updateSettings(
        kSettingActiveFontPackId,
        '',
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
      await updateSettings(
        'font',
        fallbackFont,
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> _recordAssetPackPrefsSafe() async {
    try {
      await V2ChangelogRecorder.recordAssetPackPrefsUpsert(
        database,
        activeIconPackId: activeIconPack.value.pluginId ?? '',
        activeFontPackId: activeFontPack.value.pluginId ?? '',
        activeDecorPackIds: activeDecorations.value.keys.toList()..sort(),
        gingerCatUnlocked: isGingerCatUnlocked,
      );
    } catch (_) {
      // Ignore in isolated unit tests without global database initialization.
    }
  }

  static Future<void> reloadInstalledPackIfActive(
    InstalledPlugin plugin, {
    required PluginManager manager,
  }) async {
    final manifest = PluginManifest.fromJsonString(plugin.manifestJson);
    final role = classifyPackRole(plugin.pluginId, manifest.kind);
    if (isDecorationPackRole(role)) {
      if (activeDecorations.value.containsKey(plugin.pluginId)) {
        await toggleDecorationPack(
          plugin,
          enable: true,
          manager: manager,
          persistSetting: false,
        );
      }
      return;
    }
    if (manifest.kind == PluginKind.iconPack &&
        activeIconPack.value.pluginId == plugin.pluginId) {
      await activateIconPack(plugin, manager: manager, persistSetting: false);
      return;
    }
    if (manifest.kind == PluginKind.fontPack &&
        activeFontPack.value.pluginId == plugin.pluginId) {
      await activateFontPack(plugin, manager: manager, persistSetting: false);
    }
  }

  static Future<void> handlePluginUninstalled(String pluginId) async {
    if (activeIconPack.value.pluginId == pluginId) {
      await deactivateIconPack(persistSetting: true);
    }
    if (activeFontPack.value.pluginId == pluginId) {
      await deactivateFontPack(persistSetting: true);
    }
    if (activeDecorations.value.containsKey(pluginId)) {
      final next = Map<String, ActiveDecorationPackState>.from(
        activeDecorations.value,
      )..remove(pluginId);
      activeDecorations.value = Map.unmodifiable(next);
      final sortedIds = next.keys.toList()..sort();
      await updateSettings(
        kSettingActiveDecorPackIds,
        sortedIds.join(','),
        updateGlobalState: true,
      );
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> _loadFontFamilyOnce(
    String family,
    List<File> fontFiles,
  ) async {
    if (_loadedFontFamilies.contains(family)) return;
    final loader = FontLoader(family);
    for (final file in fontFiles) {
      final bytes = await file.readAsBytes();
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
    _loadedFontFamilies.add(family);
  }
}

final activeIconPackProvider =
    Provider<ValueListenable<ActiveIconPackState>>((_) {
  return AssetPackRuntime.activeIconPack;
});

final activeFontPackProvider =
    Provider<ValueListenable<ActiveFontPackState>>((_) {
  return AssetPackRuntime.activeFontPack;
});

final activeDecorationsProvider =
    Provider<ValueListenable<Map<String, ActiveDecorationPackState>>>((_) {
  return AssetPackRuntime.activeDecorations;
});
