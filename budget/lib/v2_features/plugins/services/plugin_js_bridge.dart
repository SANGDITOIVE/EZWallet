import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';

const int kMaxPluginBridgePayloadBytes = 128 * 1024; // 128 KB UTF-8

/// Host-bound JS bridge handler for Phase 0 & Phase 1 sandboxed plugins.
/// `pluginId` is ALWAYS injected by the native/host layer, never trusted from JS.
class PluginJsBridge {
  final String pluginId;
  final String version;
  final Set<String> permissions;
  final FinanceDatabase db;
  final Map<String, dynamic> Function() themeContextProvider;
  final Future<void> Function()? onReady;
  final PluginNetworkProxy? networkProxy;

  PluginJsBridge({
    required this.pluginId,
    required this.version,
    required Iterable<String> permissions,
    required this.db,
    required this.themeContextProvider,
    this.onReady,
    this.networkProxy,
  }) : permissions = Set.unmodifiable(permissions);

  Future<String> handleRawMessage(String rawPayload) async {
    final byteLen = utf8.encode(rawPayload).length;
    if (byteLen > kMaxPluginBridgePayloadBytes) {
      return _errorReply(
        '',
        'PAYLOAD_TOO_LARGE',
        'Bridge payload ($byteLen bytes) exceeds 128 KB limit.',
      );
    }

    final Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is! Map<String, dynamic>) {
        return _errorReply('', 'INVALID_MESSAGE', 'Message must be a JSON object.');
      }
      envelope = decoded;
    } catch (_) {
      return _errorReply('', 'INVALID_JSON', 'Malformed JSON payload.');
    }

    final String id = envelope['id'] is String ? envelope['id'] as String : '';
    final String method =
        envelope['method'] is String ? envelope['method'] as String : '';
    final Map<String, dynamic> params = envelope['params'] is Map<String, dynamic>
        ? envelope['params'] as Map<String, dynamic>
        : const {};

    try {
      switch (method) {
        case 'bridge.ready':
          if (onReady != null) {
            await onReady!();
          }
          return _okReply(id, {
            'ready': true,
            'pluginId': pluginId,
            'version': version,
          });

        case 'context.get':
          final Map<String, dynamic> result = {
            'pluginId': pluginId,
            'version': version,
          };
          if (permissions.contains('theme.read')) {
            result.addAll(themeContextProvider());
          }
          return _okReply(id, result);

        case 'storage.get':
          if (!permissions.contains('storage.own')) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: storage.own',
            );
          }
          final key = params['key'];
          if (key is! String) {
            return _errorReply(id, 'INVALID_PARAMS', 'storage.get requires string key.');
          }
          final rawVal = await db.getPluginStorageValue(pluginId, key);
          Object? decodedVal;
          if (rawVal != null) {
            try {
              decodedVal = jsonDecode(rawVal);
            } catch (_) {
              decodedVal = rawVal;
            }
          }
          return _okReply(id, {'value': decodedVal});

        case 'storage.set':
          if (!permissions.contains('storage.own')) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: storage.own',
            );
          }
          final key = params['key'];
          if (key is! String) {
            return _errorReply(id, 'INVALID_PARAMS', 'storage.set requires string key.');
          }
          final encoded = jsonEncode(params['value']);
          await db.setPluginStorageValue(pluginId, key, encoded);
          return _okReply(id, {'saved': true, 'key': key});

        case 'storage.remove':
          if (!permissions.contains('storage.own')) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: storage.own',
            );
          }
          final key = params['key'];
          if (key is! String) {
            return _errorReply(
              id,
              'INVALID_PARAMS',
              'storage.remove requires string key.',
            );
          }
          final deleted = await db.removePluginStorageKey(pluginId, key);
          return _okReply(id, {'removed': deleted > 0, 'key': key});

        case 'storage.keys':
          if (!permissions.contains('storage.own')) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: storage.own',
            );
          }
          final keys = await db.listPluginStorageKeys(pluginId);
          return _okReply(id, {'keys': keys});

        case 'http.get':
          if (!permissions.contains('network.public') || networkProxy == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Plugin không có quyền truy cập mạng công khai (network.public).',
            );
          }
          final url = params['url'];
          if (url is! String) {
            return _errorReply(
              id,
              'INVALID_PARAMS',
              'http.get requires string url.',
            );
          }
          final response = await networkProxy!.get(url);
          return _okReply(id, response);

        default:
          return _errorReply(
            id,
            'PERMISSION_DENIED',
            'Method "$method" is not permitted in this plugin sandbox.',
          );
      }
    } on PluginNetworkException catch (e) {
      return _errorReply(id, e.code, e.message);
    } on PluginQuotaException catch (e) {
      return _errorReply(id, e.code, e.message);
    } catch (e) {
      return _errorReply(id, 'BRIDGE_ERROR', e.toString());
    }
  }

  String _okReply(String id, Map<String, dynamic> result) {
    return jsonEncode({
      'id': id,
      'ok': true,
      'result': result,
    });
  }

  String _errorReply(String id, String code, String message) {
    return jsonEncode({
      'id': id,
      'ok': false,
      'error': {
        'code': code,
        'message': message,
      },
    });
  }
}
