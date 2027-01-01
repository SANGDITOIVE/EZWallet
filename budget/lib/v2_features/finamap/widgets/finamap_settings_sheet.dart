import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:flutter/material.dart';

class FinaMapSettingsSheet extends StatefulWidget {
  final FinaMapStorageRepository repository;
  final VoidCallback? onDataChanged;
  final VoidCallback? onClearLocalCache;

  const FinaMapSettingsSheet({
    super.key,
    required this.repository,
    this.onDataChanged,
    this.onClearLocalCache,
  });

  static Future<void> show(
    BuildContext context, {
    required FinaMapStorageRepository repository,
    VoidCallback? onDataChanged,
    VoidCallback? onClearLocalCache,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FinaMapSettingsSheet(
        repository: repository,
        onDataChanged: onDataChanged,
        onClearLocalCache: onClearLocalCache,
      ),
    );
  }

  @override
  State<FinaMapSettingsSheet> createState() => _FinaMapSettingsSheetState();
}

class _FinaMapSettingsSheetState extends State<FinaMapSettingsSheet> {
  late bool _deltaSyncEnabled;
  bool _suggestNoti = true;
  bool _suggestVoice = true;
  bool _hideAmountsOnMap = false;
  bool _bgTrackingEnabled = false;
  bool _hasGooglePlacesKey = false;
  FinaMapPermissionStatus _permStatus = const FinaMapPermissionStatus();

  @override
  void initState() {
    super.initState();
    _deltaSyncEnabled = FinaMapSyncPolicy.isDeltaSyncEnabled;
    try {
      _suggestNoti =
          sharedPreferences.getBool(kFinaMapPrefSuggestFromNoti) ?? true;
      _suggestVoice =
          sharedPreferences.getBool(kFinaMapPrefSuggestFromVoiceOcr) ?? true;
      _hideAmountsOnMap =
          sharedPreferences.getBool(kFinaMapPrefHideAmountsOnMap) ?? false;
      final savedKey =
          sharedPreferences.getString(kFinaMapPrefGooglePlacesApiKey) ?? '';
      _hasGooglePlacesKey = savedKey.trim().isNotEmpty;
    } catch (_) {}
    _loadPermStatus();
  }

  Future<void> _loadPermStatus() async {
    final s = await FinaMapNativeBridge.getPermissionStatus();
    if (!mounted) return;
    setState(() {
      _permStatus = s;
      _bgTrackingEnabled = s.bgTrackingEnabled;
    });
  }

