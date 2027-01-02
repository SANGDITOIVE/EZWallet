import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_transaction_proposal.dart';
import 'package:budget/v2_features/plugins/services/plugin_ai_bridge_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_ledger_read_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';
import 'package:budget/v2_features/plugins/services/plugin_proposal_service.dart';

const int kMaxPluginBridgePayloadBytes = 128 * 1024; // 128 KB UTF-8

/// Host-bound JS bridge handler for Phase 0, Phase 1, and Phase 2 sandboxed plugins.
/// `pluginId` and `isOfficialSigned` are ALWAYS injected by the host layer, never trusted from JS.
class PluginJsBridge {
  final String pluginId;
  final String pluginName;
  final String version;
  final bool isOfficialSigned;
  final Set<String> permissions;
  final FinanceDatabase db;
  final Map<String, dynamic> Function() themeContextProvider;
  final Future<void> Function()? onReady;
  final PluginNetworkProxy? networkProxy;
  final PluginLedgerReadService? ledgerReadService;
  final PluginProposalService? proposalService;
  final PluginAiBridgeService? aiBridgeService;
  final Future<PluginTransactionProposal?> Function(
    PluginTransactionProposal proposal,
  )? singleProposalConfirmer;
  final Future<bool> Function(
    List<PluginTransactionProposal> itemsToQueue,
    int duplicateCount,
  )? batchProposalConfirmer;
  final void Function(int insertedCount)? onBatchQueued;
  final Future<Map<String, dynamic>?> Function()? receiptOcrScanner;
  final void Function(String type)? onHaptic;
  final Future<bool> Function(Map<String, dynamic> event)? onAddCalendarEvent;
  final Future<Map<String, dynamic>> Function({int? year, int? quarter})?
      taxSummaryProvider;

  PluginJsBridge({
    required this.pluginId,
    this.pluginName = '',
    required this.version,
    this.isOfficialSigned = false,
    required Iterable<String> permissions,
    required this.db,
    required this.themeContextProvider,
    this.onReady,
    this.networkProxy,
    this.ledgerReadService,
    this.proposalService,
    this.aiBridgeService,
    this.singleProposalConfirmer,
    this.batchProposalConfirmer,
    this.onBatchQueued,
    this.receiptOcrScanner,
    this.onHaptic,
    this.onAddCalendarEvent,
    this.taxSummaryProvider,
  }) : permissions = Set.unmodifiable(permissions);

  static const Set<String> _allowedHapticTypes = {
    'tap',
    'select',
    'toggle',
    'press',
    'success',
    'warning',
    'error',
    'drag',
    'snap',
  };

  bool get _hasLedgerReadPerm =>
      permissions.contains('ledger.summary.read') ||
      permissions.contains('ledger.transactions.read');

  bool get _violatesAntiExfiltration =>
      !isOfficialSigned &&
      permissions.contains('network.public') &&
      _hasLedgerReadPerm;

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

        case 'ui.haptic':
          final rawType =
              (params['type'] is String ? params['type'] as String : 'tap')
                  .trim()
                  .toLowerCase();
          final hapticType =
              _allowedHapticTypes.contains(rawType) ? rawType : 'tap';
          onHaptic?.call(hapticType);
          return _okReply(id, {'ok': true, 'type': hapticType});

