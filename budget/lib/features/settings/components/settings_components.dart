// Path: lib/features/settings/components/settings_components.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'settings_tokens.dart';

enum SettingsButtonRole { primary, secondary, text }

/// Unified button component for all Settings screens (1 style per role).
class SettingsButton extends StatelessWidget {
  const SettingsButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.role = SettingsButtonRole.primary,
    this.icon,
    this.isDestructive = false,
    this.isBusy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final SettingsButtonRole role;
  final IconData? icon;
  final bool isDestructive;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final VoidCallback? effectiveTap = (onPressed == null || isBusy)
        ? null
        : () {
            HapticService.instance.play(Haptic.tap);
            onPressed!();
          };

    final Widget? leading = isBusy
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: role == SettingsButtonRole.primary
                  ? t.primaryButtonFg
                  : t.textPrimary,
            ),
          )
        : (icon != null ? Icon(icon, size: 18) : null);

    final Widget labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
    );

    switch (role) {
      case SettingsButtonRole.primary:
        final ButtonStyle style = FilledButton.styleFrom(
          backgroundColor: isDestructive ? t.danger : t.primaryButtonBg,
          foregroundColor: isDestructive ? Colors.white : t.primaryButtonFg,
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(t.pillRadius),
          ),
        );
        return leading != null
            ? FilledButton.icon(
                onPressed: effectiveTap,
                style: style,
                icon: leading,
                label: labelWidget,
              )
            : FilledButton(
                onPressed: effectiveTap,
                style: style,
                child: labelWidget,
              );

      case SettingsButtonRole.secondary:
        final ButtonStyle style = OutlinedButton.styleFrom(
          backgroundColor: t.secondaryButtonBg,
          foregroundColor: isDestructive ? t.danger : t.secondaryButtonFg,
          side: BorderSide(
            color: isDestructive ? t.danger.withOpacity(0.5) : t.secondaryButtonBorder,
          ),
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(t.pillRadius),
          ),
        );
        return leading != null
            ? OutlinedButton.icon(
                onPressed: effectiveTap,
                style: style,
                icon: leading,
                label: labelWidget,
              )
            : OutlinedButton(
                onPressed: effectiveTap,
                style: style,
                child: labelWidget,
              );

      case SettingsButtonRole.text:
        final ButtonStyle style = TextButton.styleFrom(
          foregroundColor: isDestructive ? t.danger : t.accent,
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(t.pillRadius),
          ),
        );
        return leading != null
            ? TextButton.icon(
                onPressed: effectiveTap,
                style: style,
                icon: leading,
                label: labelWidget,
              )
            : TextButton(
                onPressed: effectiveTap,
                style: style,
                child: labelWidget,
              );
    }
  }
}

/// Unified scaffold for Settings Control Center and all Hub subpages.
class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.children,
    this.showBackButton = true,
    this.trailing,
    this.scrollController,
    this.onRefresh,
    this.bottomPadding = 40,
  });

  final String title;
  final List<Widget> children;
  final bool showBackButton;
  final Widget? trailing;
  final ScrollController? scrollController;
  final Future<void> Function()? onRefresh;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);

    final Widget bodyContent = CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: children[index],
                  ),
                );
              },
              childCount: children.length,
            ),
          ),
        ),
      ],
    );

    final Widget wrappedBody = onRefresh != null
        ? RefreshIndicator(
            onRefresh: onRefresh!,
            color: t.accent,
            child: bodyContent,
          )
        : bodyContent;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: t.bgGradientBottom == null ? t.bgBase : null,
          gradient: t.bgGradientBottom != null
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[t.bgBase, t.bgGradientBottom!],
                )
              : null,
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
                child: Row(
                  children: <Widget>[
                    if (showBackButton)
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                        onPressed: () {
                          HapticService.instance.play(Haptic.tap);
                          Navigator.of(context).maybePop();
                        },
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: t.textPrimary,
                        ),
                      )
                    else
                      const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
              Expanded(child: wrappedBody),
            ],
          ),
        ),
      ),
    );
  }
}

