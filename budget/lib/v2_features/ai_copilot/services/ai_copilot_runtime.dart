import 'dart:convert';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/main.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

@immutable
class AiCopilotRuntimeState {
  final AiCopilotLifecycleState lifecycle;
  final String? version;
  final String? versionDirPath;
  final String? errorReason;

  const AiCopilotRuntimeState({
    this.lifecycle = AiCopilotLifecycleState.notInstalled,
    this.version,
    this.versionDirPath,
    this.errorReason,
  });

  /// Visible in `enabledReady` and `missingFiles` (read-only access to synced
  /// data stays intact if a version directory was temporarily cleared).
  bool get isTabVisible =>
      lifecycle == AiCopilotLifecycleState.enabledReady ||
      lifecycle == AiCopilotLifecycleState.missingFiles;

  bool get isAvailable => lifecycle == AiCopilotLifecycleState.enabledReady;

  bool get isMissingFiles => lifecycle == AiCopilotLifecycleState.missingFiles;
}

/// Manages the 5-state lifecycle of the official `ai-copilot` feature_module
/// plugin, loads bundled default agents, and cleans up navigation / background
/// schedules whenever the plugin is disabled or uninstalled.
class AiCopilotRuntime {
  AiCopilotRuntime._();
  static final AiCopilotRuntime instance = AiCopilotRuntime._();

  final ValueNotifier<AiCopilotRuntimeState> state =
      ValueNotifier<AiCopilotRuntimeState>(const AiCopilotRuntimeState());

  final ValueNotifier<int> dataRevision = ValueNotifier<int>(0);
  void notifyDataChanged() {
    dataRevision.value++;
  }

  /// Optional callback wired by `DailyBriefService` so disabling or uninstalling
  /// the plugin immediately cancels morning/evening native alarms and updates
  /// pinned Android widgets.
  Future<void> Function()? onDeactivatedCallback;

  FinanceDatabase? _db;
  PluginManager? _manager;

  AiCopilotLifecycleState get lifecycle => state.value.lifecycle;
  bool get isTabVisible => state.value.isTabVisible;
  bool get isAvailable => state.value.isAvailable;

  @visibleForTesting
  void setTestState(AiCopilotRuntimeState next) {
    state.value = next;
  }

  Future<void> initialize({
    required FinanceDatabase db,
    required PluginManager manager,
  }) async {
    _db = db;
    _manager = manager;
    await refresh();
  }

  Future<void> refresh({
    FinanceDatabase? db,
    PluginManager? manager,
    bool allowNavCleanup = true,
  }) async {
    final activeDb = db ?? _db;
    final activeMgr = manager ?? _manager;
    if (activeDb == null) return;

    final row = await activeDb.getInstalledPlugin(kAiCopilotPluginId);
    final next = await evaluateRow(row, manager: activeMgr);
    final prev = state.value;
    state.value = next;

    if (!next.isAvailable && prev.isAvailable) {
      await _safeInvokeDeactivated();
    }

    if (allowNavCleanup && prev.isTabVisible && !next.isTabVisible) {
      await _cleanupNavigationIfUnpinned();
    }
    if (allowNavCleanup && prev.lifecycle != next.lifecycle) {
      pageNavigationFrameworkKey.currentState?.refreshNavBar();
      settingsPageStateKey.currentState?.refreshState();
      tabletNavPrefsRevision.value++;
    }
  }

  /// Pure evaluation of the 5-state lifecycle table (directly unit-testable).
  static Future<AiCopilotRuntimeState> evaluateRow(
    InstalledPlugin? row, {
    PluginManager? manager,
  }) async {
    if (row == null) {
      return const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.notInstalled,
      );
    }

