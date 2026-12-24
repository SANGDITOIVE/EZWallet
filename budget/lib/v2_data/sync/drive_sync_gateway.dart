import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../v2_core/auth/auth_service.dart';
import 'ledger_snapshot.dart';

class DriveSyncFile {
  final String id;
  final String name;
  final DateTime modifiedTime;
  final String content;

  const DriveSyncFile({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.content,
  });
}

/// Gateway abstraction for `/FinanceOS_Sync/` on Google Drive (`drive.file` scope).
abstract class DriveSyncGateway {
  Future<LedgerSnapshot?> readLatestSnapshot();

  /// Writes snapshot atomically via a temporary file first (`latest_ledger.tmp.json`),
  /// verifying its integrity before replacing `latest_ledger.json`.
  Future<void> writeAtomicSnapshot(LedgerSnapshot snapshot);

  Future<List<DriveSyncFile>> listChangelogFiles();
  Future<void> uploadChangelogFile(String fileName, String jsonContent);
  Future<void> deleteChangelogFiles(List<String> fileIds);

  Future<List<DriveSyncFile>> listMcpInboxFiles();
  Future<void> markMcpInboxProcessed(DriveSyncFile file);
}

class SyncNetworkException implements Exception {
  final String message;
  const SyncNetworkException(this.message);

  @override
  String toString() => 'SyncNetworkException: $message';
}

/// Deterministic in-memory Drive gateway for unit & conflict/compaction/interruption tests.
class InMemoryDriveSyncGateway implements DriveSyncGateway {
  String? _latestSnapshotRaw;
  String? _tempSnapshotRaw;
  final Map<String, DriveSyncFile> _changelog = {};
  final Map<String, DriveSyncFile> _mcpInbox = {};
  final Map<String, DriveSyncFile> _mcpProcessed = {};
  int _seq = 0;

  /// Optional fault-injection hooks for testing interrupted syncs.
  bool failOnTempWrite = false;
  bool failOnAtomicPromote = false;
  int? failUploadAfterCount;
  int _uploadCounter = 0;

  String? get rawLatestSnapshot => _latestSnapshotRaw;
  String? get rawTempSnapshot => _tempSnapshotRaw;
  int get changelogCount => _changelog.length;
  int get mcpInboxCount => _mcpInbox.length;
  int get mcpProcessedCount => _mcpProcessed.length;

  void seedMcpInboxFile(String fileName, String content) {
    final id = 'mcp_${++_seq}';
    _mcpInbox[id] = DriveSyncFile(
      id: id,
      name: fileName,
      modifiedTime: DateTime.now().toUtc(),
      content: content,
    );
  }

  @override
  Future<LedgerSnapshot?> readLatestSnapshot() async {
    if (_latestSnapshotRaw == null) return null;
    return LedgerSnapshot.fromJsonString(_latestSnapshotRaw!);
  }

  @override
  Future<void> writeAtomicSnapshot(LedgerSnapshot snapshot) async {
    final encoded = snapshot.toJsonString();
    // Validate JSON round-trip before publishing.
    LedgerSnapshot.fromJsonString(encoded);
    if (failOnTempWrite) {
      throw const SyncNetworkException('Simulated drop during temp snapshot write');
    }
    _tempSnapshotRaw = encoded;
    if (failOnAtomicPromote) {
      throw const SyncNetworkException('Simulated drop during atomic snapshot replace');
    }
    _latestSnapshotRaw = _tempSnapshotRaw;
    _tempSnapshotRaw = null;
  }

