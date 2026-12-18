import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'in_app_update_controller.dart';
import 'in_app_update_models.dart';

Future<void> showInAppUpdateDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const InAppUpdateDialog(),
  );
}

class InAppUpdateDialog extends ConsumerWidget {
  const InAppUpdateDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(inAppUpdateControllerProvider);
    final controller = ref.read(inAppUpdateControllerProvider.notifier);
    final release = state.availableRelease;
    final isForced =
        release?.isForceFor(state.installedVersion.versionCode) ?? false;
    final isDownloading = state.phase == UpdatePhase.downloading;
    final canDismiss = !isForced && !isDownloading;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PopScope(
      canPop: canDismiss,
      child: AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        title: Row(
          children: [
            Icon(
              Icons.system_update_rounded,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isForced
                    ? 'v2.update.dialog_title_forced'.tr()
                    : 'v2.update.dialog_title'.tr(),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (release != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${state.installedVersion.displayLabel}  →  ${release.displayVersion}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'v2.update.dialog_keep_data_note'.tr(),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (release.changelog.isNotEmpty) ...[
                    Text(
                      'v2.update.dialog_changelog'.tr(),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      release.changelog,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
                if (state.phase == UpdatePhase.downloading) ...[
                  LinearProgressIndicator(
                    value: state.downloadProgress,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatDownloadProgress(state),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (state.phase == UpdatePhase.needsPermission) ...[
                  _NoticeBox(
                    icon: Icons.admin_panel_settings_rounded,
                    color: colorScheme.tertiary,
                    text: state.message ?? 'v2.update.msg_needs_permission'.tr(),
                  ),
                ],
                if (state.phase == UpdatePhase.readyToInstall &&
                    state.message != null) ...[
                  _NoticeBox(
                    icon: Icons.check_circle_outline_rounded,
                    color: colorScheme.primary,
                    text: state.message!,
                  ),
                ],
                if (state.phase == UpdatePhase.error &&
                    state.errorMessage != null) ...[
                  _NoticeBox(
                    icon: Icons.error_outline_rounded,
                    color: colorScheme.error,
                    text: state.errorMessage!,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: _buildActions(
          context: context,
          state: state,
          controller: controller,
          release: release,
          isForced: isForced,
        ),
      ),
    );
  }

  List<Widget> _buildActions({
    required BuildContext context,
    required InAppUpdateState state,
    required InAppUpdateController controller,
    required RemoteAppRelease? release,
    required bool isForced,
  }) {
    if (state.phase == UpdatePhase.downloading) {
      return [
        TextButton(
          onPressed: controller.cancelDownload,
          child: Text('v2.update.cancel_download'.tr()),
        ),
      ];
    }

    if (state.phase == UpdatePhase.needsPermission) {
      return [
        if (!isForced)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('v2.common.close'.tr()),
          ),
        OutlinedButton(
          onPressed: controller.retryInstall,
          child: Text('v2.update.retry_install'.tr()),
        ),
        FilledButton(
          onPressed: controller.openInstallPermissionSettings,
          child: Text('v2.update.open_perm_settings'.tr()),
        ),
      ];
    }

    if (state.phase == UpdatePhase.readyToInstall) {
      return [
        if (!isForced)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('v2.common.close'.tr()),
          ),
        FilledButton(
          onPressed: controller.retryInstall,
          child: Text('v2.update.reopen_installer'.tr()),
        ),
      ];
    }

    return [
      if (!isForced && release != null)
        TextButton(
          onPressed: () async {
            await controller.skipVersion(release.versionCode);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text('v2.update.skip_version'.tr()),
        ),
      if (!isForced)
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('v2.update.later'.tr()),
        ),
      FilledButton(
        onPressed: release == null ? null : controller.downloadAndInstall,
        child: Text(
          state.phase == UpdatePhase.error
              ? 'v2.common.retry'.tr()
              : 'v2.update.update_now'.tr(),
        ),
      ),
    ];
  }

  static String _formatDownloadProgress(InAppUpdateState state) {
    final receivedMb = (state.receivedBytes / (1024 * 1024)).toStringAsFixed(1);
    final total = state.totalBytes;
    if (total == null || total <= 0) {
      return 'v2.update.downloaded_mb'.tr(args: [receivedMb]);
    }
    final totalMb = (total / (1024 * 1024)).toStringAsFixed(1);
    final percent = ((state.downloadProgress ?? 0) * 100).round();
    return 'v2.update.downloading_progress'
        .tr(args: ['$percent', receivedMb, totalMb]);
  }
}

class _NoticeBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _NoticeBox({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
