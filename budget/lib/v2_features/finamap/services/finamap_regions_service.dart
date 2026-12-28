import 'dart:convert';
import 'dart:io';

import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;

/// Loads the 34 Vietnam provinces (Decision 19/2025/QĐ-TTg, effective 01/07/2025)
/// and world countries list from the active installed FinaMap `.ezplugin` directory.
class FinaMapRegionsService {
  FinaMapRegionsService._();

  static List<FinaMapRegionInfo>? _cachedProvinces;
  static List<FinaMapRegionInfo>? _cachedCountries;

  static void clearCache() {
    _cachedProvinces = null;
    _cachedCountries = null;
  }

  static Future<List<FinaMapRegionInfo>> loadVnProvinces({
    String? overrideDirPath,
    String? rawJsonOverride,
  }) async {
    if (overrideDirPath == null &&
        rawJsonOverride == null &&
        _cachedProvinces != null) {
      return _cachedProvinces!;
    }
    String? raw = rawJsonOverride;
    if (raw == null) {
      final dirPath =
          overrideDirPath ?? FinaMapRuntime.instance.state.value.versionDirPath;
      if (dirPath != null && dirPath.isNotEmpty) {
        final f = File(p.join(dirPath, 'vn_34_provinces_qd19_2025.json'));
        if (await f.exists()) {
          raw = await f.readAsString();
        }
      }
    }
    if (raw == null) {
      try {
        raw = await rootBundle
            .loadString('plugin_samples/fina_map/vn_34_provinces_qd19_2025.json');
      } catch (_) {}
    }
    if (raw == null) return const [];
    final list = parseRegionsJson(raw, type: 'vn_province');
    if (overrideDirPath == null && rawJsonOverride == null && list.isNotEmpty) {
      _cachedProvinces = list;
    }
    return list;
  }

  static Future<List<FinaMapRegionInfo>> loadWorldCountries({
    String? overrideDirPath,
    String? rawJsonOverride,
  }) async {
    if (overrideDirPath == null &&
        rawJsonOverride == null &&
        _cachedCountries != null) {
      return _cachedCountries!;
    }
    String? raw = rawJsonOverride;
    if (raw == null) {
      final dirPath =
          overrideDirPath ?? FinaMapRuntime.instance.state.value.versionDirPath;
      if (dirPath != null && dirPath.isNotEmpty) {
        final f = File(p.join(dirPath, 'world_countries.json'));
        if (await f.exists()) {
          raw = await f.readAsString();
        }
      }
    }
    if (raw == null) {
      try {
        raw = await rootBundle
            .loadString('plugin_samples/fina_map/world_countries.json');
      } catch (_) {}
    }
    if (raw == null) return const [];
    final list = parseRegionsJson(raw, type: 'country');
    if (overrideDirPath == null && rawJsonOverride == null && list.isNotEmpty) {
      _cachedCountries = list;
    }
    return list;
  }

  static List<FinaMapRegionInfo> parseRegionsJson(
    String rawJson, {
    required String type,
  }) {
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      final rawList = decoded['regions'];
      if (rawList is! List) return const [];
      return rawList
          .whereType<Map>()
          .map((m) => FinaMapRegionInfo(
                code: (m['code'] ?? '').toString(),
                nameVi: (m['nameVi'] ?? '').toString(),
                nameEn: (m['nameEn'] ?? '').toString(),
                group: (m['group'] ?? '').toString(),
                lat: (m['lat'] as num?)?.toDouble() ?? 0.0,
                lng: (m['lng'] as num?)?.toDouble() ?? 0.0,
                type: type,
              ))
          .where((r) => r.code.isNotEmpty && r.nameVi.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}