  @override
  Future<List<DriveSyncFile>> listChangelogFiles() async {
    final items = _changelog.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  @override
  Future<void> uploadChangelogFile(String fileName, String jsonContent) async {
    if (failUploadAfterCount != null && _uploadCounter >= failUploadAfterCount!) {
      throw const SyncNetworkException('Simulated mid-sync network failure');
    }
    // Avoid duplicates by fileName
    final existing = _changelog.values.where((e) => e.name == fileName).toList();
    if (existing.isNotEmpty) return;
    _uploadCounter++;
    final id = 'chg_${++_seq}';
    _changelog[id] = DriveSyncFile(
      id: id,
      name: fileName,
      modifiedTime: DateTime.now().toUtc(),
      content: jsonContent,
    );
  }

  @override
  Future<void> deleteChangelogFiles(List<String> fileIds) async {
    for (final id in fileIds) {
      _changelog.remove(id);
    }
  }

  @override
  Future<List<DriveSyncFile>> listMcpInboxFiles() async {
    return _mcpInbox.values.toList();
  }

  @override
  Future<void> markMcpInboxProcessed(DriveSyncFile file) async {
    _mcpInbox.remove(file.id);
    _mcpProcessed[file.id] = file;
  }
}

/// Real Google Drive REST v3 implementation under `/FinanceOS_Sync/` (`drive.file`).
class GoogleDriveRestGateway implements DriveSyncGateway {
  final AuthService authService;
  final http.Client _httpClient;

  static const _rootFolderName = 'FinanceOS_Sync';
  static const _snapshotsFolder = 'snapshots';
  static const _changelogFolder = 'changelog';
  static const _mcpInboxFolder = 'mcp_inbox';
  static const _mcpProcessedFolder = 'mcp_processed';
  static const _snapshotFileName = 'latest_ledger.json';
  static const _tempSnapshotFileName = 'latest_ledger.tmp.json';

  GoogleDriveRestGateway({
    required this.authService,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  static const int _maxConcurrentRequests = 5;
  static const int _maxRetryAttempts = 3;

  Future<Map<String, String>> _headers() => authService.getAuthHeaders();

  bool _isTransientStatus(int statusCode) =>
      statusCode == 429 ||
      statusCode == 500 ||
      statusCode == 502 ||
      statusCode == 503 ||
      statusCode == 504;

  Future<T> _withRetry<T>(Future<T> Function() action) async {
    Object? lastError;
    for (var attempt = 0; attempt < _maxRetryAttempts; attempt++) {
      try {
        return await action();
      } on SyncNetworkException catch (e) {
        lastError = e;
        if (attempt == _maxRetryAttempts - 1 ||
            !e.message.contains('429') &&
                !e.message.contains('500') &&
                !e.message.contains('502') &&
                !e.message.contains('503') &&
                !e.message.contains('504')) {
          rethrow;
        }
      } on SocketException catch (e) {
        lastError = e;
        if (attempt == _maxRetryAttempts - 1) rethrow;
      } on http.ClientException catch (e) {
        lastError = e;
        if (attempt == _maxRetryAttempts - 1) rethrow;
      }
      final delayMs = 400 * (attempt + 1) * (attempt + 1);
      await Future<void>.delayed(Duration(milliseconds: delayMs));
    }
    throw lastError ?? const SyncNetworkException('Drive request failed');
  }

  Future<List<R>> _mapWithConcurrency<T, R>(
    List<T> items,
    Future<R> Function(T item) task, {
    int concurrency = _maxConcurrentRequests,
  }) async {
    if (items.isEmpty) return const [];
    final results = List<R?>.filled(items.length, null);
    var nextIndex = 0;
    Future<void> worker() async {
      while (true) {
        final idx = nextIndex++;
        if (idx >= items.length) return;
        results[idx] = await task(items[idx]);
      }
    }

    final workerCount =
        items.length < concurrency ? items.length : concurrency;
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.cast<R>();
  }

  Future<String> _ensureFolder(String name, {String? parentId}) async {
    final headers = await _headers();
    final parentQuery = parentId != null ? " and '$parentId' in parents" : '';
    final q =
        "mimeType = 'application/vnd.google-apps.folder' and name = '$name' and trashed = false$parentQuery";
    final listUri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': q,
      'fields': 'files(id,name)',
      'spaces': 'drive',
    });
    final listRes = await _httpClient.get(listUri, headers: headers);
    _throwIfAuthOrHttpError(listRes);
    final files = (jsonDecode(listRes.body)['files'] as List?) ?? const [];
    if (files.isNotEmpty) {
      return files.first['id'].toString();
    }

    final createRes = await _httpClient.post(
      Uri.https('www.googleapis.com', '/drive/v3/files'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'mimeType': 'application/vnd.google-apps.folder',
        if (parentId != null) 'parents': [parentId],
      }),
    );
    _throwIfAuthOrHttpError(createRes);
    return jsonDecode(createRes.body)['id'].toString();
  }

