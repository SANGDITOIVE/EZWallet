import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Cinematic Bump-style Replay control bar:
/// - Plays chronological track points (or pixel centroids for legacy days)
/// - Shows timestamp & active place name
/// - Speeds: `0.5x / 1x / 2x / 4x`
/// - Surfaces `"Theo dõi lại"` when user manually pans away during playback
class FinaMapReplayBar extends StatelessWidget {
  final int totalSteps;
  final int currentStep;
  final DateTime? currentTimestamp;
  final String? currentPlaceName;
  final int unlockedCount;
  final bool isPlaying;
  final bool isFollowingCamera;
  final double speed; // 0.5 | 1.0 | 2.0 | 4.0
  final ValueChanged<int> onStepChanged;
  final VoidCallback onTogglePlay;
  final VoidCallback onCycleSpeed;
  final VoidCallback onRecenterFollow;
  final VoidCallback onClose;

  const FinaMapReplayBar({
    super.key,
    required this.totalSteps,
    required this.currentStep,
    this.currentTimestamp,
    this.currentPlaceName,
    required this.unlockedCount,
    required this.isPlaying,
    required this.isFollowingCamera,
    required this.speed,
    required this.onStepChanged,
    required this.onTogglePlay,
    required this.onCycleSpeed,
    required this.onRecenterFollow,
    required this.onClose,
  });

  String _speedLabel() {
    if (speed == 0.5) return '0.5x';
    return '${speed.round()}x';
  }

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final maxStep = totalSteps <= 1 ? 1 : totalSteps - 1;
    final clamped = currentStep.clamp(0, maxStep);
    final timeLabel = currentTimestamp != null
        ? DateFormat('dd/MM · HH:mm').format(currentTimestamp!.toLocal())
        : '—';
    final subLabel = (currentPlaceName != null && currentPlaceName!.isNotEmpty)
        ? '$currentPlaceName · $unlockedCount ô'
        : '$unlockedCount ô đã mở';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isFollowingCamera)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.center,
              child: FilledButton.icon(
                key: const Key('finamap_replay_refollow_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: t.pillBg,
                  foregroundColor: t.pillFg,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () {
                  HapticService.instance.play(Haptic.tap);
                  onRecenterFollow();
                },
                icon: const Icon(Icons.my_location_rounded, size: 15),
                label: const Text(
                  'Theo dõi lại',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: FinaMapThemeHelper.cardDecoration(t),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticService.instance.play(Haptic.tap);
                      onTogglePlay();
                    },
                    icon: Icon(
                      isPlaying ? EzLucide.pause : EzLucide.play,
                      size: 18,
                      color: t.accent,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          timeLabel,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                            fontFeatures: FinaMapThemeHelper.tabularNums,
                          ),
                        ),
                        Text(
                          subLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: t.textSecondary,
                            fontFeatures: FinaMapThemeHelper.tabularNums,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticService.instance.play(Haptic.select);
                      onCycleSpeed();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: t.bgElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.borderSubtle, width: 0.75),
                      ),
                      child: Text(
                        _speedLabel(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                          fontFeatures: FinaMapThemeHelper.tabularNums,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticService.instance.play(Haptic.tap);
                      onClose();
                    },
                    icon: Icon(EzLucide.x, size: 17, color: t.textSecondary),
                  ),
                ],
              ),
              Slider(
                min: 0,
                max: maxStep.toDouble(),
                value: clamped.toDouble(),
                activeColor: t.accent,
                onChanged: (v) => onStepChanged(v.round()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