/// Search field for the Settings Control Center.
class SettingsSearchField extends StatelessWidget {
  const SettingsSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onClear,
    this.focusNode,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);

    return Semantics(
      textField: true,
      label: 'settings_v3.search_hint'.tr(),
      child: t.buildCardSurface(
        radius: t.smallRadius,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Row(
          children: <Widget>[
            Icon(Icons.search_rounded, size: 20, color: t.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: TextStyle(fontSize: 14.5, color: t.textPrimary),
                decoration: InputDecoration(
                  hintText: 'settings_v3.search_hint'.tr(),
                  hintStyle: TextStyle(fontSize: 14, color: t.textSecondary),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              IconButton(
                tooltip: 'settings_v3.recent_clear'.tr(),
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: () {
                  HapticService.instance.play(Haptic.tap);
                  controller.clear();
                  onChanged('');
                  onClear?.call();
                },
                icon: Icon(Icons.close_rounded, size: 18, color: t.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

/// 2-column hub card on the Settings Control Center.
class HubTile extends StatelessWidget {
  const HubTile({
    super.key,
    required this.icon,
    required this.title,
    required this.liveStatus,
    required this.onTap,
    this.attentionColor,
    this.allowGlass = false,
  });

  final IconData icon;
  final String title;
  final String liveStatus;
  final VoidCallback onTap;
  final Color? attentionColor;
  final bool allowGlass;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);

    return Semantics(
      button: true,
      label: '$title, $liveStatus',
      child: Pressable(
        haptic: Haptic.tap,
        onTap: onTap,
        child: t.buildCardSurface(
          allowGlass: allowGlass,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: t.accentSoft,
                      shape: t.iconChipCircular
                          ? BoxShape.circle
                          : BoxShape.rectangle,
                      borderRadius: t.iconChipCircular
                          ? null
                          : BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 19, color: t.accent),
                  ),
                  const Spacer(),
                  if (attentionColor != null)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: attentionColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                liveStatus,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: attentionColor ?? t.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grouped container card for settings rows inside a Hub subpage.
class SettingGroupCard extends StatelessWidget {
  const SettingGroupCard({
    super.key,
    this.title,
    required this.children,
    this.footer,
    this.allowGlass = false,
  });

  final String? title;
  final List<Widget> children;
  final Widget? footer;
  final bool allowGlass;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final List<Widget> visibleChildren =
        children.where((Widget w) => w is! SizedBox || (w.height ?? 0) > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (title != null && title!.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: t.textSecondary,
              ),
            ),
          ),
        ],
        t.buildCardSurface(
          allowGlass: allowGlass,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < visibleChildren.length; i++) ...<Widget>[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: t.divider,
                  ),
                visibleChildren[i],
              ],
              if (footer != null) ...<Widget>[
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 16,
                  endIndent: 16,
                  color: t.divider,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: footer!,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Compact status pill with icon + label (never relies on color alone).
enum SettingChipTone { healthy, warning, danger, neutral }

class SettingStatusChip extends StatelessWidget {
  const SettingStatusChip({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final SettingChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Color fg;
    final Color bg;
    final IconData defaultIcon;

    switch (tone) {
      case SettingChipTone.healthy:
        fg = t.healthy;
        bg = t.healthySoft;
        defaultIcon = Icons.check_circle_rounded;
        break;
      case SettingChipTone.warning:
        fg = t.warning;
        bg = t.warningSoft;
        defaultIcon = Icons.warning_amber_rounded;
        break;
      case SettingChipTone.danger:
        fg = t.danger;
        bg = t.dangerSoft;
        defaultIcon = Icons.error_outline_rounded;
        break;
      case SettingChipTone.neutral:
        fg = t.textSecondary;
        bg = t.surfaceElevated;
        defaultIcon = Icons.circle_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon ?? defaultIcon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Spring-based switch with a single `Haptic.toggle` detent at state change.
/// Respects Reduce Motion.
class DetentSwitch extends StatefulWidget {
  const DetentSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticsLabel;

  @override
  State<DetentSwitch> createState() => _DetentSwitchState();
}

class _DetentSwitchState extends State<DetentSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant DetentSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final double target = widget.value ? 1.0 : 0.0;
      if (ProExperienceScope.shouldAnimate(context)) {
        _controller.animateWith(
          SpringSimulation(
            Motion.springSnappy,
            _controller.value,
            target,
            0.0,
          ),
        );
      } else {
        _controller.value = target;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    if (widget.onChanged == null) return;
    HapticService.instance.play(Haptic.toggle);
    widget.onChanged!(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);

    return Semantics(
      toggled: widget.value,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: SizedBox(
          width: 52,
          height: 48,
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) {
                final double p = _controller.value.clamp(0.0, 1.0);
                final Color trackColor = Color.lerp(
                  t.surfaceElevated,
                  t.primaryButtonBg,
                  p,
                )!;
                final Color thumbColor = Color.lerp(
                  t.textSecondary,
                  t.primaryButtonFg,
                  p,
                )!;

                return Container(
                  width: 48,
                  height: 28,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: p > 0.5 ? Colors.transparent : t.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.lerp(
                      Alignment.centerLeft,
                      Alignment.centerRight,
                      p,
                    )!,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: thumbColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 4-step haptic detent slider (Off / Light / Normal / Strong).
/// Plays the exact haptic intensity when crossing each detent.
class DetentSlider extends StatefulWidget {
  const DetentSlider({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  }) : assert(labels.length >= 2);

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  State<DetentSlider> createState() => _DetentSliderState();
}

class _DetentSliderState extends State<DetentSlider> {
  late double _dragValue;
  late int _lastDetent;

  @override
  void initState() {
    super.initState();
    _dragValue = widget.selectedIndex.toDouble();
    _lastDetent = widget.selectedIndex;
  }

  @override
  void didUpdateWidget(covariant DetentSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _dragValue = widget.selectedIndex.toDouble();
      _lastDetent = widget.selectedIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final int maxIdx = widget.labels.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: t.primaryButtonBg,
            inactiveTrackColor: t.surfaceElevated,
            thumbColor: t.primaryButtonBg,
            overlayColor: t.accentSoft,
            tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 3),
            activeTickMarkColor: t.primaryButtonFg.withOpacity(0.55),
            inactiveTickMarkColor: t.textTertiary,
            trackHeight: 6,
          ),
          child: Slider(
            min: 0,
            max: maxIdx.toDouble(),
            divisions: maxIdx,
            value: _dragValue.clamp(0.0, maxIdx.toDouble()),
            label: widget.labels[_lastDetent],
            onChanged: (double v) {
              final int snapped = v.round().clamp(0, maxIdx);
              setState(() => _dragValue = v);
              if (snapped != _lastDetent) {
                _lastDetent = snapped;
                widget.onChanged(snapped);
              }
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(widget.labels.length, (int i) {
              final bool active = i == _lastDetent;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (i != _lastDetent) {
                    setState(() {
                      _dragValue = i.toDouble();
                      _lastDetent = i;
                    });
                    widget.onChanged(i);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text(
                    widget.labels[i],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? t.textPrimary : t.textSecondary,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

/// Unified segmented tab strip for Hub pages (Data & Sync, General, Appearance).
class SettingsSegmentedTabs<T> extends StatelessWidget {
  const SettingsSegmentedTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 180));

    return t.buildCardSurface(
      radius: t.smallRadius,
      padding: const EdgeInsets.all(4),
      backgroundOverride: t.surfaceElevated,
      child: Row(
        children: List<Widget>.generate(items.length, (int i) {
          final item = items[i];
          final bool active = item.value == selected;
          return Expanded(
            child: Semantics(
              button: true,
              selected: active,
              label: item.label,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (!active) {
                    HapticService.instance.play(Haptic.select);
                    onSelected(item.value);
                  }
                },
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? t.primaryButtonBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(t.smallRadius - 3),
                  ),
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      color: active ? t.primaryButtonFg : t.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Unified settings row with 1-line title, max 2-line description, optional
/// info `(i)` sheet trigger, and 1 trailing control.
/// Supports one-shot highlight flash when deep-linked from Search or HealthSheet.
class SettingRow extends StatefulWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.description,
    this.icon,
    this.trailing,
    this.onTap,
    this.infoTitle,
    this.infoBody,
    this.highlighted = false,
  });

  final String title;
  final String? description;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? infoTitle;
  final String? infoBody;
  final bool highlighted;

  factory SettingRow.toggle({
    Key? key,
    required String title,
    String? description,
    IconData? icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? infoBody,
    bool highlighted = false,
  }) {
    return SettingRow(
      key: key,
      title: title,
      description: description,
      icon: icon,
      infoBody: infoBody,
      highlighted: highlighted,
      onTap: () {
        HapticService.instance.play(Haptic.toggle);
        onChanged(!value);
      },
      trailing: DetentSwitch(
        value: value,
        onChanged: onChanged,
        semanticsLabel: title,
      ),
    );
  }

  factory SettingRow.nav({
    Key? key,
    required String title,
    String? description,
    IconData? icon,
    String? valueText,
    required VoidCallback onTap,
    String? infoBody,
    bool highlighted = false,
  }) {
    return SettingRow(
      key: key,
      title: title,
      description: description,
      icon: icon,
      infoBody: infoBody,
      highlighted: highlighted,
      onTap: onTap,
      trailing: _NavTrailing(valueText: valueText),
    );
  }

  factory SettingRow.value({
    Key? key,
    required String title,
    String? description,
    IconData? icon,
    required String valueText,
    required VoidCallback onTap,
    String? infoBody,
    bool highlighted = false,
  }) {
    return SettingRow(
      key: key,
      title: title,
      description: description,
      icon: icon,
      infoBody: infoBody,
      highlighted: highlighted,
      onTap: onTap,
      trailing: _ValuePillTrailing(valueText: valueText),
    );
  }

  @override
  State<SettingRow> createState() => _SettingRowState();
}

class _SettingRowState extends State<SettingRow> {
  bool _flashOn = false;

  @override
  void initState() {
    super.initState();
    if (widget.highlighted) {
      _triggerFlash();
    }
  }

  @override
  void didUpdateWidget(covariant SettingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlighted && !oldWidget.highlighted) {
      _triggerFlash();
    }
  }

  void _triggerFlash() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _flashOn = true);
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) {
          setState(() => _flashOn = false);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Duration flashDuration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 350));

    return Semantics(
      button: widget.onTap != null,
      label: widget.title,
      hint: widget.description,
      child: AnimatedContainer(
        duration: flashDuration,
        color: _flashOn ? t.accentSoft : Colors.transparent,
        child: InkWell(
          onTap: widget.onTap == null
              ? null
              : () {
                  HapticService.instance.play(Haptic.tap);
                  widget.onTap!();
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: <Widget>[
                  if (widget.icon != null) ...<Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: t.surfaceElevated,
                        shape: t.iconChipCircular
                            ? BoxShape.circle
                            : BoxShape.rectangle,
                        borderRadius: t.iconChipCircular
                            ? null
                            : BorderRadius.circular(10),
                      ),
                      child: Icon(widget.icon, size: 18, color: t.textPrimary),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: t.textPrimary,
                                ),
                              ),
                            ),
                            if (widget.infoBody != null) ...<Widget>[
                              const SizedBox(width: 4),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => showInfoSheet(
                                  context,
                                  title: widget.infoTitle ?? widget.title,
                                  body: widget.infoBody!,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                    color: t.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (widget.description != null &&
                            widget.description!.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            widget.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: t.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.trailing != null) ...<Widget>[
                    const SizedBox(width: 12),
                    widget.trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTrailing extends StatelessWidget {
  const _NavTrailing({this.valueText});

  final String? valueText;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (valueText != null && valueText!.isNotEmpty) ...<Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              valueText!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: t.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        Icon(Icons.chevron_right_rounded, size: 20, color: t.textSecondary),
      ],
    );
  }
}

class _ValuePillTrailing extends StatelessWidget {
  const _ValuePillTrailing({required this.valueText});

  final String valueText;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 130),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: t.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Text(
        valueText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: t.textPrimary,
        ),
      ),
    );
  }
}

/// Compact bottom sheet for extended explanations (`(i)` icon).
Future<void> showInfoSheet(
  BuildContext context, {
  required String title,
  required String body,
}) {
  final SettingsVisualTokens t = SettingsVisualTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: t.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius)),
    ),
    builder: (BuildContext ctx) {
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
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: t.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SettingsButton(
                  label: 'ok'.tr(),
                  role: SettingsButtonRole.primary,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Collapsible Danger Zone card — stays collapsed by default to prevent
/// accidental destructive taps.
class DangerZone extends StatefulWidget {
  const DangerZone({
    super.key,
    required this.actionLabel,
    required this.onAction,
    this.initiallyExpanded = false,
  });

  final String actionLabel;
  final VoidCallback onAction;
  final bool initiallyExpanded;

  @override
  State<DangerZone> createState() => _DangerZoneState();
}

class _DangerZoneState extends State<DangerZone> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final SettingsVisualTokens t = SettingsVisualTokens.of(context);
    final Duration duration = ProExperienceScope.motionOf(context)
        .resolveDuration(context, const Duration(milliseconds: 200));

    return t.buildCardSurface(
      radius: t.smallRadius,
      borderColorOverride: _expanded ? t.danger.withOpacity(0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(t.smallRadius),
            onTap: () {
              HapticService.instance.play(Haptic.tap);
              setState(() => _expanded = !_expanded);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: t.danger,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'settings_v3.danger.title'.tr(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: t.danger,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: duration,
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: duration,
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'settings_v3.danger.subtitle'.tr(),
                    style: TextStyle(fontSize: 12.5, color: t.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  SettingsButton(
                    label: widget.actionLabel,
                    icon: Icons.delete_sweep_outlined,
                    role: SettingsButtonRole.secondary,
                    isDestructive: true,
                    onPressed: widget.onAction,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
