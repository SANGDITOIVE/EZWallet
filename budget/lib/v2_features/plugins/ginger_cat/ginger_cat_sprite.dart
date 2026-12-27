import 'dart:io';

import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_state_machine.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:flutter/material.dart';

typedef GingerCatPoseFileResolver = File? Function(String fileName);

/// Renders a static transparent PNG sprite pose for Mèo GINGER, falling back
/// cleanly to a minimal theme-aware placeholder block while running v1.0.0.
class GingerCatSprite extends StatelessWidget {
  const GingerCatSprite({
    super.key,
    required this.pose,
    required this.renderWidth,
    required this.renderHeight,
    required this.bodyWidth,
    this.fileResolver,
  });

  final GingerCatPose pose;
  final double renderWidth;
  final double renderHeight;
  final double bodyWidth;
  final GingerCatPoseFileResolver? fileResolver;

  @override
  Widget build(BuildContext context) {
    final File? file = fileResolver != null
        ? fileResolver!(pose.fileName)
        : AssetPackRuntime.resolveGingerCatImage(pose.fileName);

    if (file != null && file.existsSync()) {
      return Image.file(
        file,
        width: renderWidth,
        height: renderHeight,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => _PlaceholderCatBlock(
          pose: pose,
          renderWidth: renderWidth,
          renderHeight: renderHeight,
          bodyWidth: bodyWidth,
        ),
      );
    }

    return _PlaceholderCatBlock(
      pose: pose,
      renderWidth: renderWidth,
      renderHeight: renderHeight,
      bodyWidth: bodyWidth,
    );
  }
}

class _PlaceholderCatBlock extends StatelessWidget {
  const _PlaceholderCatBlock({
    required this.pose,
    required this.renderWidth,
    required this.renderHeight,
    required this.bodyWidth,
  });

  final GingerCatPose pose;
  final double renderWidth;
  final double renderHeight;
  final double bodyWidth;

  @override
  Widget build(BuildContext context) {
    final t = context.appTokens;
    return SizedBox(
      width: renderWidth,
      height: renderHeight,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          width: bodyWidth * 0.72,
          height: renderHeight * 0.68,
          decoration: BoxDecoration(
            color: t.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.cardBorder, width: 1.0),
          ),
          alignment: Alignment.center,
          child: Text(
            pose.stem,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: t.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
