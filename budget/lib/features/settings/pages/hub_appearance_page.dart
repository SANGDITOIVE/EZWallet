// Path: lib/features/settings/pages/hub_appearance_page.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/motion/motion_navigation.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/features/settings/components/live_preview_card.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/app_icon_presets.dart';
import 'package:budget/v2_features/home/quick_categories_service.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_entry.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/settings_auto/customize_nav_bar_page.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:budget/widgets/restartApp.dart';
import 'package:budget/widgets/util/checkWidgetLaunch.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class AppearanceHubPage extends StatefulWidget {
  const AppearanceHubPage({
    super.key,
    this.initialTab = 0,
    this.highlightSettingId,
  });

  final int initialTab;
  final String? highlightSettingId;

  @override
  State<AppearanceHubPage> createState() => _AppearanceHubPageState();
}

class _AppearanceHubPageState extends State<AppearanceHubPage> {
  late int _tabIndex = widget.initialTab.clamp(0, 2);

  bool _isHighlighted(String id) => widget.highlightSettingId == id;

  void _selectProStyle(ProStyle proStyle) {
    final ProStyle current =
        ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
    if (current == proStyle) return;
    HapticService.instance.play(Haptic.select);
    updateSettings(
      ProSettingKeys.proStyle,
      proStyle.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) setState(() {});
  }