  Future<void> _onToggleBgTracking(bool next) async {
    if (!next) {
      await FinaMapNativeBridge.setBgTrackingEnabled(false);
      await _loadPermStatus();
      return;
    }

    var perm = await FinaMapNativeBridge.getPermissionStatus();
    if (!perm.hasAnyLocationPermission) {
      perm = await FinaMapNativeBridge.requestForegroundPermission();
    }
    if (!perm.hasAnyLocationPermission) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cần cấp quyền vị trí trước khi bật ghi hành trình nền.'),
        ),
      );
      return;
    }

    if (!perm.backgroundGranted) {
      if (!mounted) return;
      final t = FinaMapThemeHelper.of(context);
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: t.bgElevated2,
          title: Text(
            'Cho phép vị trí nền',
            style: TextStyle(color: t.textPrimary, fontSize: 16),
          ),
          content: Text(
            'Chọn "Luôn cho phép" để tự động mở khóa bản đồ khi di chuyển.',
            style: TextStyle(color: t.textSecondary, fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Để sau'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Tiếp tục'),
            ),
          ],
        ),
      );
      if (proceed != true) return;

      perm = await FinaMapNativeBridge.requestBackgroundPermission();
      if (!perm.backgroundGranted) {
        if (!mounted) return;
        final openSettings = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: t.bgElevated2,
            title: Text(
              'Mở cài đặt quyền',
              style: TextStyle(color: t.textPrimary, fontSize: 16),
            ),
            content: Text(
              'Vào Quyền → Vị trí → chọn "Luôn cho phép".',
              style: TextStyle(color: t.textSecondary, fontSize: 13.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Đóng'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Mở cài đặt'),
              ),
            ],
          ),
        );
        if (openSettings == true) {
          await FinaMapNativeBridge.openAppLocationSettings();
        }
        await _loadPermStatus();
        return;
      }
    }

    await FinaMapNativeBridge.setBgTrackingEnabled(true);
    await _loadPermStatus();
  }

  Future<void> _onToggleDeltaSync(bool next) async {
    if (!next) {
      final t = FinaMapThemeHelper.of(context);
      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          decoration: BoxDecoration(
            color: t.bgElevated2,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tắt đồng bộ FinaMap',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: t.pillBg,
                      foregroundColor: t.pillFg,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => Navigator.of(ctx).pop('keep'),
                    child: const Text('Chỉ tắt trên máy này'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.expense,
                      side: BorderSide(color: t.expense, width: 0.75),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => Navigator.of(ctx).pop('delete'),
                    child: const Text('Xóa dữ liệu trên đám mây'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (choice == null) return;
      await widget.repository.disableSyncWithChoice(
        deleteRemoteDeltaSyncData: choice == 'delete',
      );
      if (mounted) setState(() => _deltaSyncEnabled = false);
      return;
    }

    await FinaMapSyncPolicy.setDeltaSyncEnabled(true);
    if (mounted) setState(() => _deltaSyncEnabled = true);
  }

  Future<bool> _confirmDangerAction({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final t = FinaMapThemeHelper.of(context);
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.bgElevated2,
        title: Text(
          title,
          style: TextStyle(color: t.textPrimary, fontSize: 16),
        ),
        content: Text(
          message,
          style: TextStyle(color: t.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              confirmLabel,
              style: TextStyle(color: t.expense, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> _setDevicePref(String key, bool value) async {
    try {
      await sharedPreferences.setBool(key, value);
    } catch (_) {}
  }

  Future<void> _editGooglePlacesApiKey() async {
    final t = FinaMapThemeHelper.of(context);
    String current = '';
    try {
      current =
          sharedPreferences.getString(kFinaMapPrefGooglePlacesApiKey) ?? '';
    } catch (_) {}
    final ctrl = TextEditingController(text: current);
    bool obscure = true;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: t.bgElevated2,
          title: Text(
            'Khóa Google Places API',
            style: TextStyle(color: t.textPrimary, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                obscureText: obscure,
                autocorrect: false,
                enableSuggestions: false,
                style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'AIza...',
                  hintStyle: TextStyle(color: t.textTertiary),
                  filled: true,
                  fillColor: t.bgElevated,
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure ? EzLucide.eye : EzLucide.eyeOff,
                      size: 18,
                      color: t.textSecondary,
                    ),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: t.borderSubtle, width: 0.75),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Chỉ lưu trên thiết bị này, không đưa vào sao lưu.',
                style: TextStyle(fontSize: 11.5, color: t.textSecondary),
              ),
            ],
          ),
          actions: [
            if (current.trim().isNotEmpty)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('clear'),
                child: Text(
                  'Xóa khóa',
                  style: TextStyle(color: t.expense),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('save'),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    final trimmed = ctrl.text.trim();
    ctrl.dispose();
    if (action == null) return;

    try {
      if (action == 'clear' || trimmed.isEmpty) {
        await sharedPreferences.remove(kFinaMapPrefGooglePlacesApiKey);
        if (mounted) setState(() => _hasGooglePlacesKey = false);
      } else if (action == 'save') {
        await sharedPreferences.setString(
          kFinaMapPrefGooglePlacesApiKey,
          trimmed,
        );
        if (mounted) setState(() => _hasGooglePlacesKey = true);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: t.bgBase,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: t.borderSubtle, width: 0.75)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Cài đặt FinaMap',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // Usage guide shortcut (accessible from all 4 FinaMap tabs).
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: ListTile(
                  leading: Icon(
                    EzLucide.bookOpen,
                    size: 18,
                    color: t.textPrimary,
                  ),
                  title: Text(
                    'Hướng dẫn sử dụng',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Cách ghim địa điểm, cào bản đồ & chia sẻ từ Google Maps',
                    style: TextStyle(fontSize: 12, color: t.textSecondary),
                  ),
                  trailing: Icon(
                    EzLucide.chevronRight,
                    size: 16,
                    color: t.textTertiary,
                  ),
                  onTap: () {
                    final parentContext = context;
                    showPluginUsageGuideSheet(
                      parentContext,
                      pluginId: kFinaMapPluginId,
                      pluginName: 'FinaMap — Bản đồ Chi tiêu',
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Tracking & display options.
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Ghi hành trình nền',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Tự động mở bản đồ khi di chuyển',
                        style: TextStyle(
                          fontSize: 12,
                          color: t.textSecondary,
                        ),
                      ),
                      value: _bgTrackingEnabled,
                      onChanged: _onToggleBgTracking,
                    ),
                    FinaMapThemeHelper.divider(t),
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Ẩn số tiền trên bản đồ',
                        style: TextStyle(fontSize: 14, color: t.textPrimary),
                      ),
                      value: _hideAmountsOnMap,
                      onChanged: (v) async {
                        setState(() => _hideAmountsOnMap = v);
                        await _setDevicePref(kFinaMapPrefHideAmountsOnMap, v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Sync toggle.
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: SwitchListTile(
                  activeColor: t.accent,
                  title: Text(
                    'Đồng bộ FinaMap',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Đồng bộ dữ liệu địa điểm giữa các thiết bị',
                    style: TextStyle(fontSize: 12, color: t.textSecondary),
                  ),
                  value: _deltaSyncEnabled,
                  onChanged: _onToggleDeltaSync,
                ),
              ),
              const SizedBox(height: 12),

              // Smart suggestions.
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Gợi ý từ thông báo ngân hàng',
                        style: TextStyle(fontSize: 14, color: t.textPrimary),
                      ),
                      value: _suggestNoti,
                      onChanged: (v) async {
                        setState(() => _suggestNoti = v);
                        await _setDevicePref(kFinaMapPrefSuggestFromNoti, v);
                      },
                    ),
                    FinaMapThemeHelper.divider(t),
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Gợi ý khi nhập giọng nói',
                        style: TextStyle(fontSize: 14, color: t.textPrimary),
                      ),
                      value: _suggestVoice,
                      onChanged: (v) async {
                        setState(() => _suggestVoice = v);
                        await _setDevicePref(kFinaMapPrefSuggestFromVoiceOcr, v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Permissions & data management.
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        EzLucide.keyRound,
                        size: 18,
                        color: t.textPrimary,
                      ),
                      title: Text(
                        'Khóa Google Places API',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        _hasGooglePlacesKey
                            ? 'Đã cấu hình (tìm quán nâng cao)'
                            : 'Tùy chọn · Miễn phí 5.000 lượt/tháng',
                        style: TextStyle(fontSize: 12, color: t.textSecondary),
                      ),
                      trailing: Icon(
                        EzLucide.chevronRight,
                        size: 16,
                        color: t.textTertiary,
                      ),
                      onTap: _editGooglePlacesApiKey,
                    ),
                    FinaMapThemeHelper.divider(t),
                    ListTile(
                      leading: Icon(
                        EzLucide.shieldCheck,
                        size: 18,
                        color: t.textPrimary,
                      ),
                      title: Text(
                        'Quyền vị trí',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Khi mở app: ${_permStatus.hasAnyLocationPermission ? "Đã cấp" : "Chưa"} · Nền: ${_permStatus.backgroundGranted ? "Đã cấp" : "Chưa"}',
                        style: TextStyle(fontSize: 12, color: t.textSecondary),
                      ),
                      onTap: () async {
                        await FinaMapNativeBridge.openAppLocationSettings();
                      },
                    ),
                    FinaMapThemeHelper.divider(t),
                    _dangerBtn(
                      t,
                      icon: EzLucide.rotateCcw,
                      label: 'Xóa lịch sử vùng cào',
                      onTap: () async {
                        final nav = Navigator.of(context);
                        final ok = await _confirmDangerAction(
                          title: 'Xóa lịch sử vùng cào?',
                          message: 'Các vùng bản đồ đã mở khóa sẽ bị đặt lại.',
                          confirmLabel: 'Xóa',
                        );
                        if (!ok || !mounted) return;
                        await widget.repository.clearAllPixelHistory();
                        widget.onDataChanged?.call();
                        if (mounted) nav.pop();
                      },
                    ),
                    FinaMapThemeHelper.divider(t),
                    _dangerBtn(
                      t,
                      icon: EzLucide.trash2,
                      label: 'Xóa tất cả địa điểm',
                      onTap: () async {
                        final nav = Navigator.of(context);
                        final ok = await _confirmDangerAction(
                          title: 'Xóa tất cả địa điểm?',
                          message: 'Giao dịch tài chính vẫn được giữ nguyên.',
                          confirmLabel: 'Xóa',
                        );
                        if (!ok || !mounted) return;
                        await widget.repository.clearAllPlacesAndLinks();
                        widget.onDataChanged?.call();
                        if (mounted) nav.pop();
                      },
                    ),
                    FinaMapThemeHelper.divider(t),
                    ListTile(
                      leading: Icon(
                        EzLucide.refreshCw,
                        size: 18,
                        color: t.textPrimary,
                      ),
                      title: Text(
                        'Xóa bộ nhớ đệm bản đồ',
                        style: TextStyle(fontSize: 14, color: t.textPrimary),
                      ),
                      onTap: () {
                        widget.onClearLocalCache?.call();
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dangerBtn(
    PluginThemeSnapshot t, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, size: 18, color: t.expense),
      title: Text(
        label,
        style: TextStyle(fontSize: 14, color: t.expense),
      ),
      onTap: onTap,
    );
  }
}