    if (!row.isOfficialSigned) {
      return const AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.invalidOrIncompatible,
        version: null,
        errorReason: 'Chữ ký chính thức không hợp lệ.',
      );
    }

    final PluginManifest manifest;
    try {
      manifest = PluginManifest.fromJsonString(row.manifestJson);
    } catch (e) {
      return AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.invalidOrIncompatible,
        version: row.activeVersion,
        errorReason: 'manifest.json không hợp lệ: $e',
      );
    }

    if (manifest.kind != PluginKind.featureModule) {
      return AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.invalidOrIncompatible,
        version: row.activeVersion,
        errorReason: 'Loại plugin không phải feature_module.',
      );
    }

    if (!row.enabled) {
      return AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.disabled,
        version: row.activeVersion,
      );
    }

    if (row.installState == 'missing_files') {
      return AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.missingFiles,
        version: row.activeVersion,
      );
    }

    if (row.installState != 'active') {
      return AiCopilotRuntimeState(
        lifecycle: AiCopilotLifecycleState.invalidOrIncompatible,
        version: row.activeVersion,
        errorReason: 'Trạng thái cài đặt không hợp lệ: ${row.installState}.',
      );
    }

    if (manager != null) {
      try {
        final root = await manager.getRootDir();
        final verDir = Directory(
          p.join(root.path, row.pluginId, row.activeVersion),
        );
        final moduleFile = File(p.join(verDir.path, manifest.entry));
        if (!await moduleFile.exists()) {
          return AiCopilotRuntimeState(
            lifecycle: AiCopilotLifecycleState.missingFiles,
            version: row.activeVersion,
          );
        }
        final moduleJson =
            jsonDecode(await moduleFile.readAsString()) as Map<String, dynamic>;
        final agentsFileName = (moduleJson['agentsFile'] ?? '').toString();
        if (agentsFileName.isNotEmpty &&
            !await File(p.join(verDir.path, agentsFileName)).exists()) {
          return AiCopilotRuntimeState(
            lifecycle: AiCopilotLifecycleState.missingFiles,
            version: row.activeVersion,
          );
        }
        return AiCopilotRuntimeState(
          lifecycle: AiCopilotLifecycleState.enabledReady,
          version: row.activeVersion,
          versionDirPath: verDir.path,
        );
      } catch (_) {
        return AiCopilotRuntimeState(
          lifecycle: AiCopilotLifecycleState.missingFiles,
          version: row.activeVersion,
        );
      }
    }

    return AiCopilotRuntimeState(
      lifecycle: AiCopilotLifecycleState.enabledReady,
      version: row.activeVersion,
    );
  }

  /// Quick DB-only check usable inside headless background isolates.
  static Future<bool> isPluginActiveInDb(FinanceDatabase db) async {
    final row = await db.getInstalledPlugin(kAiCopilotPluginId);
    if (row == null || !row.isOfficialSigned || !row.enabled) return false;
    return row.installState == 'active';
  }

  /// Loads the 6 built-in agents from the installed plugin's `default_agents.json`
  /// when present, falling back to the embedded Dart defaults.
  Future<List<AiAgentConfig>> loadBundledDefaultAgents() async {
    final dirPath = state.value.versionDirPath;
    if (dirPath != null && dirPath.isNotEmpty) {
      try {
        final moduleFile = File(p.join(dirPath, 'module.json'));
        String agentsFileName = 'default_agents.json';
        if (await moduleFile.exists()) {
          final mod = jsonDecode(await moduleFile.readAsString());
          if (mod is Map && mod['agentsFile'] is String) {
            final name = (mod['agentsFile'] as String).trim();
            if (name.isNotEmpty) agentsFileName = name;
          }
        }
        final agentsFile = File(p.join(dirPath, agentsFileName));
        if (await agentsFile.exists()) {
          final decoded = jsonDecode(await agentsFile.readAsString());
          if (decoded is List && decoded.isNotEmpty) {
            final parsed = decoded
                .whereType<Map>()
                .map((m) => AiAgentConfig.fromJson(Map<String, dynamic>.from(m)))
                .where((a) => a.agentId.isNotEmpty)
                .toList(growable: false);
            if (parsed.isNotEmpty) return parsed;
          }
        }
      } catch (_) {}
    }
    return fallbackDefaultAgents();
  }

  static List<AiAgentConfig> fallbackDefaultAgents() {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return <AiAgentConfig>[
      AiAgentConfig(
        agentId: 'master_copilot',
        name: 'Trợ lý Tổng EZWallet',
        description:
            'Hỏi đáp tự do mọi thông tin thu chi, ngân sách, ví, cổ phiếu, mục tiêu tiết kiệm và nợ.',
        iconKey: 'sparkles',
        colorHex: '#0075DE',
        instructions:
            'Bạn là Trợ lý Tài chính Tổng của EZWallet. Trả lời bằng tiếng Việt súc tích, chính xác, dựa trên số liệu thực tế được cung cấp. Tuyệt đối không bịa số tiền hoặc mã giao dịch. Nếu thiếu dữ liệu, hãy nói rõ là không đủ dữ liệu.',
        allowedModules: kAiCopilotAllModules,
        tone: 'concise',
        tokenSaver: true,
        isBuiltIn: true,
        pinned: true,
        updatedAt: epoch,
      ),
      AiAgentConfig(
        agentId: 'daily_brief_coach',
        name: 'Cố vấn Chi tiêu Hằng ngày',
        description:
            'Phân tích nhịp tiêu hôm nay, gợi ý hạn mức an toàn và cảnh báo ngân sách tháng.',
        iconKey: 'calendar',
        colorHex: '#16A34A',
        instructions:
            'Bạn là cố vấn chi tiêu hằng ngày. Chỉ dựa vào số liệu ngân sách, hóa đơn sắp tới và số chi hôm nay được cung cấp. Đưa ra 1 câu kết luận rõ ràng và 1 gợi ý hành động thực tế cho phần còn lại của ngày/tháng.',
        allowedModules: const ['summary', 'budgets', 'upcoming', 'goals'],
        tone: 'concise',
        tokenSaver: true,
        isBuiltIn: true,
        updatedAt: epoch,
      ),
      AiAgentConfig(
        agentId: 'tx_auditor',
        name: 'Kiểm toán & Đối soát Sổ',
        description:
            'Giải thích các giao dịch bất thường 6 nhóm và chênh lệch khi đối soát số dư ví thực tế.',
        iconKey: 'shield',
        colorHex: '#D97706',
        instructions:
            'Bạn là kiểm toán viên tài chính cá nhân. Chỉ giải thích các bất thường và giả thuyết đối soát đã được tính sẵn từ sổ. Nêu rõ mã giao dịch liên quan và gợi ý bước kiểm tra an toàn.',
        allowedModules: const ['transactions', 'wallets', 'summary'],
        tone: 'concise',
        tokenSaver: true,
        isBuiltIn: true,
        updatedAt: epoch,
      ),
      AiAgentConfig(
        agentId: 'summary_optimizer',
        name: 'Tối ưu Thu Chi Tháng/Năm',
        description:
            'Tóm tắt có chọn lọc theo bộ lọc và đề xuất cách cắt giảm/tối ưu chi tiêu hàng tháng/năm.',
        iconKey: 'chart',
        colorHex: '#2563EB',
        instructions:
            'Bạn là chuyên gia tối ưu dòng tiền cá nhân. So sánh kỳ hiện tại với kỳ trước theo đúng số liệu được cung cấp, chỉ ra nhóm chi tăng bất thường hoặc chiếm tỷ trọng cao, rồi đề xuất 2-3 cách tối ưu cụ thể khả thi.',
        allowedModules: const ['summary', 'transactions', 'budgets', 'wallets'],
        tone: 'detailed',
        tokenSaver: true,
        isBuiltIn: true,
        updatedAt: epoch,
      ),
      AiAgentConfig(
        agentId: 'purchase_advisor',
        name: 'Cố vấn Quyết định Mua sắm',
        description:
            'Đánh giá có nên mua món đồ trả thẳng hay trả góp dựa trên dòng tiền và mục tiêu.',
        iconKey: 'bag',
        colorHex: '#9333EA',
        instructions:
            'Bạn là cố vấn quyết định mua sắm thực tế. Dựa trên số dư tiền mặt sau hóa đơn 30 ngày, ảnh hưởng ngân sách tháng, áp lực trả góp và số ngày trễ mục tiêu để đưa ra nhận định trung lập: An toàn / Cân nhắc / Rủi ro.',
        allowedModules: const [
          'summary',
          'budgets',
          'wallets',
          'upcoming',
          'goals'
        ],
        tone: 'concise',
        tokenSaver: true,
        isBuiltIn: true,
        updatedAt: epoch,
      ),
      AiAgentConfig(
        agentId: 'portfolio_goals_analyst',
        name: 'Phân tích Danh mục & Mục tiêu',
        description:
            'Đánh giá danh mục cổ phiếu Việt Nam, tiến độ mục tiêu tiết kiệm và các khoản vay/nợ.',
        iconKey: 'trending',
        colorHex: '#0D9488',
        instructions:
            'Bạn là nhà phân tích danh mục đầu tư cá nhân và mục tiêu tài chính. Chỉ dựa trên tỷ trọng cổ phiếu, lãi/lỗ chưa thực hiện, tiến độ mục tiêu và dư nợ được cung cấp. Không đưa lời khuyên mua/bán cổ phiếu cụ thể.',
        allowedModules: const [
          'stocks',
          'goals',
          'loans',
          'wallets',
          'summary'
        ],
        tone: 'detailed',
        tokenSaver: true,
        isBuiltIn: true,
        updatedAt: epoch,
      ),
    ];
  }

  Future<void> handlePluginUninstalled(String pluginId) async {
    if (pluginId != kAiCopilotPluginId) return;
    await _safeInvokeDeactivated();
    state.value = const AiCopilotRuntimeState(
      lifecycle: AiCopilotLifecycleState.notInstalled,
    );
    await _cleanupNavigationIfUnpinned();
  }

  Future<void> _safeInvokeDeactivated() async {
    final cb = onDeactivatedCallback;
    if (cb == null) return;
    try {
      await cb();
    } catch (_) {}
  }

  Future<void> _cleanupNavigationIfUnpinned() async {
    for (int i = 0; i < 3; i++) {
      try {
        if (appStateSettings['customNavBarShortcut$i'] == kAiCopilotTabKey) {
          await updateSettings(
            'customNavBarShortcut$i',
            '',
            updateGlobalState: false,
          );
        }
      } catch (_) {}
    }
    try {
      final navState = pageNavigationFrameworkKey.currentState;
      if (navState != null && navState.currentPage == kAiCopilotPageIndex) {
        navState.changePage(0);
      }
      navState?.refreshNavBar();
      settingsPageStateKey.currentState?.refreshState();
      tabletNavPrefsRevision.value++;
    } catch (_) {}
  }
}
