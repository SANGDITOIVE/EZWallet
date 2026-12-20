import 'package:budget/functions.dart';
import 'package:flutter/material.dart';

class OpenContainerNavigation extends StatelessWidget {
  OpenContainerNavigation({
    Key? key,
    required this.openPage,
    required this.button,
    this.closedColor,
    this.borderRadius = 250,
    this.closedElevation,
    this.customBorderRadius,
    this.onClosed,
    this.onOpen,
  }) : super(key: key);

  final Widget openPage;
  final Widget Function(VoidCallback openContainer) button;
  final Color? closedColor;
  final double borderRadius;
  final double? closedElevation;
  final BorderRadiusGeometry? customBorderRadius;
  final VoidCallback? onClosed;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    // Route directly via the GPU-cached, immediately opaque _EzWalletPageRoute
    // instead of package:animations' OpenContainer, which morphs with a
    // transparent openColor and scales heavy pages like AddTransactionPage
    // every frame (causing FPS drops and a transparent-to-solid flash at t=1.0).
    final Widget child = button(() async {
      if (onOpen != null) onOpen!();
      await pushRoute(context, openPage);
      if (onClosed != null) onClosed!();
    });
    return ClipRRect(
      borderRadius: customBorderRadius ??
          BorderRadiusDirectional.circular(borderRadius),
      child: Container(
        color: closedColor ?? Colors.transparent,
        child: child,
      ),
    );
  }
}
