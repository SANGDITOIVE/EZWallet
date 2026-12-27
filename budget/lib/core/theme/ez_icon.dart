import 'dart:io';

import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

/// Unified EZWallet icon widget.
/// Default built-in: monochrome 2D thin-stroke `EzLucide`.
/// Automatically switches when the user activates an `icon_pack` plugin.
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

/// Default fallback icon when no specific semantic mapping is found.
const IconData kDefaultEzIcon = EzLucide.layoutGrid;