  void _selectProBrightness(AppBrightness brightness) {
    HapticService.instance.play(Haptic.select);
    updateSettings(
      ProSettingKeys.appBrightness,
      brightness.storageKey,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    updateWidgetColorsAndText(context);
    if (mounted) setState(() {});
  }

  void _toggleProLightGlass(bool enabled) {
    updateSettings(
      ProSettingKeys.proLightGlass,
      enabled,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    if (mounted) setState(() {});
  }

  void _toggleMotion(bool enabled) {
    updateSettings(
      ProSettingKeys.motionEnabled,
      enabled,
      updateGlobalState: true,
      forceGlobalStateUpdate: true,
    );
    if (mounted) setState(() {});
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
      final HapticIntensity nextIntensity =
          intensity == HapticIntensity.off ? HapticIntensity.light : intensity;
      if (intensity == HapticIntensity.off) {
        updateSettings(
          ProSettingKeys.hapticIntensity,
          'light',
          updateGlobalState: false,
        );
      }
      final HapticService service = ProExperienceScope.hapticsOf(context);
      service.updateSettings(
        HapticSettings(enabled: true, intensity: nextIntensity),
      );
      service.play(Haptic.toggle);
    } else {
      updateSettings(
        ProSettingKeys.hapticsPromptDismissed,
        true,
        updateGlobalState: false,
      );
    }
    if (mounted) setState(() {});
  }

  void _selectHapticIntensityIndex(int index) {
    final List<HapticIntensity> levels = <HapticIntensity>[
      HapticIntensity.off,
      HapticIntensity.light,
      HapticIntensity.normal,
      HapticIntensity.strong,
    ];
    final HapticIntensity intensity = levels[index.clamp(0, 3)];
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
      service.updateSettings(
        HapticSettings(enabled: true, intensity: intensity),
      );
      service.play(Haptic.press);
    } else {
      updateSettings(
        ProSettingKeys.hapticsEnabled,
        false,
        updateGlobalState: true,
        forceGlobalStateUpdate: true,
      );
    }
    if (mounted) setState(() {});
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

  Future<void> _selectAppIcon(AppIconPreset preset) async {
    final bool isVi = isVietnameseLocale(context);
    final AppIconId current = AppIconService.activeId;
    if (current == preset.id) return;
    HapticService.instance.play(Haptic.select);
    final bool ok = await AppIconService.applyAppIcon(preset.id);
    if (!mounted) return;
    setState(() {});
    if (ok) {
      openSnackbar(
        SnackbarMessage(
          title: 'settings_v3.appearance.app_icon_updated'.tr(
            namedArgs: <String, String>{'name': preset.title(isVi: isVi)},
          ),
          icon: Icons.check_circle_outline_rounded,
          timeout: const Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildAppIconSection(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final bool isVi = isVietnameseLocale(context);
    final AppIconId activeIconId = AppIconService.activeId;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool highlighted = _isHighlighted('appearance.app_icon');

    return SettingGroupCard(
      title: 'settings_v3.appearance.app_icon'.tr(),
      children: <Widget>[
        Container(
          decoration: highlighted
              ? BoxDecoration(
                  color: t.accent.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                )
              : null,
          padding: const EdgeInsets.all(12),
          child: GridView(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 116,
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: <Widget>[
              for (final AppIconPreset preset in AppIconPresets.all)
                _AppIconTile(
                  preset: preset,
                  isVi: isVi,
                  selected: preset.id == activeIconId,
                  isDark: isDark,
                  surfaceColor: t.surfaceElevated,
                  borderColor: t.borderSubtle,
                  titleColor: t.textPrimary,
                  subtitleColor: t.textSecondary,
                  onTap: () => _selectAppIcon(preset),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ProStyle activeProStyle =
        ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool lightGlassEnabled =
        appStateSettings[ProSettingKeys.proLightGlass] == true;

    return SettingsScaffold(
      title: 'settings_v3.hub.appearance'.tr(),
      children: <Widget>[
        LivePreviewCard(
          isPro: true,
          proStyle: activeProStyle,
          isDark: isDark,
          lightGlass: lightGlassEnabled,
          onSwipeProStyle: _selectProStyle,
        ),
        const SizedBox(height: 12),
        SettingsSegmentedTabs<int>(
          selected: _tabIndex,
          onSelected: (int next) => setState(() => _tabIndex = next),
          items: <({int value, String label})>[
            (value: 0, label: 'settings_v3.appearance.tab_theme'.tr()),
            (value: 1, label: 'settings_v3.appearance.tab_feel'.tr()),
            (value: 2, label: 'settings_v3.appearance.tab_layout'.tr()),
          ],
        ),
        const SizedBox(height: 16),
        if (_tabIndex == 0) _buildThemeTab(context),
        if (_tabIndex == 1) _buildFeelLabTab(context),
        if (_tabIndex == 2) _buildLayoutTab(context),
      ],
    );
  }

  Widget _buildThemeTab(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final ProStyle activeProStyle =
        ProStyle.parse(appStateSettings[ProSettingKeys.proStyle]);
    final AppBrightness proBrightness =
        AppBrightness.parse(appStateSettings[ProSettingKeys.appBrightness]);
    final bool lightGlassEnabled =
        appStateSettings[ProSettingKeys.proLightGlass] == true;
    final bool showClassicRemovedNotice =
        appStateSettings[ProSettingKeys.classicRemovedNoticePending] == true &&
            appStateSettings[ProSettingKeys.classicRemovedNoticeDismissed] !=
                true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showClassicRemovedNotice) ...<Widget>[
          t.buildCardSurface(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    'settings_v3.classic_removed_notice'.tr(),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    updateSettings(
                      ProSettingKeys.classicRemovedNoticePending,
                      false,
                      updateGlobalState: false,
                    );
                    updateSettings(
                      ProSettingKeys.classicRemovedNoticeDismissed,
                      true,
                      updateGlobalState: false,
                    );
                    if (mounted) setState(() {});
                  },
                  child: Text('settings_v3.classic_removed_dismiss'.tr()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        SettingGroupCard(
          title: 'settings_v3.appearance.pro_style'.tr(),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: SettingsSegmentedTabs<ProStyle>(
                selected: activeProStyle,
                onSelected: _selectProStyle,
                items: <({ProStyle value, String label})>[
                  (
                    value: ProStyle.okx,
                    label: 'settings_v3.status.pro_okx'.tr(),
                  ),
                  (
                    value: ProStyle.pocketGlass,
                    label: 'settings_v3.status.pro_pocket'.tr(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'settings_v3.appearance.brightness'.tr(),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: t.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SettingsSegmentedTabs<AppBrightness>(
                    selected: proBrightness,
                    onSelected: _selectProBrightness,
                    items: <({AppBrightness value, String label})>[
                      (
                        value: AppBrightness.system,
                        label: 'settings_v3.status.system'.tr(),
                      ),
                      (
                        value: AppBrightness.light,
                        label: 'settings_v3.status.light'.tr(),
                      ),
                      (
                        value: AppBrightness.dark,
                        label: 'settings_v3.status.dark'.tr(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SettingRow.toggle(
              title: 'settings_v3.appearance.light_glass'.tr(),
              description: 'settings_v3.appearance.light_glass_desc'.tr(),
              icon: Icons.blur_off_rounded,
              value: lightGlassEnabled,
              onChanged: _toggleProLightGlass,
              highlighted: _isHighlighted('appearance.pro_light_glass'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildAppIconSection(context),
      ],
    );
  }

  Widget _buildFeelLabTab(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final bool motionEnabled =
        appStateSettings[ProSettingKeys.motionEnabled] != false;
    final bool hapticsEnabled =
        appStateSettings[ProSettingKeys.hapticsEnabled] == true;
    final HapticIntensity rawIntensity = ProSettingKeys.parseIntensity(
      appStateSettings[ProSettingKeys.hapticIntensity],
    );
    final HapticIntensity effectiveIntensity =
        hapticsEnabled ? rawIntensity : HapticIntensity.off;
    final int detentIndex = switch (effectiveIntensity) {
      HapticIntensity.off => 0,
      HapticIntensity.light => 1,
      HapticIntensity.normal => 2,
      HapticIntensity.strong => 3,
    };
    final bool showProHapticsPrompt = !hapticsEnabled &&
        appStateSettings[ProSettingKeys.hapticsPromptDismissed] != true;

    final String appAnimValue =
        appStateSettings['appAnimations'] == AppAnimations.minimal.index
            ? 'minimal'
            : 'all';
    final bool countUpEnabled =
        appStateSettings['numberCountUpAnimation'] == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showProHapticsPrompt) ...<Widget>[
          t.buildCardSurface(
            radius: t.smallRadius,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: <Widget>[
                Icon(Icons.vibration_rounded, size: 18, color: t.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'settings_v3.feel.pro_haptics_prompt'.tr(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                SettingsButton(
                  label: 'settings_v3.feel.later'.tr(),
                  role: SettingsButtonRole.text,
                  onPressed: () =>
                      _dismissProHapticsPrompt(enableHaptics: false),
                ),
                const SizedBox(width: 4),
                SettingsButton(
                  label: 'settings_v3.feel.turn_on'.tr(),
                  role: SettingsButtonRole.primary,
                  onPressed: () =>
                      _dismissProHapticsPrompt(enableHaptics: true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        SettingGroupCard(
          title: 'settings_v3.appearance.tab_feel'.tr(),
          children: <Widget>[
            SettingRow.toggle(
              title: 'settings_v3.feel.haptics'.tr(),
              description: 'settings_v3.feel.haptics_desc'.tr(),
              icon: Icons.vibration_rounded,
              value: hapticsEnabled,
              onChanged: _toggleHaptics,
              highlighted: _isHighlighted('feel.haptics_enabled'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'settings_v3.feel.intensity'.tr(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      SettingsButton(
                        label: 'settings_v3.feel.test_btn'.tr(),
                        icon: Icons.touch_app_outlined,
                        role: SettingsButtonRole.secondary,
                        onPressed: () {
                          ProExperienceScope.hapticsOf(context)
                              .play(Haptic.success);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'settings_v3.feel.test_hint'.tr(),
                    style: TextStyle(fontSize: 12, color: t.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  DetentSlider(
                    selectedIndex: detentIndex,
                    labels: <String>[
                      'settings_v3.feel.off'.tr(),
                      'settings_v3.feel.light'.tr(),
                      'settings_v3.feel.normal'.tr(),
                      'settings_v3.feel.strong'.tr(),
                    ],
                    onChanged: _selectHapticIntensityIndex,
                  ),
                ],
              ),
            ),
            SettingRow.toggle(
              title: 'settings_v3.feel.motion'.tr(),
              description: 'settings_v3.feel.motion_desc'.tr(),
              icon: Icons.animation_rounded,
              value: motionEnabled,
              onChanged: _toggleMotion,
              highlighted: _isHighlighted('feel.motion_enabled'),
            ),
            SettingRow.value(
              title: 'app-animations'.tr(),
              description: 'app-animations-description'.tr(),
              icon: Icons.motion_photos_on_outlined,
              valueText: appAnimValue.tr(),
              highlighted: _isHighlighted('feel.app_animations'),
              onTap: () {
                openBottomSheet(
                  context,
                  PopupFramework(
                    title: 'app-animations'.tr(),
                    child: RadioItems(
                      items: const <String>['all', 'minimal'],
                      initial: appAnimValue,
                      displayFilter: (String s) => s.tr(),
                      onChanged: (String v) async {
                        await updateSettings(
                          'appAnimations',
                          v == 'minimal'
                              ? AppAnimations.minimal.index
                              : AppAnimations.all.index,
                          updateGlobalState: false,
                          setStateAllPageFrameworks: true,
                        );
                        appStateKey.currentState?.refreshAppState();
                        if (context.mounted) {
                          setState(() {});
                          popRoute(context);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
            SettingRow.toggle(
              title: 'number-animation'.tr(),
              icon: Icons.pin_outlined,
              value: countUpEnabled,
              highlighted: _isHighlighted('feel.counting_number_anim'),
              onChanged: (bool val) async {
                await updateSettings(
                  'numberCountUpAnimation',
                  val,
                  updateGlobalState: false,
                );
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLayoutTab(BuildContext context) {
    final bool showHeaderHeight =
        MediaQuery.sizeOf(context).height > MIN_HEIGHT_FOR_HEADER &&
            getPlatform() != PlatformOS.isIOS;
    final bool isShortHeader = appStateSettings['forceSmallHeader'] == true;
    final bool highContrast = appStateSettings['increaseTextContrast'] == true;

    return AnimatedBuilder(
      animation: Listenable.merge([
        AssetPackRuntime.activeIconPack,
        AssetPackRuntime.activeFontPack,
        AssetPackRuntime.activeDecorations,
      ]),
      builder: (context, _) {
        final activeIcon = AssetPackRuntime.activeIconPack.value;
        final activeFont = AssetPackRuntime.activeFontPack.value;
        final String currentIconLabel = activeIcon.isActive
            ? (activeIcon.name ?? 'Custom')
            : 'EzLucide';
        final String currentFont = activeFont.isCustomActive
            ? (activeFont.name ??
                fontNameDisplayFilter(activeFont.effectiveFontFamily))
            : fontNameDisplayFilter(appStateSettings['font'].toString());

        return SettingGroupCard(
      title: 'settings_v3.appearance.tab_layout'.tr(),
      children: <Widget>[
        SettingRow.nav(
          title: 'edit-home-page'.tr(),
          icon: Icons.home_outlined,
          highlighted: _isHighlighted('appearance.edit_home_page'),
          onTap: () {
            Navigator.of(context).push(
              ProPageRoute<void>(builder: (_) => const EditHomePage()),
            );
          },
        ),
        SettingRow.nav(
          title: 'settings_v3.layout.customize_nav'.tr(),
          description: 'settings_v3.layout.customize_nav_desc'.tr(),
          icon: Icons.view_carousel_outlined,
          highlighted: _isHighlighted('appearance.customize_nav_bar'),
          onTap: () {
            Navigator.of(context).push(
              ProPageRoute<void>(
                builder: (_) => const CustomizeNavBarPage(),
              ),
            );
          },
        ),
        SettingRow.nav(
          title: isVietnameseLocale(context)
              ? 'Danh mục nhanh'
              : 'Quick Categories',
          description: isVietnameseLocale(context)
              ? 'Ghim & sắp xếp danh mục trên dải trượt cong (tự ưu tiên mục hay dùng)'
              : 'Pin & order categories in the curved quick strip (auto-fills most used)',
          icon: Icons.push_pin_outlined,
          onTap: () => showQuickCategoriesSettingsSheet(context),
        ),
        if (showHeaderHeight)
          SettingRow.value(
            title: 'header-height'.tr(),
            icon: Icons.subtitles_outlined,
            valueText: isShortHeader ? 'short'.tr() : 'tall'.tr(),
            highlighted: _isHighlighted('appearance.header_height'),
            onTap: () {
              openBottomSheet(
                context,
                PopupFramework(
                  title: 'header-height'.tr(),
                  child: RadioItems(
                    items: const <String>['true', 'false'],
                    initial: isShortHeader ? 'true' : 'false',
                    displayFilter: (String v) =>
                        v == 'true' ? 'short'.tr() : 'tall'.tr(),
                    onChanged: (String v) async {
                      await updateSettings(
                        'forceSmallHeader',
                        v == 'true',
                        updateGlobalState: false,
                        setStateAllPageFrameworks: true,
                        pagesNeedingRefresh: const <int>[0],
                      );
                      if (context.mounted) {
                        setState(() {});
                        popRoute(context);
                      }
                    },
                  ),
                ),
              );
            },
          ),
        SettingRow.value(
          title: 'icon-style'.tr(),
          icon: Icons.star_outline_rounded,
          valueText: currentIconLabel,
          highlighted: _isHighlighted('appearance.icon_style'),
          onTap: () {
            Navigator.of(context).push(
              ProPageRoute<void>(
                builder: (_) => const PluginsHubPage(initialTab: 2),
              ),
            );
          },
        ),
        SettingRow.value(
          title: 'font'.tr().capitalizeFirst,
          icon: Icons.font_download_outlined,
          valueText: currentFont,
          highlighted: _isHighlighted('appearance.font'),
          onTap: () async {
            await openFontPicker(context);
          },
        ),
        SettingRow.toggle(
          title: 'increase-text-contrast'.tr(),
          description: 'increase-text-contrast-description'.tr(),
          icon: Icons.exposure_outlined,
          value: highContrast,
          highlighted: _isHighlighted('appearance.increase_text_contrast'),
          onChanged: (bool val) async {
            await updateSettings(
              'increaseTextContrast',
              val,
              updateGlobalState: true,
            );
            if (mounted) setState(() {});
          },
        ),
        if (isTabletWindowOf(context)) _buildTabletDockSection(context),
      ],
    );
      },
    );
  }

  Widget _buildTabletDockSection(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final DockSettings dock = DockSettings.fromSettings(appStateSettings);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Text(
            'settings_v3.dock.section_title'.tr(),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: t.textSecondary,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'settings_v3.dock.side'.tr(),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SettingsSegmentedTabs<DockSide>(
                selected: dock.side,
                onSelected: (DockSide next) async {
                  HapticService.instance.play(Haptic.select);
                  await updateSettings(
                    DockSettingKeys.side,
                    next.storageKey,
                    updateGlobalState: false,
                  );
                  tabletDockSettingsRevision.value++;
                  if (mounted) setState(() {});
                },
                items: <({DockSide value, String label})>[
                  (value: DockSide.left, label: 'settings_v3.dock.side_left'.tr()),
                  (value: DockSide.right, label: 'settings_v3.dock.side_right'.tr()),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'settings_v3.dock.mode'.tr(),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SettingsSegmentedTabs<DockMode>(
                selected: dock.mode,
                onSelected: (DockMode next) async {
                  HapticService.instance.play(Haptic.select);
                  await updateSettings(
                    DockSettingKeys.mode,
                    next.storageKey,
                    updateGlobalState: false,
                  );
                  tabletDockSettingsRevision.value++;
                  if (mounted) setState(() {});
                },
                items: <({DockMode value, String label})>[
                  (value: DockMode.bubble, label: 'settings_v3.dock.mode_bubble'.tr()),
                  (value: DockMode.rail, label: 'settings_v3.dock.mode_rail'.tr()),
                ],
              ),
            ],
          ),
        ),
        SettingRow.toggle(
          title: 'settings_v3.dock.auto_dim'.tr(),
          description: 'settings_v3.dock.auto_dim_desc'.tr(),
          icon: Icons.opacity_rounded,
          value: dock.autoDim,
          highlighted: _isHighlighted('appearance.tablet_dock_auto_dim'),
          onChanged: (bool val) async {
            await updateSettings(
              DockSettingKeys.autoDim,
              val,
              updateGlobalState: false,
            );
            tabletDockSettingsRevision.value++;
            if (mounted) setState(() {});
          },
        ),
        SettingRow.toggle(
          title: 'settings_v3.dock.list_mode'.tr(),
          description: 'settings_v3.dock.list_mode_desc'.tr(),
          icon: Icons.view_agenda_outlined,
          value: dock.listMode,
          highlighted: _isHighlighted('appearance.tablet_dock_list_mode'),
          onChanged: (bool val) async {
            await updateSettings(
              DockSettingKeys.listMode,
              val,
              updateGlobalState: false,
            );
            tabletDockSettingsRevision.value++;
            if (mounted) setState(() {});
          },
        ),
        SettingRow.nav(
          title: 'settings_v3.dock.reset_pos'.tr(),
          description: 'settings_v3.dock.reset_pos_desc'.tr(),
          icon: Icons.restart_alt_rounded,
          highlighted: _isHighlighted('appearance.tablet_dock_reset'),
          onTap: () async {
            HapticService.instance.play(Haptic.snap);
            await updateSettings(
              DockSettingKeys.offsetYMap,
              <String, double>{},
              updateGlobalState: false,
            );
            tabletDockSettingsRevision.value++;
            if (!mounted) return;
            openSnackbar(
              SnackbarMessage(
                title: 'settings_v3.dock.reset_done'.tr(),
                icon: Icons.check_circle_outline_rounded,
                timeout: const Duration(seconds: 2),
              ),
            );
            setState(() {});
          },
        ),
      ],
    );
  }
}

class _AppIconTile extends StatelessWidget {
  const _AppIconTile({
    required this.preset,
    required this.isVi,
    required this.selected,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.titleColor,
    required this.subtitleColor,
    required this.onTap,
  });

  final AppIconPreset preset;
  final bool isVi;
  final bool selected;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color titleColor;
  final Color subtitleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color ringColor = preset.primaryColor;
    final bool brightAccent = ringColor.computeLuminance() > 0.65;
    final Color checkIconColor = brightAccent ? const Color(0xFF0A0B0D) : Colors.white;

    return Semantics(
      button: true,
      selected: selected,
      label: preset.title(isVi: isVi),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: selected
                  ? ringColor.withOpacity(isDark ? 0.14 : 0.10)
                  : surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? ringColor : borderColor,
                width: selected ? 2.0 : 1.0,
              ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: ringColor.withOpacity(isDark ? 0.28 : 0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: <Widget>[
                if (selected)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: ringColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: checkIconColor,
                      ),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black
                                  .withOpacity(isDark ? 0.38 : 0.14),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.asset(
                            preset.assetPath,
                            width: 58,
                            height: 58,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        preset.title(isVi: isVi),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