        case 'ui.addCalendarEvent':
          if (!isOfficialSigned) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Chỉ plugin chính thức đã ký mới mở được lịch thiết bị.',
            );
          }
          if (onAddCalendarEvent == null) {
            return _okReply(id, {'opened': false});
          }
          final opened = await onAddCalendarEvent!(params);
          return _okReply(id, {'opened': opened});

        case 'ledger.taxSummary.get':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          final year = params['year'] is num ? (params['year'] as num).toInt() : null;
          final quarter =
              params['quarter'] is num ? (params['quarter'] as num).toInt() : null;
          if (taxSummaryProvider != null) {
            return _okReply(
              id,
              await taxSummaryProvider!(year: year, quarter: quarter),
            );
          }
          return _okReply(
            id,
            await ledgerReadService!.getTaxSummary(year: year, quarter: quarter),
          );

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
          if (_violatesAntiExfiltration) {
            return _errorReply(
              id,
              'ANTI_EXFILTRATION_BLOCKED',
              'Plugin chưa ký chính thức không được kết hợp truy cập mạng và đọc sổ tài chính.',
            );
          }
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

        case 'http.getImageDataUrl':
          if (_violatesAntiExfiltration) {
            return _errorReply(
              id,
              'ANTI_EXFILTRATION_BLOCKED',
              'Plugin chưa ký chính thức không được kết hợp truy cập mạng và đọc sổ tài chính.',
            );
          }
          if (!isOfficialSigned) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Chỉ plugin chính thức đã ký mới dùng được http.getImageDataUrl.',
            );
          }
          if (!permissions.contains('network.public') || networkProxy == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Plugin không có quyền truy cập mạng công khai (network.public).',
            );
          }
          final imgUrl = params['url'];
          if (imgUrl is! String) {
            return _errorReply(
              id,
              'INVALID_PARAMS',
              'http.getImageDataUrl requires string url.',
            );
          }
          final imgRes = await networkProxy!.getImageDataUrl(imgUrl);
          return _okReply(id, imgRes);

        case 'ocr.scanReceiptItems':
          if (!isOfficialSigned ||
              !permissions.contains('ocr.receipt.read') ||
              receiptOcrScanner == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing official permission: ocr.receipt.read',
            );
          }
          final scanned = await receiptOcrScanner!();
          if (scanned == null) {
            return _okReply(id, {'cancelled': true, 'items': const []});
          }
          return _okReply(id, {'cancelled': false, ...scanned});

        case 'ledger.summary.get':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          final data = await ledgerReadService!.getSummary(
            from: _parseOptionalDate(params['from']),
            to: _parseOptionalDate(params['to']),
          );
          return _okReply(id, data);

        case 'ledger.wallets.list':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          return _okReply(id, await ledgerReadService!.listWallets());

        case 'ledger.categories.list':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          return _okReply(id, await ledgerReadService!.listCategories());

        case 'ledger.budgets.list':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          return _okReply(id, await ledgerReadService!.listBudgets());

        case 'ledger.goals.list':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          return _okReply(id, await ledgerReadService!.listGoals());

        case 'ledger.loans.list':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          return _okReply(id, await ledgerReadService!.listLoans());

        case 'ledger.subscriptions.list':
          final guard = _guardLedgerRead(id, 'ledger.summary.read');
          if (guard != null) return guard;
          return _okReply(id, await ledgerReadService!.listSubscriptions());

        case 'ledger.transactions.query':
          final guard = _guardLedgerRead(id, 'ledger.transactions.read');
          if (guard != null) return guard;
          final limit = params['limit'] is num ? (params['limit'] as num).toInt() : 50;
          final offset = params['offset'] is num ? (params['offset'] as num).toInt() : 0;
          final data = await ledgerReadService!.queryTransactions(
            from: _parseOptionalDate(params['from']),
            to: _parseOptionalDate(params['to']),
            walletId: params['walletId'] is String ? params['walletId'] as String : null,
            categoryId:
                params['categoryId'] is String ? params['categoryId'] as String : null,
            direction:
                params['direction'] is String ? params['direction'] as String : null,
            search: params['search'] is String ? params['search'] as String : null,
            limit: limit,
            offset: offset,
          );
          return _okReply(id, data);

        case 'ledger.draft.create':
          if (!permissions.contains('ledger.draft.create') ||
              proposalService == null ||
              singleProposalConfirmer == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: ledger.draft.create',
            );
          }
          final proposal = PluginTransactionProposal.fromMap(params);
          final res = await proposalService!.submitSingleProposal(
            pluginId: pluginId,
            pluginName: pluginName.isNotEmpty ? pluginName : pluginId,
            proposal: proposal,
            confirmCallback: singleProposalConfirmer!,
          );
          return _okReply(id, res);

        case 'ledger.draft.createBatch':
          if (!permissions.contains('ledger.draft.create') ||
              proposalService == null ||
              batchProposalConfirmer == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: ledger.draft.create',
            );
          }
          final rawItems = params['items'];
          if (rawItems is! List) {
            return _errorReply(
              id,
              'INVALID_PARAMS',
              'ledger.draft.createBatch requires items array.',
            );
          }
          final List<PluginTransactionProposal> proposals = [];
          for (final entry in rawItems) {
            if (entry is! Map) {
              return _errorReply(
                id,
                'INVALID_PROPOSAL',
                'Each proposal item must be a JSON object.',
              );
            }
            proposals.add(
              PluginTransactionProposal.fromMap(Map<String, dynamic>.from(entry)),
            );
          }
          final res = await proposalService!.submitBatchProposals(
            pluginId: pluginId,
            pluginName: pluginName.isNotEmpty ? pluginName : pluginId,
            proposals: proposals,
            confirmCallback: batchProposalConfirmer!,
          );
          final insertedCount = (res['insertedCount'] as int?) ?? 0;
          if (res['status'] == 'queued' && insertedCount > 0 && onBatchQueued != null) {
            onBatchQueued!(insertedCount);
          }
          return _okReply(id, res);

        case 'ai.status':
          if (!permissions.contains('ai.invoke') || aiBridgeService == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: ai.invoke',
            );
          }
          return _okReply(id, aiBridgeService!.getStatus());

        case 'ai.completeJson':
          if (!permissions.contains('ai.invoke') || aiBridgeService == null) {
            return _errorReply(
              id,
              'PERMISSION_DENIED',
              'Missing permission: ai.invoke',
            );
          }
          final sys = params['systemPrompt'] is String
              ? params['systemPrompt'] as String
              : '';
          final usr =
              params['userPrompt'] is String ? params['userPrompt'] as String : '';
          if (usr.trim().isEmpty) {
            return _errorReply(
              id,
              'INVALID_PARAMS',
              'ai.completeJson requires non-empty userPrompt.',
            );
          }
          final temp = params['temperature'] is num
              ? (params['temperature'] as num).toDouble()
              : 0.2;
          final maxTokens = params['maxTokens'] is num
              ? (params['maxTokens'] as num).toInt()
              : 1000;
          final purpose =
              params['purpose'] is String ? params['purpose'] as String : '';
          final res = await aiBridgeService!.completeJson(
            systemPrompt: sys,
            userPrompt: usr,
            temperature: temp,
            maxTokens: maxTokens,
            purpose: purpose,
          );
          return _okReply(id, res);

        default:
          return _errorReply(
            id,
            'PERMISSION_DENIED',
            'Method "$method" is not permitted in this plugin sandbox.',
          );
      }
    } on PluginProposalValidationException catch (e) {
      return _errorReply(id, e.code, e.message);
    } on PluginAiBridgeException catch (e) {
      return _errorReply(id, e.code, e.message);
    } on PluginNetworkException catch (e) {
      return _errorReply(id, e.code, e.message);
    } on PluginQuotaException catch (e) {
      return _errorReply(id, e.code, e.message);
    } catch (e) {
      return _errorReply(id, 'BRIDGE_ERROR', e.toString());
    }
  }

  String? _guardLedgerRead(String id, String requiredPerm) {
    if (_violatesAntiExfiltration) {
      return _errorReply(
        id,
        'ANTI_EXFILTRATION_BLOCKED',
        'Plugin chưa ký chính thức không được kết hợp truy cập mạng và đọc sổ tài chính.',
      );
    }
    if (!permissions.contains(requiredPerm) || ledgerReadService == null) {
      return _errorReply(
        id,
        'PERMISSION_DENIED',
        'Missing permission: $requiredPerm',
      );
    }
    return null;
  }

  static DateTime? _parseOptionalDate(Object? raw) {
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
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
