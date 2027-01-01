import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

const int kMaxPluginArchiveBytes = 10 * 1024 * 1024; // 10 MB compressed (asset packs)
const int kMaxPluginUncompressedBytes = 5 * 1024 * 1024; // 5 MB default (app/font_pack)
const int kMaxIconPackUncompressedBytes = 10 * 1024 * 1024; // 10 MB for icon_pack
const int kMaxPluginFileCount = 50; // default (app/font_pack)
const int kMaxIconPackFileCount = 400; // for icon_pack
const int kMaxPluginSingleFileBytes = 2 * 1024 * 1024; // 2 MB per file
const Set<String> kAllowedAssetPackExtensions = {
  '.ttf',
  '.otf',
  '.png',
  '.webp',
  '.svg',
  '.json',
};

class ValidatedPluginPackage {
  final PluginManifest manifest;

  /// Normalized forward-slash relative path -> file bytes.
  final Map<String, Uint8List> files;

  /// Deterministic SHA-256 hash over sorted `<relPath>:<fileSha256>\n` entries.
  final String packageSha256;

  const ValidatedPluginPackage({
    required this.manifest,
    required this.files,
    required this.packageSha256,
  });
}

class PluginPackageValidator {
  /// Validates a `.ezplugin` ZIP archive against size, Zip-Slip, symlink,
  /// manifest schema, and Phase 0 sandbox rules.
  static ValidatedPluginPackage validateZipBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const PluginValidationException(
        'EMPTY_ARCHIVE',
        'Gói plugin rỗng.',
      );
    }
    if (bytes.length > kMaxPluginArchiveBytes) {
      throw PluginValidationException(
        'ARCHIVE_TOO_LARGE',
        'Kích thước gói (${bytes.length} bytes) vượt quá giới hạn $kMaxPluginArchiveBytes bytes.',
      );
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (e) {
      throw PluginValidationException(
        'INVALID_ARCHIVE',
        'Không thể giải nén gói plugin: $e',
      );
    }

    final Map<String, Uint8List> files = {};
    int totalBytes = 0;

    for (final entry in archive) {
      if (!entry.isFile) {
        // Still guard directory entry names against suspicious traversal.
        _validateArchiveEntryName(entry.name, allowTrailingSlash: true);
        continue;
      }

      if (_isSymlink(entry)) {
        throw PluginValidationException(
          'SYMLINK_FORBIDDEN',
          'Gói plugin chứa liên kết tượng trưng (symlink) không được phép: ${entry.name}',
        );
      }

      final normalizedPath = _validateArchiveEntryName(entry.name);

      if (files.containsKey(normalizedPath)) {
        throw PluginValidationException(
          'DUPLICATE_ENTRY',
          'Gói plugin chứa tệp trùng lặp: $normalizedPath',
        );
      }

      if (files.length >= kMaxIconPackFileCount) {
        throw const PluginValidationException(
          'TOO_MANY_FILES',
          'Gói plugin vượt quá giới hạn $kMaxIconPackFileCount tệp.',
        );
      }

      final rawContent = entry.content;
      final Uint8List fileBytes = rawContent is Uint8List
          ? rawContent
          : Uint8List.fromList(rawContent as List<int>);

      if (fileBytes.length > kMaxPluginSingleFileBytes) {
        throw PluginValidationException(
          'FILE_TOO_LARGE',
          'Tệp "$normalizedPath" (${fileBytes.length} bytes) vượt quá giới hạn $kMaxPluginSingleFileBytes bytes.',
        );
      }

      totalBytes += fileBytes.length;
      if (totalBytes > kMaxIconPackUncompressedBytes) {
        throw const PluginValidationException(
          'UNCOMPRESSED_SIZE_EXCEEDED',
          'Tổng dung lượng sau giải nén vượt quá $kMaxIconPackUncompressedBytes bytes.',
        );
      }

      files[normalizedPath] = fileBytes;
    }

    final manifestBytes = files['manifest.json'];
    if (manifestBytes == null) {
      throw const PluginValidationException(
        'MISSING_MANIFEST',
        'Thiếu tệp manifest.json ở thư mục gốc của gói plugin.',
      );
    }

    final String manifestStr;
    try {
      manifestStr = utf8.decode(manifestBytes);
    } catch (e) {
      throw PluginValidationException(
        'INVALID_MANIFEST_ENCODING',
        'manifest.json phải dùng mã hóa UTF-8: $e',
      );
    }

    final manifest = PluginManifest.fromJsonString(manifestStr);

    final int maxFilesForKind = manifest.kind == PluginKind.iconPack
        ? kMaxIconPackFileCount
        : kMaxPluginFileCount;
    final int maxBytesForKind = manifest.kind == PluginKind.iconPack
        ? kMaxIconPackUncompressedBytes
        : kMaxPluginUncompressedBytes;

    if (files.length > maxFilesForKind) {
      throw PluginValidationException(
        'TOO_MANY_FILES',
        'Gói plugin vượt quá giới hạn $maxFilesForKind tệp.',
      );
    }
    if (totalBytes > maxBytesForKind) {
      throw PluginValidationException(
        'UNCOMPRESSED_SIZE_EXCEEDED',
        'Tổng dung lượng sau giải nén vượt quá $maxBytesForKind bytes.',
      );
    }

    if (manifest.kind == PluginKind.app) {
      if (!files.containsKey(manifest.entry)) {
        throw PluginValidationException(
          'MISSING_ENTRY_FILE',
          'Không tìm thấy tệp khởi chạy "${manifest.entry}" trong gói plugin.',
        );
      }
    } else {
      for (final filePath in files.keys) {
        if (filePath == 'manifest.json') continue;
        final ext = p.extension(filePath).toLowerCase();
        if (!kAllowedAssetPackExtensions.contains(ext)) {
          throw PluginValidationException(
            'DISALLOWED_ASSET_EXTENSION',
            'Tệp "$filePath" có định dạng "$ext" không được phép trong gói tài nguyên.',
          );
        }
      }
      if (!files.containsKey(manifest.entry)) {
        throw PluginValidationException(
          'MISSING_ENTRY_FILE',
          'Không tìm thấy tệp mô tả "${manifest.entry}" trong gói tài nguyên.',
        );
      }
      // Validate referenced font/mapping/region files exist inside archive.
      for (final key in const [
        'fontFile',
        'regular',
        'bold',
        'mappingFile',
        'regionsFile',
        'countriesFile',
      ]) {
        final ref = manifest.pack[key];
        if (ref is String && ref.trim().isNotEmpty) {
          final normRef = PluginManifest.normalizeEntryPath(ref.trim());
          if (!files.containsKey(normRef)) {
            throw PluginValidationException(
              'MISSING_PACK_ASSET',
              'Không tìm thấy tài nguyên "$normRef" được khai báo trong pack.$key.',
            );
          }
        }
      }
      if (manifest.kind == PluginKind.featureModule) {
        final entryBytes = files[manifest.entry];
        if (entryBytes != null) {
          final decoded = jsonDecode(utf8.decode(entryBytes));
          if (decoded is Map) {
            for (final key in const ['regionsFile', 'countriesFile', 'agentsFile']) {
              final ref = decoded[key];
              if (ref is String && ref.trim().isNotEmpty) {
                final normRef = PluginManifest.normalizeEntryPath(ref.trim());
                if (!files.containsKey(normRef)) {
                  throw PluginValidationException(
                    'MISSING_MODULE_ASSET',
                    'Không tìm thấy tài nguyên "$normRef" được khai báo trong ${manifest.entry}.$key.',
                  );
                }
              }
            }
          }
        }
      }
    }

    final packageSha256 = computeFileMapSha256(files);
    return ValidatedPluginPackage(
      manifest: manifest,
      files: Map.unmodifiable(files),
      packageSha256: packageSha256,
    );
  }

  /// Computes the deterministic SHA-256 fingerprint for an in-memory map of
  /// normalized relative file paths -> bytes.
  static String computeFileMapSha256(Map<String, Uint8List> files) {
    final sortedKeys = files.keys.toList()..sort();
    final buffer = StringBuffer();
    for (final key in sortedKeys) {
      final digest = sha256.convert(files[key]!);
      buffer.write('$key:$digest\n');
    }
    return sha256.convert(utf8.encode(buffer.toString())).toString();
  }

  /// Computes the exact same deterministic SHA-256 fingerprint for an
  /// extracted plugin version directory on disk (used by recovery/restore checks).
  static Future<String> computeDirectorySha256(Directory dir) async {
    if (!await dir.exists()) {
      return '';
    }
    final String rootPath = p.normalize(dir.resolveSymbolicLinksSync());
    final Map<String, Uint8List> fileMap = {};

    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final String entityPath = p.normalize(entity.path);
      String relPath = p.relative(entityPath, from: rootPath);
      relPath = relPath.replaceAll(r'\', '/');
      fileMap[relPath] = await entity.readAsBytes();
    }

    return computeFileMapSha256(fileMap);
  }

  static String _validateArchiveEntryName(
    String rawName, {
    bool allowTrailingSlash = false,
  }) {
    if (rawName.isEmpty ||
        rawName.startsWith('/') ||
        rawName.startsWith(r'\') ||
        rawName.contains(r'\') ||
        rawName.contains('\u0000')) {
      throw PluginValidationException(
        'ZIP_SLIP_DETECTED',
        'Đường dẫn tệp không an toàn trong gói plugin: $rawName',
      );
    }
    for (int i = 0; i < rawName.length; i++) {
      if (rawName.codeUnitAt(i) < 0x20) {
        throw PluginValidationException(
          'ZIP_SLIP_DETECTED',
          'Đường dẫn tệp chứa ký tự điều khiển: $rawName',
        );
      }
    }

    // Reject Windows drive-letter prefixes such as "C:/..."
    if (rawName.length >= 2 &&
        rawName[1] == ':' &&
        RegExp(r'^[A-Za-z]$').hasMatch(rawName[0])) {
      throw PluginValidationException(
        'ZIP_SLIP_DETECTED',
        'Đường dẫn tuyệt đối không được phép: $rawName',
      );
    }

    final trimmed = (allowTrailingSlash && rawName.endsWith('/'))
        ? rawName.substring(0, rawName.length - 1)
        : rawName;
    if (trimmed.isEmpty && allowTrailingSlash) {
      return '';
    }

    final segments = trimmed.split('/');
    for (final seg in segments) {
      if (seg.isEmpty || seg == '.' || seg == '..') {
        throw PluginValidationException(
          'ZIP_SLIP_DETECTED',
          'Phát hiện đường dẫn thoát thư mục (Zip Slip): $rawName',
        );
      }
    }

    return segments.join('/');
  }

  static bool _isSymlink(ArchiveFile entry) {
    // Unix symlink mode bits in Zip externalFileAttributes: 0120000 (0xA000) in upper 16 bits.
    if (entry.isSymbolicLink) return true;
    final int mode = entry.mode;
    return (mode & 0xF000) == 0xA000;
  }
}
