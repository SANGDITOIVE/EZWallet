import 'package:budget/colors.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/widgets/app_background.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/selectColor.dart';
import 'package:budget/widgets/util/checkWidgetLaunch.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Unified appearance customization block in Settings.
/// Combines the 5-theme SenUI Background Gallery and Solid Color (no background)
/// into one mutually exclusive area:
/// - Selecting a Background Theme disables Solid Color and syncs all native app
///   colors to that theme's signature tone.
/// - Selecting Solid Color removes the background (`none`) and syncs all native
///   app colors (including the center `+` button) to the chosen solid color.
class AppearanceGalleryBlock extends StatefulWidget {
  const AppearanceGalleryBlock({super.key});

  @override
  State<AppearanceGalleryBlock> createState() => _AppearanceGalleryBlockState();
}

class _AppearanceGalleryBlockState extends State<AppearanceGalleryBlock> {
  AppBackgroundThemeId _lastSelectedTheme = AppBackgroundThemeId.aurora;
  final DistortionWaveController _waveController = DistortionWaveController();
  Color? _waveColor;
  Offset _waveOrigin = const Offset(0.5, 0.5);

  static const List<Color> _solidSwatches = [
    Color(0xFF0075DE), // EZwallet / Notion Blue (default)
    Color(0xFF16A34A), // Emerald Green
    Color(0xFF0D9488), // Teal
    Color(0xFF0284C7), // Sky Cyan
    Color(0xFF4F46E5), // Indigo
    Color(0xFF7C3AED), // Deep Purple
    Color(0xFFC026D3), // Fuchsia / Purple
    Color(0xFFE11D48), // Rose / Red
    Color(0xFFEA580C), // Sunset Orange
    Color(0xFFD97706), // Warm Amber
    Color(0xFF475569), // Slate Monochrome
  ];

  @override
  void initState() {
    super.initState();
    final active = AppBackgroundThemes.activeId;
    if (active != AppBackgroundThemeId.none) {
      _lastSelectedTheme = active;
    }
  }

  void _selectBackgroundTheme(AppBackgroundThemeSpec spec,
      {Offset? waveOrigin}) {
    HapticFeedback.selectionClick();
    _lastSelectedTheme = spec.id;
    _waveColor = spec.tokens.accent;
    if (waveOrigin != null) _waveOrigin = waveOrigin;
    updateSettings(
      AppBackgroundThemes.settingKey,
      spec.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) {
      setState(() {});
      _waveController.play(originNormalized: _waveOrigin);
    }
  }

