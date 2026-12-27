import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'dart:convert';

const String kSettingActiveIconPackId = 'activeIconPackPluginId';
const String kSettingActiveFontPackId = 'activeFontPackPluginId';
const String kDefaultFontFamily = 'Inter';
const String kDefaultMonoFontFamily = 'Inconsolata';

/// Resolved state for the currently active `icon_pack` plugin (max 1 active).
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

  File? resolveImageFile(String rawName) {
    if (!isActive || style != 'images') return null;
    final cleaned = rawName
        .trim()
        .replaceFirst('assets/categories/', '')
        .replaceFirst('assets/pro_3d/', '')
        .replaceFirst('assets/icons/fun/', '');
    final direct = imagePaths[cleaned];
    if (direct != null) {
      final f = File(direct);
      if (f.existsSync()) return f;
    }
    final stem = cleaned.replaceAll('.png', '').replaceAll('.webp', '');
    final byStem = imagePaths[stem] ?? imagePaths['$stem.png'];
    if (byStem != null) {
      final f = File(byStem);
      if (f.existsSync()) return f;
    }
    return null;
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

/// Single source of truth for Icon Pack & Font Pack plugin activation.
/// Enforces mutual exclusion (max 1 icon pack and max 1 font pack active at once),
/// dynamic `FontLoader` loading from extracted plugin directories, and clean
/// fallback to built-in `EzLucide` / `Inter` when disabled or uninstalled.
class AssetPackRuntime {
  AssetPackRuntime._();

  static final ValueNotifier<ActiveIconPackState> activeIconPack =
      ValueNotifier<ActiveIconPackState>(ActiveIconPackState.none);

  static final ValueNotifier<ActiveFontPackState> activeFontPack =
      ValueNotifier<ActiveFontPackState>(ActiveFontPackState.defaultInter);

  static final Set<String> _loadedFontFamilies = <String>{};

  static String get effectiveFontFamily =>
      activeFontPack.value.effectiveFontFamily;

  static Future<void> restoreFromSettings({
    required FinanceDatabase db,
    required PluginManager manager,
  }) async {
    final iconId = (appStateSettings[kSettingActiveIconPackId] as String?)?.trim();
    if (iconId != null && iconId.isNotEmpty) {
      final row = await db.getInstalledPlugin(iconId);
      if (row != null && row.enabled && row.installState != 'missing_files') {
        try {
          await activateIconPack(row, manager: manager, persistSetting: false);
        } catch (_) {
          await deactivateIconPack(persistSetting: true);
        }
      } else {
        activeIconPack.value = ActiveIconPackState.none;
      }
    } else {
      activeIconPack.value = ActiveIconPackState.none;
    }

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
    final Map<String, String> imageMap = <String, String>{};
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
    }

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
      await _recordAssetPackPrefsSafe();
    }
  }

  static Future<void> deactivateFontPack({bool persistSetting = true}) async {
    activeFontPack.value = ActiveFontPackState.defaultInter;
    if (persistSetting) {
      await updateSettings(
        kSettingActiveFontPackId,
        '',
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
      );
    } catch (_) {
      // Ignore in isolated unit tests without global database initialization.
    }
  }

  static Future<void> handlePluginUninstalled(String pluginId) async {
    if (activeIconPack.value.pluginId == pluginId) {
      await deactivateIconPack(persistSetting: true);
    }
    if (activeFontPack.value.pluginId == pluginId) {
      await deactivateFontPack(persistSetting: true);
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
