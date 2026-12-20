// Path: lib/features/settings/components/health_ring.dart
import 'dart:math' as math;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'settings_tokens.dart';

enum HealthStatus {
  healthy,
  warning,
  error,
}

@immutable
class HealthSubsystem {
  const HealthSubsystem({
    required this.id,
    required this.label,
    required this.statusText,
    required this.status,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String id;
  final String label;
  final String statusText;
  final HealthStatus status;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Segmented circular ring visualizing live subsystem health (Auto-capture,
/// Sync, Backup, AI, Update). Each segment uses semantic token colors.
class HealthRing extends StatelessWidget {
  const HealthRing({
    super.key,
    required this.subsystems,
    this.size = 44,
    this.strokeWidth = 5.0,
  });

  final List<HealthSubsystem> subsystems;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final int healthyCount = subsystems
        .where((HealthSubsystem s) => s.status == HealthStatus.healthy)
        .length;
    final bool allHealthy = healthyCount == subsystems.length;
    final bool hasError = subsystems
        .any((HealthSubsystem s) => s.status == HealthStatus.error);

    final List<Color> segmentColors = subsystems.map((HealthSubsystem s) {
      switch (s.status) {
        case HealthStatus.healthy:
          return t.healthy;
        case HealthStatus.warning:
          return t.warning;
        case HealthStatus.error:
          return t.danger;
      }
    }).toList(growable: false);

    final IconData centerIcon = allHealthy
        ? Icons.check_rounded
        : (hasError ? Icons.priority_high_rounded : Icons.info_outline_rounded);
    final Color centerColor = allHealthy
        ? t.healthy
        : (hasError ? t.danger : t.warning);

    return Semantics(
      label: '${'settings_v3.health_sheet_title'.tr()}: '
          '$healthyCount/${subsystems.length} ${'settings_v3.health_ok'.tr()}',
      child: RepaintBoundary(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              CustomPaint(
                size: Size.square(size),
                painter: _HealthRingPainter(
                  segmentColors: segmentColors,
                  trackColor: t.borderSubtle,
                  strokeWidth: strokeWidth,
                ),
              ),
              Icon(
                centerIcon,
                size: size * 0.42,
                color: centerColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthRingPainter extends CustomPainter {
  const _HealthRingPainter({
    required this.segmentColors,
    required this.trackColor,
    required this.strokeWidth,
  });

  final List<Color> segmentColors;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final int count = segmentColors.isEmpty ? 1 : segmentColors.length;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    const double gapRadians = 0.22;
    final double sweep = (2 * math.pi - count * gapRadians) / count;
    double startAngle = -math.pi / 2 + gapRadians / 2;

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < count; i++) {
      paint.color = segmentColors.isEmpty ? trackColor : segmentColors[i];
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep + gapRadians;
    }
  }

  @override
  bool shouldRepaint(covariant _HealthRingPainter oldDelegate) {
    if (oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.segmentColors.length != segmentColors.length) {
      return true;
    }
    for (int i = 0; i < segmentColors.length; i++) {
      if (oldDelegate.segmentColors[i] != segmentColors[i]) return true;
    }
    return false;
  }
}

/// Top strip card on the Settings Control Center.
/// Compact single line when everything is healthy; expands cleanly with a
/// direct action CTA when any subsystem needs attention.
class HealthStripCard extends StatelessWidget {
  const HealthStripCard({
    super.key,
    required this.subsystems,
    required this.onOpenSheet,
  });

  final List<HealthSubsystem> subsystems;
  final VoidCallback onOpenSheet;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final List<HealthSubsystem> issues = subsystems
        .where((HealthSubsystem s) => s.status != HealthStatus.healthy)
        .toList(growable: false);
    final bool allGood = issues.isEmpty;
    final HealthSubsystem? primaryIssue = issues.isNotEmpty ? issues.first : null;
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 220));

    return Pressable(
      haptic: Haptic.tap,
      semanticsLabel: allGood
          ? 'settings_v3.health_all_good'.tr()
          : 'settings_v3.health_needs_attention'.tr(),
      onTap: onOpenSheet,
      child: AnimatedSize(
        duration: duration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: t.buildCardSurface(
          allowGlass: true,
          padding: const EdgeInsets.all(16),
          borderColorOverride: allGood
              ? null
              : (primaryIssue!.status == HealthStatus.error
                  ? t.danger.withOpacity(0.45)
                  : t.warning.withOpacity(0.45)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  HealthRing(subsystems: subsystems, size: 42, strokeWidth: 4.5),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          allGood
                              ? 'settings_v3.health_all_good'.tr()
                              : 'settings_v3.health_needs_attention'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                          ),
                        ),
                        if (!allGood && primaryIssue != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            '${primaryIssue.label}: ${primaryIssue.statusText}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: t.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: t.textSecondary,
                  ),
                ],
              ),
              if (!allGood &&
                  primaryIssue != null &&
                  primaryIssue.onAction != null) ...<Widget>[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton(
                    onPressed: () {
                      HapticService.instance.play(Haptic.tap);
                      primaryIssue.onAction!();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primaryButtonBg,
                      foregroundColor: t.primaryButtonFg,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(t.pillRadius),
                      ),
                    ),
                    child: Text(
                      primaryIssue.actionLabel ??
                          'settings_v3.health_action_fix'.tr(),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet showing detailed live status of all 5 subsystems with one
/// targeted action per row and a manual refresh button.
class HealthSheet extends StatelessWidget {
  const HealthSheet({
    super.key,
    required this.subsystems,
    required this.onRefresh,
  });

  final List<HealthSubsystem> subsystems;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: t.borderSubtle,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                HealthRing(subsystems: subsystems, size: 48, strokeWidth: 5),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'settings_v3.health_sheet_title'.tr(),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'settings_v3.health_sheet_subtitle'.tr(),
                        style: TextStyle(
                          fontSize: 13,
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'settings_v3.health_refresh'.tr(),
                  onPressed: () {
                    HapticService.instance.play(Haptic.tap);
                    onRefresh();
                  },
                  icon: Icon(Icons.refresh_rounded, color: t.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (int i = 0; i < subsystems.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 8),
              _HealthSubsystemRow(subsystem: subsystems[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _HealthSubsystemRow extends StatelessWidget {
  const _HealthSubsystemRow({required this.subsystem});

  final HealthSubsystem subsystem;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Color statusColor;
    final Color statusBg;
    final IconData statusIcon;

    switch (subsystem.status) {
      case HealthStatus.healthy:
        statusColor = t.healthy;
        statusBg = t.healthySoft;
        statusIcon = Icons.check_circle_rounded;
        break;
      case HealthStatus.warning:
        statusColor = t.warning;
        statusBg = t.warningSoft;
        statusIcon = Icons.warning_amber_rounded;
        break;
      case HealthStatus.error:
        statusColor = t.danger;
        statusBg = t.dangerSoft;
        statusIcon = Icons.error_outline_rounded;
        break;
    }

    return t.buildCardSurface(
      radius: t.smallRadius,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: statusBg,
              shape: t.iconChipCircular ? BoxShape.circle : BoxShape.rectangle,
              borderRadius:
                  t.iconChipCircular ? null : BorderRadius.circular(10),
            ),
            child: Icon(subsystem.icon, size: 18, color: statusColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        subsystem.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(statusIcon, size: 14, color: statusColor),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subsystem.statusText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                ),
              ],
            ),
          ),
          if (subsystem.onAction != null) ...<Widget>[
            const SizedBox(width: 8),
            TextButton(
              onPressed: () {
                HapticService.instance.play(Haptic.tap);
                Navigator.of(context).pop();
                subsystem.onAction!();
              },
              style: TextButton.styleFrom(
                foregroundColor: t.accent,
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(
                subsystem.actionLabel ?? 'settings_v3.health_action_open'.tr(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
