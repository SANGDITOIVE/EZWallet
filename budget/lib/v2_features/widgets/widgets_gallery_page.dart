import 'dart:async';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/widgets/widget_localization.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_models.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_tokens.dart';

class WidgetsGalleryPage extends StatefulWidget {
  const WidgetsGalleryPage({super.key});

  @override
  State<WidgetsGalleryPage> createState() => _WidgetsGalleryPageState();
}

class _WidgetsGalleryPageState extends State<WidgetsGalleryPage> {
  EzWidgetTheme _selectedTheme = EzWidgetTheme.material;
  bool _hideAmounts = false;
  WidgetSnapshot? _snapshot;
  int _renderEpoch = 0;

  @override
  void initState() {
    super.initState();
    _loadSnapshot();
  }

  Future<void> _loadSnapshot() async {
    final snap = await WidgetSyncCoordinator.refreshAndBroadcast();
    if (!mounted) return;
    if (snap != null) {
      setState(() {
        _snapshot = snap;
        _renderEpoch++;
      });
    } else {
      try {
        final wallets = await database.getAllWallets();
        final allWallets = AllWallets(
          list: wallets,
          indexedByPk: {for (final w in wallets) w.walletPk: w},
        );
        final built = await WidgetSnapshotBuilder.build(
          database,
          allWallets: allWallets,
        );
        if (!mounted) return;
        setState(() {
          _snapshot = built;
          _renderEpoch++;
        });
      } catch (_) {}
    }
  }

  String _lang(BuildContext context) {
    try {
      final resolved = WidgetLocalization.resolveAppLanguage(
        settings: appStateSettings,
        systemLocaleCode: safeLocaleOf(context).languageCode,
      );
      return resolved;
    } catch (_) {
      return isVietnameseLocale(context) ? 'vi' : 'en';
    }
  }