  void _selectSolidMode([Color? specificColor, Offset? waveOrigin]) {
    HapticFeedback.selectionClick();
    _waveColor = specificColor ?? Theme.of(context).colorScheme.primary;
    if (waveOrigin != null) _waveOrigin = waveOrigin;
    // Do NOT mutate appStateSettings before updateSettings() — otherwise
    // updateSettings checks `isChanged == false` and skips refreshAppState().
    updateSettings(
      AppBackgroundThemes.settingKey,
      'none',
      updateGlobalState: specificColor == null,
      forceGlobalStateUpdate: specificColor == null,
    );
    if (specificColor != null) {
      updateSettings(
        'accentSystemColor',
        false,
        updateGlobalState: false,
      );
      updateSettings(
        'accentColor',
        toHexString(specificColor),
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
    }
    updateWidgetColorsAndText(context);
    if (mounted) {
      setState(() {});
      _waveController.play(originNormalized: _waveOrigin);
    }
  }

  void _openCustomColorPicker(Color currentSolid) {
    openBottomSheet(
      context,
      useParentContextForTheme: false,
      PopupFramework(
        title: 'select-color'.tr(),
        child: SelectColor(
          selectableColorsList: selectableAccentColors(context),
          includeThemeColor: false,
          selectedColor: currentSolid,
          setSelectedColor: (color) {
            if (color != null) {
              _selectSolidMode(color);
            }
          },
          useSystemColorPrompt: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isVi = isVietnameseLocale(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppBackgroundThemeId activeThemeId = AppBackgroundThemes.activeId;
    final AppBackgroundThemeSpec? activeSpec = AppBackgroundThemes.activeSpec;
    final bool isThemeMode = activeThemeId != AppBackgroundThemeId.none;
    final Color currentSolidColor = HexColor(
      appStateSettings['accentColor']?.toString(),
      defaultColor: const Color(0xFF0075DE),
    ).withOpacity(1);

    final AppThemeTokens tokens = context.appTokens;
    final Color cardBg = tokens.surface;
    final Color cardBorder = tokens.cardBorder;
    final Color segBg = isDark
        ? Colors.white.withOpacity(0.06)
        : Colors.black.withOpacity(0.05);
    final Color titleColor = tokens.textPrimary;
    final Color subtitleColor = tokens.textSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cardBorder, width: 1),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primary.withOpacity(isDark ? 0.20 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isThemeMode
                        ? Icons.auto_awesome_rounded
                        : Icons.palette_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVi ? 'Chủ đề nền & Màu sắc' : 'Background & Color',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        isThemeMode && activeSpec != null
                            ? (isVi
                                ? 'Đang dùng nền: ${activeSpec.displayName(isVi: true)}'
                                : 'Active theme: ${activeSpec.displayName(isVi: false)}')
                            : (isVi
                                ? 'Màu tĩnh (không nền)'
                                : 'Solid color (no background)'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subtitleColor,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                // Live accent color indicator dot
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? Colors.white24 : Colors.black12,
                      width: 1.5,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Mutually exclusive mode switcher: Background Themes vs Solid Color
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: segBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeTabButton(
                      label: isVi ? 'Chủ đề nền (5)' : 'Themes (5)',
                      icon: Icons.wallpaper_rounded,
                      selected: isThemeMode,
                      accentColor: scheme.primary,
                      isDark: isDark,
                      onTap: () {
                        if (!isThemeMode) {
                          final spec = AppBackgroundThemes.specForId(
                                _lastSelectedTheme,
                              ) ??
                              AppBackgroundThemes.aurora;
                          _selectBackgroundTheme(spec);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ModeTabButton(
                      label: isVi ? 'Màu tĩnh' : 'Solid Color',
                      icon: Icons.color_lens_rounded,
                      selected: !isThemeMode,
                      accentColor: scheme.primary,
                      isDark: isDark,
                      onTap: () {
                        if (isThemeMode) {
                          _selectSolidMode();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Body: either 5-theme gallery OR solid color picker (mutually exclusive)
            DistortionWave(
              controller: _waveController,
              type: DistortionWaveType.center,
              palette: DistortionWavePalette.colorful,
              customColor: _waveColor ?? scheme.primary,
              sourceNormalized: _waveOrigin,
              waveStyle: DistortionWaveStyle.subtle,
              cornerRadius: 14,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: isThemeMode
                    ? _buildThemeGallery(
                        context,
                        isVi: isVi,
                        isDark: isDark,
                        activeId: activeThemeId,
                        subtitleColor: subtitleColor,
                      )
                    : _buildSolidColorSection(
                        context,
                        isVi: isVi,
                        isDark: isDark,
                        currentSolidColor: currentSolidColor,
                        subtitleColor: subtitleColor,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeGallery(
    BuildContext context, {
    required bool isVi,
    required bool isDark,
    required AppBackgroundThemeId activeId,
    required Color subtitleColor,
  }) {
    return Column(
      key: const ValueKey('appearance-mode-themes'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 186,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: AppBackgroundThemes.gallery.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final spec = AppBackgroundThemes.gallery[index];
              final bool isSelected = spec.id == activeId;
              final Color toneColor = spec.tokens.accent;

              return GestureDetector(
                onTap: () => _selectBackgroundTheme(
                  spec,
                  waveOrigin: Offset(
                    ((index + 0.5) / AppBackgroundThemes.gallery.length)
                        .clamp(0.12, 0.88),
                    0.46,
                  ),
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 118,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? toneColor
                          : (isDark
                              ? Colors.white.withOpacity(0.14)
                              : Colors.black.withOpacity(0.10)),
                      width: isSelected ? 2.4 : 1.0,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: toneColor.withOpacity(0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AppBackgroundPreview(tokens: spec.tokens),
                        // Miniature card preview showing surface + accent harmony
                        Positioned(
                          left: 10,
                          right: 10,
                          top: 42,
                          bottom: 38,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: spec.tokens.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: spec.tokens.cardBorder,
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 34,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: spec.tokens.textSecondary
                                        .withOpacity(0.35),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Container(
                                  width: 58,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: spec.tokens.textPrimary
                                        .withOpacity(0.78),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                Row(
                                  children: [
                                    Container(
                                      width: 14,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: spec.tokens.income,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Container(
                                      width: 14,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: spec.tokens.expense,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Top-right selection badge
                        if (isSelected)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: toneColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: spec.tokens.isDark
                                    ? const Color(0xFF0A141E)
                                    : Colors.white,
                              ),
                            ),
                          ),
                        // Bottom label + native tone dot
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 8,
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: toneColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: spec.tokens.isDark
                                        ? Colors.white54
                                        : Colors.white,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  spec.displayName(isVi: isVi),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: spec.tokens.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Text(
          isVi
              ? 'Màu giao diện và nút + sẽ tự động đồng bộ theo tông chính của chủ đề.'
              : 'App accents and the + button automatically adapt to the selected theme tone.',
          style: TextStyle(
            fontSize: 12,
            color: subtitleColor,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildSolidColorSection(
    BuildContext context, {
    required bool isVi,
    required bool isDark,
    required Color currentSolidColor,
    required Color subtitleColor,
  }) {
    final bool isCustomSelected = !_solidSwatches
        .any((c) => c.value == currentSolidColor.value);

    return Column(
      key: const ValueKey('appearance-mode-solid'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final color in _solidSwatches)
              _SolidColorSwatch(
                color: color,
                selected: color.value == currentSolidColor.value,
                isDark: isDark,
                onTap: () {
                  final idx = _solidSwatches.indexOf(color);
                  _selectSolidMode(
                    color,
                    Offset(
                      (((idx % 6) + 0.5) / 6.0).clamp(0.12, 0.88),
                      idx < 6 ? 0.35 : 0.72,
                    ),
                  );
                },
              ),
            // Custom color picker trigger
            GestureDetector(
              onTap: () => _openCustomColorPicker(currentSolidColor),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isCustomSelected
                      ? null
                      : const SweepGradient(
                          colors: [
                            Color(0xFFEF4444),
                            Color(0xFFF59E0B),
                            Color(0xFF10B981),
                            Color(0xFF3B82F6),
                            Color(0xFF8B5CF6),
                            Color(0xFFEF4444),
                          ],
                        ),
                  color: isCustomSelected ? currentSolidColor : null,
                  border: Border.all(
                    color: isCustomSelected
                        ? (isDark ? Colors.white : Colors.black87)
                        : (isDark ? Colors.white24 : Colors.black12),
                    width: isCustomSelected ? 2.4 : 1.2,
                  ),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: isCustomSelected
                      ? (currentSolidColor.computeLuminance() > 0.65
                          ? Colors.black
                          : Colors.white)
                      : Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          isVi
              ? 'Không dùng hình nền — đồng bộ màu tĩnh cho toàn bộ ứng dụng và nút +.'
              : 'No background — syncs your solid color across all controls and the + button.',
          style: TextStyle(
            fontSize: 12,
            color: subtitleColor,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color accentColor;
  final bool isDark;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accentColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF232836) : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9.5),
          boxShadow: selected && !isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? accentColor
                  : (isDark ? Colors.white60 : Colors.black54),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? (isDark ? Colors.white : const Color(0xFF111827))
                      : (isDark ? Colors.white60 : Colors.black54),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SolidColorSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _SolidColorSwatch({
    required this.color,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color checkColor =
        color.computeLuminance() > 0.65 ? Colors.black : Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? (isDark ? Colors.white : const Color(0xFF111827))
                : (isDark ? Colors.white24 : Colors.black12),
            width: selected ? 2.6 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.36),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 20,
                color: checkColor,
              )
            : null,
      ),
    );
  }
}
