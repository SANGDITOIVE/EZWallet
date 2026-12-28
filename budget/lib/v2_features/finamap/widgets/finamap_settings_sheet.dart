import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/services/finamap_native_bridge.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_sync_policy.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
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
          content: Text(
            'Cần cấp quyền vị trí khi mở ứng dụng trước khi bật tự động cào ngầm.',
          ),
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
            'Cho phép vị trí "Luôn cho phép"',
            style: TextStyle(color: t.textPrimary, fontSize: 16),
          ),
          content: Text(
            'Để tự động cào sáng các cung đường khi bạn tắt màn hình giống Bump, Android yêu cầu chọn quyền vị trí "Luôn cho phép" cho EZwallet. Chế độ này dùng tần suất tiết kiệm pin và luôn mặc định tắt trên thiết bị mới.',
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
              'Mở cài đặt quyền ứng dụng',
              style: TextStyle(color: t.textPrimary, fontSize: 16),
            ),
            content: Text(
              'Trên Android 11+, bạn cần vào Cài đặt → Quyền → Vị trí → chọn "Luôn cho phép" thủ công.',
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
                  'Tắt đồng bộ đa thiết bị FinaMap',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Bạn muốn xử lý dữ liệu FinaMap đã có trên Google Drive Delta Sync như thế nào?',
                  style: TextStyle(fontSize: 13.5, color: t.textSecondary),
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
                    child: const Text('Chỉ dừng trên máy này (giữ Drive)'),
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
                    child: const Text('Xóa FinaMap trên Drive Delta Sync'),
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

  Future<void> _setDevicePref(String key, bool value) async {
    try {
      await sharedPreferences.setBool(key, value);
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
                'Cài đặt & Quyền riêng tư FinaMap',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // Bump-style automatic background scratch toggle (strictly device-local).
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Tự động cào bản đồ ngầm (kiểu Bump)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Tự động mở khóa các cung đường khi bỏ điện thoại trong túi (dùng chế độ tiết kiệm pin). Mặc định tắt trên thiết bị mới / sau khi khôi phục sao lưu.',
                        style: TextStyle(
                          fontSize: 12,
                          color: t.textSecondary,
                          height: 1.32,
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
                        style: TextStyle(fontSize: 13.5, color: t.textPrimary),
                      ),
                      subtitle: Text(
                        'Chỉ hiện tên quán khi phóng to (cài đặt riêng thiết bị)',
                        style: TextStyle(fontSize: 11.5, color: t.textSecondary),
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

              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Đồng bộ đa thiết bị (Delta Sync) cho FinaMap',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Khi tắt sẽ chặn cả tải lên lẫn tải xuống trên Delta Sync.',
                        style: TextStyle(fontSize: 12, color: t.textSecondary),
                      ),
                      value: _deltaSyncEnabled,
                      onChanged: _onToggleDeltaSync,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: t.warningSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Lưu ý: Công tắc này chỉ tắt đồng bộ đa thiết bị (Delta Sync). Chức năng Sao lưu toàn bộ cơ sở dữ liệu (.sqlite) lên Google Drive vẫn bao gồm dữ liệu đang lưu trên máy.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: t.warning,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    SwitchListTile(
                      activeColor: t.accent,
                      title: Text(
                        'Gợi ý từ thông báo ngân hàng',
                        style: TextStyle(fontSize: 13.5, color: t.textPrimary),
                      ),
                      subtitle: Text(
                        'Lưu nháp gợi ý cục bộ trước khi duyệt (cài đặt riêng thiết bị)',
                        style: TextStyle(fontSize: 11.5, color: t.textSecondary),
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
                        'Gợi ý địa điểm khi nhập giọng nói',
                        style: TextStyle(fontSize: 13.5, color: t.textPrimary),
                      ),
                      subtitle: Text(
                        'So khớp cục bộ, không gửi danh sách quán lên AI đám mây',
                        style: TextStyle(fontSize: 11.5, color: t.textSecondary),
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
              Container(
                decoration: FinaMapThemeHelper.cardDecoration(t),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        EzLucide.shieldCheck,
                        size: 18,
                        color: t.textPrimary,
                      ),
                      title: Text(
                        'Trạng thái quyền vị trí',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Vị trí khi mở app: ${_permStatus.hasAnyLocationPermission ? "Đã cấp" : "Chưa"} · Vị trí ngầm (Luôn cho phép): ${_permStatus.backgroundGranted ? "Đã cấp" : "Chưa"}',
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
                      label: 'Xóa toàn bộ lịch sử vùng cào (tăng clearEpoch)',
                      onTap: () async {
                        final nav = Navigator.of(context);
                        await widget.repository.clearAllPixelHistory();
                        widget.onDataChanged?.call();
                        if (mounted) nav.pop();
                      },
                    ),
                    FinaMapThemeHelper.divider(t),
                    _dangerBtn(
                      t,
                      icon: EzLucide.trash2,
                      label: 'Xóa toàn bộ địa điểm & liên kết (giữ vùng cào)',
                      onTap: () async {
                        final nav = Navigator.of(context);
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
                        'Xóa bộ nhớ đệm POI / bản đồ cục bộ',
                        style: TextStyle(fontSize: 13.5, color: t.textPrimary),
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
        style: TextStyle(fontSize: 13.5, color: t.expense),
      ),
      onTap: onTap,
    );
  }
}
