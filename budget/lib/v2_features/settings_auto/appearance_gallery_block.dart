import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/app_background_themes.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/widgets/app_background.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/selectColor.dart';
import 'package:budget/widgets/util/checkWidgetLaunch.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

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

  void _selectAppStyle(AppStyle style) {
    final AppStyle current =
        AppStyle.parse(appStateSettings[ProSettingKeys.appStyle]);
    if (current == style) return;
    ProExperienceScope.hapticsOf(context).play(Haptic.select);
    updateSettings(
      ProSettingKeys.appStyle,
      style.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) {
      setState(() {});
    }
  }

  void _selectProStyle(ProStyle proStyle) {
    final ProStyle current =
        ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
    if (current == proStyle) return;
    ProExperienceScope.hapticsOf(context).play(Haptic.select);
    updateSettings(
      ProSettingKeys.proStyle,
      proStyle.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) {
      setState(() {});
    }
  }

  void _toggleProLightGlass(bool enabled) {
    ProExperienceScope.hapticsOf(context).play(Haptic.toggle);
    updateSettings(
      ProSettingKeys.proLightGlass,
      enabled,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    if (mounted) {
      setState(() {});
    }
  }

  void _toggleSubscriptionsStringCut(bool enabled) {
    ProExperienceScope.hapticsOf(context).play(Haptic.toggle);
    updateSettings(
      ProSettingKeys.subscriptionsStringCut,
      enabled,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    if (mounted) {
      setState(() {});
    }
  }

  void _selectProBrightness(AppBrightness brightness) {
    ProExperienceScope.hapticsOf(context).play(Haptic.select);
    updateSettings(
      ProSettingKeys.appBrightness,
      brightness.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) {
      setState(() {});
    }
  }

  void _toggleMotion(bool enabled) {
    ProExperienceScope.hapticsOf(context).play(Haptic.toggle);
    updateSettings(
      ProSettingKeys.motionEnabled,
      enabled,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    if (mounted) {
      setState(() {});
    }
  }

  void _toggleHaptics(bool enabled) {
    updateSettings(
      ProSettingKeys.hapticsEnabled,
      enabled,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    if (enabled) {
      final HapticIntensity intensity = ProSettingKeys.parseIntensity(
        appStateSettings[ProSettingKeys.hapticIntensity],
      );
      if (intensity == HapticIntensity.off) {
        updateSettings(
          ProSettingKeys.hapticIntensity,
          'light',
          updateGlobalState: false,
        );
      }
      final HapticService service = ProExperienceScope.hapticsOf(context);
      service.updateSettings(
        HapticSettings(
          enabled: true,
          intensity: intensity == HapticIntensity.off
              ? HapticIntensity.light
              : intensity,
        ),
      );
      service.play(Haptic.toggle);
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _selectHapticIntensity(HapticIntensity intensity) {
    final bool enabled = intensity != HapticIntensity.off;
    updateSettings(
      ProSettingKeys.hapticsEnabled,
      enabled,
      updateGlobalState: false,
    );
    if (enabled) {
      updateSettings(
        ProSettingKeys.hapticIntensity,
        ProSettingKeys.intensityStorageKey(intensity),
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
      final HapticService service = ProExperienceScope.hapticsOf(context);
      service.updateSettings(HapticSettings(enabled: true, intensity: intensity));
      service.play(Haptic.press);
    } else {
      updateSettings(
        ProSettingKeys.hapticsEnabled,
        false,
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _dismissProHapticsPrompt({required bool enableHaptics}) {
    updateSettings(
      ProSettingKeys.hapticsPromptDismissed,
      true,
      updateGlobalState: !enableHaptics,
      forceGlobalStateUpdate: !enableHaptics,
    );
    if (enableHaptics) {
      updateSettings(
        ProSettingKeys.hapticIntensity,
        'light',
        updateGlobalState: false,
      );
      _toggleHaptics(true);
    } else if (mounted) {
      setState(() {});
    }
  }

  void _selectBackgroundTheme(AppBackgroundThemeSpec spec,
      {Offset? waveOrigin}) {
    ProExperienceScope.hapticsOf(context).play(Haptic.select);
    _lastSelectedTheme = spec.id;
    updateSettings(
      AppBackgroundThemes.settingKey,
      spec.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) {
      setState(() {});
    }
  }

  void _selectSolidMode([Color? specificColor, Offset? waveOrigin]) {
    ProExperienceScope.hapticsOf(context).play(Haptic.select);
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
    final bool isPro = isProStyleActive();
    final ProStyle activeProStyle =
        ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
    final bool lightGlassEnabled =
        appStateSettings[ProSettingKeys.proLightGlass] == true;
    final bool stringCutEnabled =
        appStateSettings[ProSettingKeys.subscriptionsStringCut] != false;
    final AppBrightness proBrightness =
        AppBrightness.parse(appStateSettings[ProSettingKeys.appBrightness]);
    final bool motionEnabled =
        appStateSettings[ProSettingKeys.motionEnabled] != false;
    final bool hapticsEnabled =
        appStateSettings[ProSettingKeys.hapticsEnabled] == true;
    final HapticIntensity rawIntensity = ProSettingKeys.parseIntensity(
      appStateSettings[ProSettingKeys.hapticIntensity],
    );
    final HapticIntensity effectiveIntensity =
        hapticsEnabled ? rawIntensity : HapticIntensity.off;
    final bool showProHapticsPrompt = isPro &&
        !hapticsEnabled &&
        appStateSettings[ProSettingKeys.hapticsPromptDismissed] != true;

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
          boxShadow: isPro
              ? <BoxShadow>[context.pro.shadowAmbient, context.pro.shadowKey]
              : null,
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Style selector: Classic (5 themes) vs Pro (OKX Dark/Light)
            Row(
              children: [
                Expanded(
                  child: _StylePreviewCard(
                    label: 'Classic',
                    subtitle: isVi ? '5 nền cũ' : '5 themes',
                    selected: !isPro,
                    isDark: isDark,
                    accentColor: scheme.primary,
                    isProPreview: false,
                    onTap: () => _selectAppStyle(AppStyle.classic),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StylePreviewCard(
                    label: 'Pro',
                    subtitle: activeProStyle == ProStyle.pocketGlass
                        ? (isVi ? 'Pocket Glass' : 'Pocket Glass')
                        : (isVi ? 'OKX tối giản' : 'OKX minimal'),
                    selected: isPro,
                    isDark: isDark,
                    accentColor: scheme.primary,
                    isProPreview: true,
                    onTap: () => _selectAppStyle(AppStyle.pro),
                  ),
                ),
              ],
            ),

            if (showProHapticsPrompt) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: segBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.divider, width: 1),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.vibration_rounded,
                      size: 16,
                      color: titleColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isVi
                            ? 'Bật rung phản hồi (Nhẹ) cùng Pro?'
                            : 'Enable light haptics with Pro?',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: titleColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          _dismissProHapticsPrompt(enableHaptics: false),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        isVi ? 'Để sau' : 'Later',
                        style: TextStyle(fontSize: 12, color: subtitleColor),
                      ),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      onPressed: () =>
                          _dismissProHapticsPrompt(enableHaptics: true),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        isVi ? 'Bật' : 'Turn on',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            if (isPro) ...[
              Text(
                isVi ? 'Phong cách Pro' : 'Pro style',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ProVariantPreviewCard(
                      label: 'OKX',
                      subtitle: isVi ? 'Đen · Lime' : 'Obsidian · Lime',
                      selected: activeProStyle == ProStyle.okx,
                      isDark: isDark,
                      darkTokens: ProTokens.okxDark,
                      lightTokens: ProTokens.okxLight,
                      accentColor: scheme.primary,
                      onTap: () => _selectProStyle(ProStyle.okx),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ProVariantPreviewCard(
                      label: 'Pocket Glass',
                      subtitle: isVi ? 'Kính mờ · Pastel' : 'Soft Glass · Pastel',
                      selected: activeProStyle == ProStyle.pocketGlass,
                      isDark: isDark,
                      darkTokens: ProTokens.pocketDark,
                      lightTokens: ProTokens.pocketLight,
                      accentColor: scheme.primary,
                      isPocket: true,
                      onTap: () => _selectProStyle(ProStyle.pocketGlass),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                isVi ? 'Chế độ hiển thị Pro' : 'Pro brightness',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 8),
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
                        label: isVi ? 'Hệ thống' : 'System',
                        icon: Icons.brightness_auto_rounded,
                        selected: proBrightness == AppBrightness.system,
                        accentColor: scheme.primary,
                        isDark: isDark,
                        onTap: () => _selectProBrightness(AppBrightness.system),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _ModeTabButton(
                        label: isVi ? 'Sáng' : 'Light',
                        icon: Icons.light_mode_rounded,
                        selected: proBrightness == AppBrightness.light,
                        accentColor: scheme.primary,
                        isDark: isDark,
                        onTap: () => _selectProBrightness(AppBrightness.light),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _ModeTabButton(
                        label: isVi ? 'Tối' : 'Dark',
                        icon: Icons.dark_mode_rounded,
                        selected: proBrightness == AppBrightness.dark,
                        accentColor: scheme.primary,
                        isDark: isDark,
                        onTap: () => _selectProBrightness(AppBrightness.dark),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _ProOptionToggleRow(
                icon: Icons.blur_off_rounded,
                title: isVi ? 'Kính nhẹ' : 'Light glass',
                subtitle: isVi
                    ? 'Tắt hiệu ứng mờ nền (tăng độ mượt & tiết kiệm pin)'
                    : 'Disable backdrop blur for smoother performance',
                value: lightGlassEnabled,
                onChanged: _toggleProLightGlass,
                titleColor: titleColor,
                subtitleColor: subtitleColor,
                accentColor: scheme.primary,
              ),
              const SizedBox(height: 4),
              _ProOptionToggleRow(
                icon: Icons.content_cut_rounded,
                title: isVi ? 'Subscriptions thẻ treo' : 'Hanging subscriptions',
                subtitle: isVi
                    ? 'Kéo cắt dây để đưa gói vào giỏ huỷ'
                    : 'Swipe across a string to drop into cancel basket',
                value: stringCutEnabled,
                onChanged: _toggleSubscriptionsStringCut,
                titleColor: titleColor,
                subtitleColor: subtitleColor,
                accentColor: scheme.primary,
              ),
              const SizedBox(height: 8),
              Text(
                activeProStyle == ProStyle.pocketGlass && isDark
                    ? (isVi
                        ? 'Pocket Glass Dark là bản chuyển thể tối (tăng độ tương phản, giữ dải màu tím → san hô).'
                        : 'Pocket Glass Dark is an adapted dark palette with boosted contrast.')
                    : (isVi
                        ? 'Pro tách biệt hoàn toàn khỏi Classic (quay lại Classic sẽ khôi phục nền & màu cũ).'
                        : 'Pro is independent from Classic (switching back restores your saved theme).'),
                style: TextStyle(fontSize: 11.5, color: subtitleColor),
              ),
            ] else ...[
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
              AnimatedSwitcher(
                duration: motionEnabled
                    ? const Duration(milliseconds: 220)
                    : Duration.zero,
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
            ],

            const SizedBox(height: 14),
            Divider(color: tokens.divider, height: 1),
            const SizedBox(height: 10),

            // Motion & Haptics controls (independent layers for Classic & Pro)
            _ExperienceToggleRow(
              icon: Icons.animation_rounded,
              title: isVi ? 'Hiệu ứng chuyển động' : 'Motion effects',
              subtitle: isVi
                  ? 'Tôn trọng Reduce Motion của hệ thống'
                  : 'Respects system Reduce Motion',
              value: motionEnabled,
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              onChanged: _toggleMotion,
            ),
            const SizedBox(height: 8),
            _ExperienceToggleRow(
              icon: Icons.vibration_rounded,
              title: isVi ? 'Rung phản hồi' : 'Haptic feedback',
              subtitle: isVi
                  ? 'Độc lập với Reduce Motion'
                  : 'Independent from Reduce Motion',
              value: hapticsEnabled,
              titleColor: titleColor,
              subtitleColor: subtitleColor,
              onChanged: _toggleHaptics,
            ),
            const SizedBox(height: 8),
            Text(
              isVi ? 'Cường độ rung' : 'Haptic intensity',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: subtitleColor,
              ),
            ),
            const SizedBox(height: 6),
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
                      label: isVi ? 'Tắt' : 'Off',
                      icon: Icons.do_not_disturb_on_outlined,
                      compact: true,
                      selected: effectiveIntensity == HapticIntensity.off,
                      accentColor: scheme.primary,
                      isDark: isDark,
                      onTap: () => _selectHapticIntensity(HapticIntensity.off),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: _ModeTabButton(
                      label: isVi ? 'Nhẹ' : 'Light',
                      icon: Icons.radio_button_checked_rounded,
                      compact: true,
                      selected: effectiveIntensity == HapticIntensity.light,
                      accentColor: scheme.primary,
                      isDark: isDark,
                      onTap: () =>
                          _selectHapticIntensity(HapticIntensity.light),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: _ModeTabButton(
                      label: isVi ? 'Chuẩn' : 'Normal',
                      icon: Icons.vibration_rounded,
                      compact: true,
                      selected: effectiveIntensity == HapticIntensity.normal,
                      accentColor: scheme.primary,
                      isDark: isDark,
                      onTap: () =>
                          _selectHapticIntensity(HapticIntensity.normal),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: _ModeTabButton(
                      label: isVi ? 'Mạnh' : 'Strong',
                      icon: Icons.bolt_rounded,
                      compact: true,
                      selected: effectiveIntensity == HapticIntensity.strong,
                      accentColor: scheme.primary,
                      isDark: isDark,
                      onTap: () =>
                          _selectHapticIntensity(HapticIntensity.strong),
                    ),
                  ),
                ],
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
  final bool compact;

  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accentColor,
    required this.isDark,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          vertical: 9,
          horizontal: compact ? 4 : 10,
        ),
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
              size: compact ? 13.5 : 16,
              color: selected
                  ? accentColor
                  : (isDark ? Colors.white60 : Colors.black54),
            ),
            SizedBox(width: compact ? 3 : 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11.5 : 13,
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

class _StylePreviewCard extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final Color accentColor;
  final bool isProPreview;
  final VoidCallback onTap;

  const _StylePreviewCard({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.accentColor,
    required this.isProPreview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color borderColor = selected
        ? accentColor
        : (isDark ? Colors.white12 : Colors.black12);
    final Color bg = isDark
        ? Colors.white.withOpacity(selected ? 0.08 : 0.03)
        : Colors.black.withOpacity(selected ? 0.04 : 0.02);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 44,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: isProPreview
                    ? Row(
                        children: [
                          Expanded(
                            child: Container(
                              color: ProTokens.dark.bgBase,
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    height: 6,
                                    width: 24,
                                    decoration: BoxDecoration(
                                      color: ProTokens.dark.brandLime,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: ProTokens.dark.surface,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: ProTokens.dark.borderSubtle,
                                        width: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              color: ProTokens.light.bgBase,
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        height: 6,
                                        width: 20,
                                        decoration: BoxDecoration(
                                          color: ProTokens.light.textPrimary,
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: ProTokens.light.brandLime,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: ProTokens.light.brandLimeText,
                                            width: 0.6,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: ProTokens.light.surface,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: ProTokens.light.borderSubtle,
                                        width: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              Color(0xFF0E1424),
                              Color(0xFF1D4E89),
                              Color(0xFFF7EEE8),
                            ],
                          ),
                        ),
                        padding: const EdgeInsets.all(6),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF3CE3B4),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF0075DE),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFD97706),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF0B0B0F),
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: accentColor,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExperienceToggleRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final Color titleColor;
  final Color subtitleColor;
  final ValueChanged<bool> onChanged;

  const _ExperienceToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.titleColor,
    required this.subtitleColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 19, color: titleColor.withOpacity(0.85)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ProVariantPreviewCard extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final ProTokens darkTokens;
  final ProTokens lightTokens;
  final Color accentColor;
  final bool isPocket;
  final VoidCallback onTap;

  const _ProVariantPreviewCard({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.darkTokens,
    required this.lightTokens,
    required this.accentColor,
    required this.onTap,
    this.isPocket = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color borderColor = selected
        ? accentColor
        : (isDark ? Colors.white12 : Colors.black12);
    final Color bg = isDark
        ? Colors.white.withOpacity(selected ? 0.08 : 0.03)
        : Colors.black.withOpacity(selected ? 0.04 : 0.02);

    Widget buildMiniHalf(ProTokens t) {
      return Expanded(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[t.bgBase, t.bgGradientBottom ?? t.bgBase],
            ),
          ),
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Accent / progress bar miniature
              Container(
                height: 6,
                width: 28,
                decoration: BoxDecoration(
                  gradient: isPocket ? t.gradProgress : null,
                  color: isPocket ? null : t.brandLime,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 5),
              // Card miniature
              Container(
                height: 15,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(isPocket ? 7 : 4),
                  border: Border.all(
                    color: isPocket ? t.glassBorder : t.borderSubtle,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: isPocket ? t.pillSelectedBg : t.brandLime,
                        shape: isPocket ? BoxShape.circle : BoxShape.rectangle,
                        borderRadius: isPocket ? null : BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: t.textSecondary.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: '$label — $subtitle',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(isPocket ? 18 : 14),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 46,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(isPocket ? 12 : 9),
                  child: Row(
                    children: [
                      buildMiniHalf(lightTokens),
                      buildMiniHalf(darkTokens),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF111114),
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: accentColor,
                    ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProOptionToggleRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color titleColor;
  final Color subtitleColor;
  final Color accentColor;

  const _ProOptionToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.titleColor,
    required this.subtitleColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: value ? accentColor : subtitleColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
