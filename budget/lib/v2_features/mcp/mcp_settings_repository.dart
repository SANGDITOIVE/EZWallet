import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';

/// Reserved core storage namespace synced automatically via `plugin_storage`
/// in Google Drive Delta Sync and full `.sqlite` Backup/Restore.
const String kMcpCoreStorageId = 'ezwallet-core-mcp';
const String kMcpRemoteUrlKey = 'remote_url';

/// Default EZWallet public multi-user Cloudflare Worker MCP endpoint.
const String kDefaultRemoteMcpUrl =
    'https://ezwallet-mcp.financeos-mcp-server.workers.dev/mcp';

/// Normalizes a user-entered Remote MCP URL into a canonical `.../mcp` endpoint.
/// Returns empty string if the input cannot be parsed as a valid http(s) URL.
String normalizeRemoteMcpUrl(String raw) {
  String trimmed = raw.trim();
  if (trimmed.isEmpty) return '';

  if (!trimmed.contains('://')) {
    final lower = trimmed.toLowerCase();
    final isLoopback = lower.startsWith('localhost') ||
        lower.startsWith('127.0.0.1') ||
        lower.startsWith('[::1]');
    trimmed = isLoopback ? 'http://$trimmed' : 'https://$trimmed';
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty) {
    return '';
  }

  String path = uri.path;
  while (path.endsWith('/') && path.length > 1) {
    path = path.substring(0, path.length - 1);
  }
  if (path.isEmpty || path == '/') {
    path = '/mcp';
  }

  return uri
      .replace(path: path, queryParameters: null, fragment: null)
      .toString()
      .replaceAll(RegExp(r'\?$'), '');
}

String deriveHealthUrl(String mcpUrl) {
  final normalized = normalizeRemoteMcpUrl(mcpUrl);
  if (normalized.isEmpty) return '';
  final uri = Uri.tryParse(normalized);
  if (uri == null) return '';
  return uri
      .replace(path: '/health', queryParameters: null, fragment: null)
      .toString()
      .replaceAll(RegExp(r'\?$'), '');
}

String deriveConnectUrl(String mcpUrl) {
  final normalized = normalizeRemoteMcpUrl(mcpUrl);
  if (normalized.isEmpty) return '';
  final uri = Uri.tryParse(normalized);
  if (uri == null) return '';
  return uri
      .replace(path: '/connect', queryParameters: null, fragment: null)
      .toString()
      .replaceAll(RegExp(r'\?$'), '');
}

/// Persists optional custom Remote MCP server URL override in `plugin_storage`
/// under [kMcpCoreStorageId], inheriting automatic Drive Delta Sync + Backup.
class McpSettingsRepository {
  final FinanceDatabase db;

  McpSettingsRepository(this.db);

  Future<String?> getCustomRemoteUrl() async {
    final raw =
        await db.getPluginStorageValue(kMcpCoreStorageId, kMcpRemoteUrlKey);
    final normalized = normalizeRemoteMcpUrl(raw ?? '');
    if (normalized.isEmpty || normalized == kDefaultRemoteMcpUrl) {
      return null;
    }
    return normalized;
  }

  Future<String> getRemoteUrl() async {
    final custom = await getCustomRemoteUrl();
    return custom ?? kDefaultRemoteMcpUrl;
  }

  Future<String> setCustomRemoteUrl(String? raw) async {
    final normalized = normalizeRemoteMcpUrl(raw ?? '');
    if (normalized.isEmpty || normalized == kDefaultRemoteMcpUrl) {
      await db.removePluginStorageKey(kMcpCoreStorageId, kMcpRemoteUrlKey);
      return kDefaultRemoteMcpUrl;
    }
    await db.setPluginStorageValueAtomic(
      kMcpCoreStorageId,
      kMcpRemoteUrlKey,
      normalized,
    );
    return normalized;
  }
}