  Future<void> _pinWidget(EzWidgetType type, String lang) async {
    HapticService.instance.play(Haptic.press);
    final ok = await WidgetSyncCoordinator.requestPinWidget(
      widgetType: type,
      theme: _selectedTheme,
      hideAmounts: _hideAmounts,
    );
    if (!mounted) return;
    if (ok) {
      openSnackbar(
        SnackbarMessage(
          title: WidgetLocalization.text(lang, 'w_pin_requested'),
          icon: Icons.widgets_rounded,
        ),
      );
    } else {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(WidgetLocalization.text(lang, 'w_pin_fallback_title')),
          content: Text(WidgetLocalization.text(lang, 'w_pin_fallback_steps')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(WidgetLocalization.text(lang, 'w_got_it')),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String lang = _lang(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ProTokens? pro = context.maybePro;
    final Color cardBg =
        pro?.surface ?? (isDark ? const Color(0xFF191F28) : Colors.white);
    final Color border = pro?.borderSubtle ??
        (isDark ? const Color(0xFF2B3442) : const Color(0xFFE2E8F0));
    final Color textPrimary = pro?.textPrimary ??
        (isDark ? const Color(0xFFF3F4F6) : const Color(0xFF111827));
    final Color textSecondary = pro?.textSecondary ??
        (isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280));

    const List<String> groupKeys = [
      'w_size_1x1',
      'w_size_2x1',
      'w_size_3x1',
      'w_size_2x2',
      'w_size_4x2',
      'w_size_4x4',
    ];

    return PageFramework(
      title: WidgetLocalization.text(lang, 'w_gallery_title'),
      backButton: true,
      dragDownToDismiss: true,
      horizontalPaddingConstrained: true,
      listWidgets: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Theme selector section
              Text(
                WidgetLocalization.text(lang, 'w_theme_label'),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 106,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: EzWidgetTheme.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    final theme = EzWidgetTheme.values[idx];
                    return _ThemeThumbnailCard(
                      theme: theme,
                      label: WidgetLocalization.text(
                        lang,
                        'w_theme_${theme.id}',
                      ),
                      selected: _selectedTheme == theme,
                      isDark: isDark,
                      onTap: () {
                        HapticService.instance.play(Haptic.select);
                        setState(() {
                          _selectedTheme = theme;
                        });
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Auto-sync hint + hide-amounts toggle
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: pro?.surfaceHigh ??
                      (isDark
                          ? const Color(0xFF17243A)
                          : const Color(0xFFEAF2FE)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: pro?.borderSubtle ??
                        (isDark
                            ? const Color(0xFF284166)
                            : const Color(0xFFC7DCFB)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.sync_rounded,
                      size: 18,
                      color: isDark
                          ? const Color(0xFF60A5FA)
                          : const Color(0xFF0075DE),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        WidgetLocalization.text(lang, 'w_gallery_hint'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? const Color(0xFFD1D5DB)
                              : const Color(0xFF1E3A5F),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.visibility_off_outlined,
                        size: 19, color: textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            WidgetLocalization.text(lang, 'w_hide_amounts'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            WidgetLocalization.text(
                                lang, 'w_hide_amounts_desc'),
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _hideAmounts,
                      onChanged: (v) => setState(() => _hideAmounts = v),
                    ),
                  ],
                ),
              ),

              // Grouped 14 live widget cards
              for (final sizeKey in groupKeys) ...[
                const SizedBox(height: 20),
                Text(
                  WidgetLocalization.text(lang, sizeKey),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                for (final type in EzWidgetType.values
                    .where((t) => t.sizeGroupKey == sizeKey)) ...[
                  _GalleryWidgetCard(
                    type: type,
                    theme: _selectedTheme,
                    hideAmounts: _hideAmounts,
                    renderEpoch: _renderEpoch,
                    snapshot: _snapshot,
                    lang: lang,
                    isDark: isDark,
                    cardBg: cardBg,
                    border: border,
                    textPrimary: textPrimary,
                    onPin: () => _pinWidget(type, lang),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeThumbnailCard extends StatelessWidget {
  final EzWidgetTheme theme;
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeThumbnailCard({
    required this.theme,
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _themeMiniColors(theme);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 112,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1A222E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? const Color(0xFF0075DE)
                : (isDark ? const Color(0xFF2B3442) : const Color(0xFFDCE3EE)),
            width: selected ? 2.2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.bgTop, colors.bgBottom],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border, width: 1.4),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 7,
                      top: 8,
                      child: Container(
                        width: 26,
                        height: 6,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 7,
                      top: 19,
                      child: Container(
                        width: 44,
                        height: 7,
                        decoration: BoxDecoration(
                          color: colors.fg.withOpacity(0.85),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 6,
                      bottom: 5,
                      child: Icon(
                        colors.icon,
                        size: 17,
                        color: colors.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? const Color(0xFF0075DE)
                    : (isDark ? Colors.white : const Color(0xFF1F2937)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ({Color bgTop, Color bgBottom, Color border, Color fg, Color accent, IconData icon})
      _themeMiniColors(EzWidgetTheme t) {
    switch (t) {
      case EzWidgetTheme.material:
        return (
          bgTop: const Color(0xFFFFF4C7),
          bgBottom: const Color(0xFFDDF6E7),
          border: const Color(0xFF1D2D44),
          fg: const Color(0xFF10233A),
          accent: const Color(0xFF0073E6),
          icon: Icons.palette_rounded,
        );
      case EzWidgetTheme.golden:
        return (
          bgTop: const Color(0xFFFFFDF7),
          bgBottom: const Color(0xFFF6E6B8),
          border: const Color(0xFFD4AC4B),
          fg: const Color(0xFF1C1917),
          accent: const Color(0xFFC88A12),
          icon: Icons.monetization_on_rounded,
        );
      case EzWidgetTheme.rainy:
        return (
          bgTop: const Color(0xFFECF3F9),
          bgBottom: const Color(0xFFC8DDF0),
          border: Colors.white,
          fg: const Color(0xFF162336),
          accent: const Color(0xFF0D9488),
          icon: Icons.beach_access_rounded,
        );
      case EzWidgetTheme.night:
        return (
          bgTop: const Color(0xFF0E1D38),
          bgBottom: const Color(0xFF1E3660),
          border: const Color(0xFF3A5B8C),
          fg: const Color(0xFFF8FAFC),
          accent: const Color(0xFFFBBF24),
          icon: Icons.nights_stay_rounded,
        );
    }
  }
}

class _GalleryWidgetCard extends StatelessWidget {
  final EzWidgetType type;
  final EzWidgetTheme theme;
  final bool hideAmounts;
  final int renderEpoch;
  final WidgetSnapshot? snapshot;
  final String lang;
  final bool isDark;
  final Color cardBg;
  final Color border;
  final Color textPrimary;
  final VoidCallback onPin;

  const _GalleryWidgetCard({
    required this.type,
    required this.theme,
    required this.hideAmounts,
    required this.renderEpoch,
    required this.snapshot,
    required this.lang,
    required this.isDark,
    required this.cardBg,
    required this.border,
    required this.textPrimary,
    required this.onPin,
  });

  String _resolvedTitle() {
    if (type == EzWidgetType.budget && snapshot != null) {
      return snapshot!.budget.title;
    }
    return WidgetLocalization.text(lang, type.titleKey);
  }

  @override
  Widget build(BuildContext context) {
    final int previewW = (type.cellsWidth * 84).clamp(112, 340);
    final int previewH = (type.cellsHeight * 84).clamp(108, 340);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _resolvedTitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF253042)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${type.cellsWidth}×${type.cellsHeight}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF93C5FD)
                        : const Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: _NativeWidgetLivePreview(
              key: ValueKey(
                  '${type.id}_${theme.id}_${hideAmounts}_$renderEpoch'),
              type: type,
              theme: theme,
              hideAmounts: hideAmounts,
              widthDp: previewW,
              heightDp: previewH,
              fallbackTitle: _resolvedTitle(),
              fallbackValue: _fallbackSampleValue(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: FilledButton.icon(
              onPressed: onPin,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0075DE),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_to_home_screen_rounded, size: 18),
              label: Text(
                WidgetLocalization.text(lang, 'w_add_to_home'),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fallbackSampleValue() {
    if (snapshot == null) return '';
    if (hideAmounts) return snapshot!.maskedAmount;
    switch (type) {
      case EzWidgetType.netWorth:
      case EzWidgetType.dashboard:
        return snapshot!.netWorthFormatted;
      case EzWidgetType.todaySpending:
        return snapshot!.todaySpentFormatted;
      case EzWidgetType.incomeExpense:
        return '${snapshot!.monthIncomeFormatted} / ${snapshot!.monthExpenseFormatted}';
      case EzWidgetType.budget:
        return snapshot!.budget.leftFormatted;
      case EzWidgetType.loans:
        return snapshot!.loans.owedToYouFormatted;
      case EzWidgetType.weeklySpending:
        return snapshot!.weekly.totalFormatted;
      default:
        return snapshot!.netWorthFormatted;
    }
  }
}

class _NativeWidgetLivePreview extends StatefulWidget {
  final EzWidgetType type;
  final EzWidgetTheme theme;
  final bool hideAmounts;
  final int widthDp;
  final int heightDp;
  final String fallbackTitle;
  final String fallbackValue;

  const _NativeWidgetLivePreview({
    super.key,
    required this.type,
    required this.theme,
    required this.hideAmounts,
    required this.widthDp,
    required this.heightDp,
    required this.fallbackTitle,
    required this.fallbackValue,
  });

  @override
  State<_NativeWidgetLivePreview> createState() =>
      _NativeWidgetLivePreviewState();
}

class _NativeWidgetLivePreviewState extends State<_NativeWidgetLivePreview> {
  late Future<Uint8List?> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = WidgetSyncCoordinator.renderPreviewBytes(
      widgetType: widget.type,
      theme: widget.theme,
      widthDp: widget.widthDp,
      heightDp: widget.heightDp,
      hideAmounts: widget.hideAmounts,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double displayW = widget.widthDp.toDouble().clamp(112.0, 320.0);
    final double aspect = widget.widthDp / widget.heightDp;
    final double displayH = (displayW / aspect).clamp(92.0, 320.0);

    return SizedBox(
      width: displayW,
      height: displayH,
      child: FutureBuilder<Uint8List?>(
        future: _bytesFuture,
        builder: (context, snap) {
          if (snap.hasData && snap.data != null && snap.data!.isNotEmpty) {
            return Image.memory(
              snap.data!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            );
          }
          // Non-Android / unit-test fallback
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: widget.theme == EzWidgetTheme.night
                  ? const Color(0xFF192E50)
                  : const Color(0xFFF3F6FA),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: widget.theme == EzWidgetTheme.night
                    ? const Color(0xFF3A5B8C)
                    : const Color(0xFFCBD5E1),
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.fallbackTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: widget.theme == EzWidgetTheme.night
                          ? Colors.white70
                          : const Color(0xFF475569),
                    ),
                  ),
                  if (widget.fallbackValue.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.fallbackValue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: widget.theme == EzWidgetTheme.night
                            ? Colors.white
                            : const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
