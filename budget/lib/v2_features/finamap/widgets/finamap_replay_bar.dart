import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/services/pixel_grid_engine.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Day-by-day pixel unlock replay control bar (Stage 2).
/// Explicitly clarifies that replay shows daily unlock progress, not minute-level routes.
class FinaMapReplayBar extends StatelessWidget {
  final int minDay;
  final int maxDay;
  final int currentDay;
  final int unlockedCount;
  final bool isPlaying;
  final int speed; // 1 | 3 | 10
  final ValueChanged<int> onDayChanged;
  final VoidCallback onTogglePlay;
  final VoidCallback onCycleSpeed;
  final VoidCallback onClose;

  const FinaMapReplayBar({
    super.key,
    required this.minDay,
    required this.maxDay,
    required this.currentDay,
    required this.unlockedCount,
    required this.isPlaying,
    required this.speed,
    required this.onDayChanged,
    required this.onTogglePlay,
    required this.onCycleSpeed,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final t = FinaMapThemeHelper.of(context);
    final date = PixelGridEngine.dayIndexToLocalDate(currentDay);
    final dateLabel = DateFormat('dd/MM/yyyy').format(date);
    final span = (maxDay - minDay).clamp(1, 65535);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: FinaMapThemeHelper.cardDecoration(t),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onTogglePlay,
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
                      '$dateLabel · $unlockedCount ô pixel',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                        fontFeatures: FinaMapThemeHelper.tabularNums,
                      ),
                    ),
                    Text(
                      'Phát lại mở ô theo ngày (không phải lộ trình theo phút)',
                      style: TextStyle(fontSize: 11, color: t.textTertiary),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onCycleSpeed,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: t.bgElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.borderSubtle, width: 0.75),
                  ),
                  child: Text(
                    '${speed}x',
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
                onPressed: onClose,
                icon: Icon(EzLucide.x, size: 17, color: t.textSecondary),
              ),
            ],
          ),
          Slider(
            min: minDay.toDouble(),
            max: (minDay + span).toDouble(),
            value: currentDay.clamp(minDay, minDay + span).toDouble(),
            activeColor: t.accent,
            onChanged: (v) => onDayChanged(v.round()),
          ),
        ],
      ),
    );
  }
}
