import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';

/// Displays a standardized bottom sheet containing a plugin's usage guide,
/// optional 16:9 showcase preview, app changes, and usage note.
Future<void> showPluginUsageGuideSheet(
  BuildContext context, {
  required String pluginId,
  required String pluginName,
  String description = '',
}) {
  final bool isVi = isVietnameseLocale(context);
  final t = PluginThemeBridge.fromContext(context);
  final meta = PluginCatalogMeta.forId(pluginId, isVi: isVi);
  final displayName = PluginCatalogMeta.displayNameOf(
    pluginId,
    pluginName,
    isVi: isVi,
  );
  final guide = PluginCatalogMeta.guideFor(
    pluginId,
    pluginName: displayName,
    description: description,
    isVi: isVi,
  );
  final String? artPath = PluginCatalogMeta.artAssetPathOf(pluginId);
  final bool isFullColor = PluginCatalogMeta.isFullColorArt(pluginId);
  final IconData fallbackIcon = PluginCatalogMeta.fallbackIconOf(pluginId);
  final String? previewUrl = PluginCatalogMeta.previewImageUrlOf(pluginId);

  Widget iconFallback() => Icon(
        fallbackIcon,
        size: 20,
        color: t.textPrimary,
      );

  Widget offlinePreviewFallback() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.bgElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.borderSubtle, width: 0.75),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.borderSubtle, width: 0.75),
              ),
              alignment: Alignment.center,
              child: artPath != null
                  ? Image.asset(
                      artPath,
                      width: isFullColor ? 32 : 26,
                      height: isFullColor ? 32 : 26,
                      fit: BoxFit.contain,
                      color: isFullColor ? null : t.textPrimary,
                      colorBlendMode: isFullColor ? null : BlendMode.srcIn,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (_, __, ___) => iconFallback(),
                    )
                  : iconFallback(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isVi ? 'Xem trước khi có mạng' : 'Preview available online',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  if (meta.shortTagline.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      meta.shortTagline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: t.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.bgElevated2,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: t.bgElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.borderSubtle, width: 0.75),
                      ),
                      alignment: Alignment.center,
                      child: artPath != null
                          ? Image.asset(
                              artPath,
                              width: isFullColor ? 32 : 26,
                              height: isFullColor ? 32 : 26,
                              fit: BoxFit.contain,
                              color: isFullColor ? null : t.textPrimary,
                              colorBlendMode:
                                  isFullColor ? null : BlendMode.srcIn,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, __, ___) => iconFallback(),
                            )
                          : iconFallback(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pluginName,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            isVi ? 'Hướng dẫn sử dụng' : 'Usage guide',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: t.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (previewUrl != null) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: t.bgElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.borderSubtle, width: 0.75),
                      ),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          previewUrl,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                Center(child: offlinePreviewFallback()),
                                const Align(
                                  alignment: Alignment.bottomCenter,
                                  child: LinearProgressIndicator(minHeight: 2),
                                ),
                              ],
                            );
                          },
                          errorBuilder: (_, __, ___) => Center(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: offlinePreviewFallback(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  guide.intro,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: t.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle),
                const SizedBox(height: 14),
                Text(
                  isVi ? 'Cách sử dụng' : 'How to use',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < guide.steps.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == guide.steps.length - 1 ? 0 : 10,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.bgElevated,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: t.borderSubtle, width: 0.75),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            guide.steps[i],
                            style: TextStyle(
                              fontSize: 13.5,
                              color: t.textSecondary,
                              height: 1.42,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (meta.whatChanges.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Divider(height: 0.75, thickness: 0.75, color: t.borderSubtle),
                  const SizedBox(height: 14),
                  Text(
                    isVi ? 'Thay đổi trong ứng dụng' : 'Changes in app',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final line in meta.whatChanges)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: t.textTertiary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              line,
                              style: TextStyle(
                                fontSize: 13,
                                color: t.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (meta.usageNote != null && meta.usageNote!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: t.bgElevated,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: t.borderSubtle, width: 0.75),
                    ),
                    child: Text(
                      meta.usageNote!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: t.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: t.pillBg,
                      foregroundColor: t.pillFg,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () {
                      HapticService.instance.play(Haptic.tap);
                      Navigator.of(ctx).pop();
                    },
                    child: Text(
                      isVi ? 'Đã hiểu' : 'Got it',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
