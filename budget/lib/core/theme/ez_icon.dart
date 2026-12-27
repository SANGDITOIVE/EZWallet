import 'dart:io';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Unified EZWallet icon widget for generic UI icons.
/// Default built-in: monochrome 2D thin-stroke `EzLucide`.
/// Automatically switches when the user activates a font/image `icon_pack` plugin.
class EzIcon extends StatelessWidget {
  const EzIcon(
    this.icon, {
    super.key,
    this.semanticId,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final IconData icon;
  final String? semanticId;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ActiveIconPackState>(
      valueListenable: AssetPackRuntime.activeIconPack,
      builder: (context, pack, _) {
        if (semanticId != null && pack.isActive) {
          if (pack.style == 'font') {
            final int? code = pack.resolveFontCodepoint(semanticId!);
            if (code != null && pack.fontFamily != null) {
              final double resolvedSize = size ?? IconTheme.of(context).size ?? 24;
              return Semantics(
                label: semanticLabel,
                child: Text(
                  String.fromCharCode(code),
                  style: TextStyle(
                    fontFamily: pack.fontFamily,
                    fontSize: resolvedSize,
                    height: 1.0,
                    color: color ?? IconTheme.of(context).color,
                  ),
                ),
              );
            }
          } else if (pack.style == 'images') {
            final File? file = pack.resolveImageFile(semanticId!);
            if (file != null) {
              return Image.file(
                file,
                width: size ?? 24,
                height: size ?? 24,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => Icon(
                  icon,
                  size: size,
                  color: color,
                  semanticLabel: semanticLabel,
                ),
              );
            }
          }
        }
        return Icon(
          icon,
          size: size,
          color: color,
          semanticLabel: semanticLabel,
        );
      },
    );
  }
}

/// Single source of truth for rendering ANY category icon across the entire app
/// (Transactions, Spending Overview, PieChart, Budgets, Subscriptions, Picker).
///
/// - Default built-in: monochrome 2D thin-stroke `EzLucide`.
/// - When `icon-pack-classic-color` (images pack) is active: renders full-color PNG
///   for legacy PNG names AND modern `mi:<id>` vector names.
/// - When `icon-pack-material-symbols` (font pack) is active: renders glyph via
///   `Text(String.fromCharCode(code), fontFamily: ...)` so Flutter's release icon
///   tree-shaker stays enabled (no non-constant `IconData`).
class EzCategoryGraphic extends StatelessWidget {
  const EzCategoryGraphic({
    super.key,
    required this.iconName,
    this.categoryName,
    this.isIncome = false,
    this.isLoan = false,
    this.isGoal = false,
    required this.size,
    this.color,
    this.semanticLabel,
  });

  final String? iconName;
  final String? categoryName;
  final bool isIncome;
  final bool isLoan;
  final bool isGoal;
  final double size;
  final Color? color;
  final String? semanticLabel;

  Widget _buildFallback() {
    return Icon(
      lucideCategoryIconFor(
        iconName,
        categoryName: categoryName,
        isIncome: isIncome,
        isLoan: isLoan,
        isGoal: isGoal,
      ),
      size: size,
      color: color,
      semanticLabel: semanticLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ActiveIconPackState>(
      valueListenable: AssetPackRuntime.activeIconPack,
      builder: (context, pack, _) {
        if (pack.isActive) {
          if (pack.style == 'images') {
            final File? file = pack.resolveCategoryImageFile(
              iconName: iconName,
              categoryName: categoryName,
              isIncome: isIncome,
              isLoan: isLoan,
              isGoal: isGoal,
            );
            if (file != null) {
              return Image.file(
                file,
                width: size,
                height: size,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => _buildFallback(),
              );
            }
          } else if (pack.style == 'font' && pack.fontFamily != null) {
            final int? code = pack.resolveCategoryFontCodepoint(
              iconName: iconName,
              categoryName: categoryName,
              isIncome: isIncome,
              isLoan: isLoan,
              isGoal: isGoal,
            );
            if (code != null) {
              return Semantics(
                label: semanticLabel ?? categoryName,
                child: Text(
                  String.fromCharCode(code),
                  style: TextStyle(
                    fontFamily: pack.fontFamily,
                    fontSize: size,
                    height: 1.0,
                    color: color ?? IconTheme.of(context).color,
                  ),
                ),
              );
            }
          }
        }
        return _buildFallback();
      },
    );
  }
}

/// Default fallback icon when no specific semantic mapping is found.
const IconData kDefaultEzIcon = EzLucide.layoutGrid;
