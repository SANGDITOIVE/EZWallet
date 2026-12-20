// Path: lib/features/settings/components/live_preview_card.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_style_spec.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'settings_tokens.dart';

/// Miniature live Home card rendered with REAL tokens (zero static images).
/// - Wrapped in [RepaintBoundary] for <= 8ms frame budget.
/// - Smoothly lerps colors/radii when switching styles/brightness/light-glass.
/// - Horizontal swipe switches OKX <-> Pocket Glass directly when Pro is active.
/// - Respects Reduce Motion.
class LivePreviewCard extends StatelessWidget {
  const LivePreviewCard({
    super.key,
    required this.isPro,
    required this.proStyle,
    required this.isDark,
    required this.lightGlass,
    required this.onSwipeProStyle,
  });

  final bool isPro;
  final ProStyle proStyle;
  final bool isDark;
  final bool lightGlass;
  final ValueChanged<ProStyle> onSwipeProStyle;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens outer = SettingsVisualTokens.of(context);
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 240));

    final Brightness previewBrightness =
        isDark ? Brightness.dark : Brightness.light;
    final ProTokens? previewPro =
        isPro ? ProTokens.resolve(proStyle, previewBrightness) : null;
    final ProStyleSpec? previewSpec =
        isPro ? ProStyleSpec.forStyle(proStyle) : null;
    final AppThemeTokens classicTokens =
        AppBackgroundThemes.activeSpec?.tokens ?? context.appTokens;

    final Color canvasBg = previewPro?.bgBase ??
        (isDark ? const Color(0xFF121620) : const Color(0xFFF4F6FA));
    final Color? canvasGradBottom = previewPro?.bgGradientBottom;
    final Color cardBg = previewPro != null
        ? (previewSpec!.glassEnabled && !lightGlass
            ? previewPro.glassFill
            : previewPro.surface)
        : classicTokens.surface;
    final Color cardBorder = previewPro != null
        ? (previewSpec!.glassEnabled && !lightGlass
            ? previewPro.glassBorder
            : previewPro.borderSubtle)
        : classicTokens.cardBorder;
    final Color textPrimary =
        previewPro?.textPrimary ?? classicTokens.textPrimary;
    final Color textSecondary =
        previewPro?.textSecondary ?? classicTokens.textSecondary;
    final Color accent =
        previewPro?.accent ?? Theme.of(context).colorScheme.primary;
    final Color incomeColor = previewPro?.income ?? classicTokens.income;
    final Color expenseColor = previewPro?.expense ?? classicTokens.expense;
    final double innerRadius = previewSpec?.smallCardRadius ?? 14.0;
    final Color pillBg = previewPro != null
        ? (previewSpec!.buttonStyle == ProButtonStyle.pillMonochrome
            ? previewPro.pillSelectedBg
            : previewPro.brandLime)
        : accent;
    final Color pillFg = previewPro != null
        ? (previewSpec!.buttonStyle == ProButtonStyle.pillMonochrome
            ? previewPro.pillSelectedFg
            : previewPro.textOnAccent)
        : Theme.of(context).colorScheme.onPrimary;

    final String activeBadge = isPro
        ? (proStyle == ProStyle.pocketGlass
            ? 'settings_v3.status.pro_pocket'.tr()
            : 'settings_v3.status.pro_okx'.tr())
        : 'settings_v3.status.classic'.tr();

    return RepaintBoundary(
      child: GestureDetector(
        onHorizontalDragEnd: isPro
            ? (DragEndDetails details) {
                final double v = details.primaryVelocity ?? 0;
                if (v.abs() < 120) return;
                final ProStyle next = proStyle == ProStyle.okx
                    ? ProStyle.pocketGlass
                    : ProStyle.okx;
                HapticService.instance.play(Haptic.select);
                onSwipeProStyle(next);
              }
            : null,
        child: outer.buildCardSurface(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'settings_v3.appearance.live_preview'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: outer.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: outer.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        activeBadge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: outer.accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Miniature Home canvas
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: canvasGradBottom == null ? canvasBg : null,
                  gradient: canvasGradBottom != null
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[canvasBg, canvasGradBottom],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(innerRadius + 4),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Mini balance card
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(innerRadius),
                        border: Border.all(color: cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                'EZwallet',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: textSecondary,
                                ),
                              ),
                              const Spacer(),
                              AnimatedContainer(
                                duration: duration,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: pillBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '+ 12.4%',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: pillFg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '24.850.000 ₫',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Mini progress bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 6,
                              child: Stack(
                                children: <Widget>[
                                  Container(color: cardBorder),
                                  FractionallySizedBox(
                                    widthFactor: 0.68,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: previewPro?.gradProgress ??
                                            LinearGradient(
                                              colors: <Color>[
                                                accent,
                                                incomeColor,
                                              ],
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Mini 2-column stats row
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _MiniStatPill(
                            duration: duration,
                            bg: cardBg,
                            border: cardBorder,
                            radius: innerRadius - 2,
                            dotColor: incomeColor,
                            label: '+8.2M',
                            textColor: textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniStatPill(
                            duration: duration,
                            bg: cardBg,
                            border: cardBorder,
                            radius: innerRadius - 2,
                            dotColor: expenseColor,
                            label: '-3.1M',
                            textColor: textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isPro) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.swipe_rounded,
                      size: 14,
                      color: outer.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'settings_v3.appearance.swipe_hint'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: outer.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  const _MiniStatPill({
    required this.duration,
    required this.bg,
    required this.border,
    required this.radius,
    required this.dotColor,
    required this.label,
    required this.textColor,
  });

  final Duration duration;
  final Color bg;
  final Color border;
  final double radius;
  final Color dotColor;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
