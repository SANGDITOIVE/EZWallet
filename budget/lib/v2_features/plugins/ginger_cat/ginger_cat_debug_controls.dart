import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_state_machine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Compact debug-only controller for testing Mèo GINGER animations, speed,
/// geometry branch, and local v1.1.0 installation on Android debug builds.
/// Completely omitted in Release builds (`!kDebugMode`).
class GingerCatDebugControls extends StatefulWidget {
  const GingerCatDebugControls({
    super.key,
    required this.currentPhase,
    required this.isFullScript,
    required this.speedMultiplier,
    required this.usingSprites,
    required this.textWidth,
    required this.catBodyWidth,
    required this.availableWidth,
    required this.onJumpToPhase,
    required this.onToggleSpeed,
    this.onInstallLocalV110,
    this.forceShowForTest = false,
  });

  final GingerCatPhase currentPhase;
  final bool isFullScript;
  final double speedMultiplier;
  final bool usingSprites;
  final double textWidth;
  final double catBodyWidth;
  final double availableWidth;
  final ValueChanged<GingerCatPhase> onJumpToPhase;
  final VoidCallback onToggleSpeed;
  final Future<String?> Function()? onInstallLocalV110;
  final bool forceShowForTest;

  @override
  State<GingerCatDebugControls> createState() => _GingerCatDebugControlsState();
}

class _GingerCatDebugControlsState extends State<GingerCatDebugControls> {
  bool _expanded = false;
  bool _installing = false;
  String? _statusMsg;

  Future<void> _handleInstallLocal() async {
    final cb = widget.onInstallLocalV110;
    if (cb == null || _installing) return;
    setState(() {
      _installing = true;
      _statusMsg = null;
    });
    final msg = await cb();
    if (!mounted) return;
    setState(() {
      _installing = false;
      _statusMsg = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode && !widget.forceShowForTest) {
      return const SizedBox.shrink();
    }
    final t = context.appTokens;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _expanded = !_expanded),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: t.cardBorder, width: 0.75),
                  ),
                  child: Text(
                    'GINGER Debug · ${widget.currentPhase.shortLabel} · ${widget.speedMultiplier.toInt()}x · ${widget.isFullScript ? "FULL" : "SHORT"}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: t.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: widget.onToggleSpeed,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.speedMultiplier > 1.0
                        ? t.accent.withOpacity(0.14)
                        : t.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: t.cardBorder, width: 0.75),
                  ),
                  child: Text(
                    widget.speedMultiplier > 1.0 ? '2x' : '1x',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: widget.speedMultiplier > 1.0
                          ? t.accent
                          : t.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_expanded) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.cardBorder, width: 0.75),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'textW=${widget.textWidth.toStringAsFixed(0)} · catW=${widget.catBodyWidth.toStringAsFixed(0)} · stageW=${widget.availableWidth.toStringAsFixed(0)} · ${widget.usingSprites ? "sprites" : "placeholder"}',
                    style: TextStyle(
                      fontSize: 10,
                      color: t.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final phase in GingerCatPhase.values)
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => widget.onJumpToPhase(phase),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: widget.currentPhase == phase
                                  ? t.accent.withOpacity(0.14)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: widget.currentPhase == phase
                                    ? t.accent
                                    : t.cardBorder,
                                width: 0.75,
                              ),
                            ),
                            child: Text(
                              phase.shortLabel,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: widget.currentPhase == phase
                                    ? t.accent
                                    : t.textPrimary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (widget.onInstallLocalV110 != null) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _installing ? null : _handleInstallLocal,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: t.accent.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: t.accent, width: 0.75),
                        ),
                        child: Text(
                          _installing
                              ? 'Đang cài v1.1.0 cục bộ...'
                              : 'Cài v1.1.0 cục bộ (Debug)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: t.accent,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _statusMsg!,
                      style: TextStyle(fontSize: 10, color: t.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