  Future<Map<String, String>> _ensureTree() async {
    final rootId = await _ensureFolder(_rootFolderName);
    final snapshotsId =
        await _ensureFolder(_snapshotsFolder, parentId: rootId);
    final changelogId =
        await _ensureFolder(_changelogFolder, parentId: rootId);
    final inboxId = await _ensureFolder(_mcpInboxFolder, parentId: rootId);
    final processedId =
        await _ensureFolder(_mcpProcessedFolder, parentId: rootId);
    return {
      'root': rootId,
      'snapshots': snapshotsId,
      'changelog': changelogId,
      'mcp_inbox': inboxId,
      'mcp_processed': processedId,
    };
  }

  Future<List<DriveSyncFile>> _listJsonFilesInFolder(String folderId) async {
    final headers = await _headers();
    final q = "'$folderId' in parents and trashed = false";
    final results = <DriveSyncFile>[];
    String? pageToken;
    do {
      final params = <String, String>{
        'q': q,
        'fields': 'nextPageToken,files(id,name,modifiedTime)',
        'pageSize': '500',
        if (pageToken != null && pageToken.isNotEmpty) 'pageToken': pageToken,
      };
      final uri = Uri.https('www.googleapis.com', '/drive/v3/files', params);
      final res = await _httpClient.get(uri, headers: headers);
      _throwIfAuthOrHttpError(res);
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final files = (decoded['files'] as List?) ?? const [];
      final eligible = <Map<String, dynamic>>[];
      for (final raw in files) {
        final map = raw as Map<String, dynamic>;
        final name = map['name'].toString();
        if (!name.endsWith('.json') || name.endsWith('.tmp.json')) continue;
        eligible.add(map);
      }
      final downloaded = await _mapWithConcurrency<Map<String, dynamic>, DriveSyncFile>(
        eligible,
        (raw) async {
          final id = raw['id'].toString();
          final name = raw['name'].toString();
          final contentRes = await _withRetry(() async {
            final r = await _httpClient.get(
              Uri.https('www.googleapis.com', '/drive/v3/files/$id', {'alt': 'media'}),
              headers: headers,
            );
            if (_isTransientStatus(r.statusCode)) {
              throw SyncNetworkException(
                'Drive API error ${r.statusCode}: ${r.body}',
              );
            }
            return r;
          });
          _throwIfAuthOrHttpError(contentRes);
          return DriveSyncFile(
            id: id,
            name: name,
            modifiedTime:
                DateTime.tryParse((raw['modifiedTime'] ?? '').toString()) ??
                    DateTime.now().toUtc(),
            content: utf8.decode(contentRes.bodyBytes),
          );
        },
      );
      results.addAll(downloaded);
      pageToken = decoded['nextPageToken']?.toString();
    } while (pageToken != null && pageToken.isNotEmpty);
    return results;
  }

  Future<String> _uploadMultipartJson({
    required String name,
    required String parentId,
    required String content,
    String? existingFileId,
  }) async {
    final headers = await _headers();
    const boundary = 'financeos_sync_boundary_v2';
    final metadata = jsonEncode({
      'name': name,
      'mimeType': 'application/json',
      if (existingFileId == null) 'parents': [parentId],
    });
    final body = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadata\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$content\r\n'
        '--$boundary--';

    final uri = existingFileId == null
        ? Uri.https(
            'www.googleapis.com', '/upload/drive/v3/files', {'uploadType': 'multipart'})
        : Uri.https('www.googleapis.com', '/upload/drive/v3/files/$existingFileId',
            {'uploadType': 'multipart'});

    final res = existingFileId == null
        ? await _httpClient.post(
            uri,
            headers: {
              ...headers,
              'Content-Type': 'multipart/related; boundary=$boundary',
            },
            body: body,
          )
        : await _httpClient.patch(
            uri,
            headers: {
              ...headers,
              'Content-Type': 'multipart/related; boundary=$boundary',
            },
            body: body,
          );
    _throwIfAuthOrHttpError(res);
    return jsonDecode(res.body)['id'].toString();
  }

  @override
  Future<LedgerSnapshot?> readLatestSnapshot() async {
    final tree = await _ensureTree();
    final files = await _listJsonFilesInFolder(tree['snapshots']!);
    final match = files.where((f) => f.name == _snapshotFileName).toList()
      ..sort((a, b) => b.modifiedTime.compareTo(a.modifiedTime));
    if (match.isEmpty) return null;
    return LedgerSnapshot.fromJsonStringAsync(match.first.content);
  }

  @override
  Future<void> writeAtomicSnapshot(LedgerSnapshot snapshot) async {
    final tree = await _ensureTree();
    final folderId = tree['snapshots']!;
    final jsonContent = await snapshot.toJsonStringAsync();

    // 1. Write temporary file first
    final tempId = await _uploadMultipartJson(
      name: _tempSnapshotFileName,
      parentId: folderId,
      content: jsonContent,
    );

    // 2. Rename temp -> latest_ledger.json and clean old snapshots safely
    final existing = await _listJsonFilesInFolder(folderId);
    final oldMain = existing.where((f) => f.name == _snapshotFileName).toList();
    final headers = await _headers();

    final renameRes = await _httpClient.patch(
      Uri.https('www.googleapis.com', '/drive/v3/files/$tempId'),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode({'name': _snapshotFileName}),
    );
    _throwIfAuthOrHttpError(renameRes);

    for (final old in oldMain) {
      if (old.id != tempId) {
        await _httpClient.delete(
          Uri.https('www.googleapis.com', '/drive/v3/files/${old.id}'),
          headers: headers,
        );
      }
    }
  }

  @override
  Future<List<DriveSyncFile>> listChangelogFiles() async {
    final tree = await _ensureTree();
    return _listJsonFilesInFolder(tree['changelog']!);
  }

  @override
  Future<void> uploadChangelogFile(String fileName, String jsonContent) async {
    final tree = await _ensureTree();
    await _uploadMultipartJson(
      name: fileName,
      parentId: tree['changelog']!,
      content: jsonContent,
    );
  }

  @override
  Future<void> deleteChangelogFiles(List<String> fileIds) async {
    if (fileIds.isEmpty) return;
    final headers = await _headers();
    await _mapWithConcurrency<String, void>(fileIds, (id) async {
      final res = await _withRetry(() async {
        final r = await _httpClient.delete(
          Uri.https('www.googleapis.com', '/drive/v3/files/$id'),
          headers: headers,
        );
        if (_isTransientStatus(r.statusCode)) {
          throw SyncNetworkException(
            'Drive API error ${r.statusCode}: ${r.body}',
          );
        }
        return r;
      });
      if (res.statusCode != HttpStatus.noContent &&
          res.statusCode != HttpStatus.ok &&
          res.statusCode != HttpStatus.notFound) {
        _throwIfAuthOrHttpError(res);
      }
    });
  }

  @override
  Future<List<DriveSyncFile>> listMcpInboxFiles() async {
    final tree = await _ensureTree();
    return _listJsonFilesInFolder(tree['mcp_inbox']!);
  }

  @override
  Future<void> markMcpInboxProcessed(DriveSyncFile file) async {
    final tree = await _ensureTree();
    final headers = await _headers();
    final res = await _httpClient.patch(
      Uri.https('www.googleapis.com', '/drive/v3/files/${file.id}', {
        'addParents': tree['mcp_processed']!,
        'removeParents': tree['mcp_inbox']!,
      }),
      headers: headers,
    );
    _throwIfAuthOrHttpError(res);
  }

  void _throwIfAuthOrHttpError(http.Response res) {
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw AuthReauthRequiredException(
        'Google Drive returned ${res.statusCode}: ${res.body}',
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw SyncNetworkException(
        'Drive API error ${res.statusCode}: ${res.body}',
      );
    }
  }
}
