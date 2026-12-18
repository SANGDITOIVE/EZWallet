import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:flutter/material.dart';

class ChangePagesArrows extends StatelessWidget {
  const ChangePagesArrows(
      {required this.onArrowLeft,
      required this.onArrowRight,
      required this.child,
      super.key});
  final VoidCallback onArrowLeft;
  final VoidCallback onArrowRight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        child,
        getIsFullScreen(context) == false
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsetsDirectional.all(8.0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GestureDetector(
                    onTap: onArrowLeft,
                    child: LiquidGlassCircle(
                      diameter: 46,
                      tintColor: Theme.of(context).colorScheme.primary,
                      isDarkOverride: isDark,
                      child: Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.arrow_left_outlined
                            : Icons.arrow_left_rounded,
                        size: 28,
                        color: isDark
                            ? Colors.white
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
        getIsFullScreen(context) == false
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsetsDirectional.all(8.0),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: GestureDetector(
                    onTap: onArrowRight,
                    child: LiquidGlassCircle(
                      diameter: 46,
                      tintColor: Theme.of(context).colorScheme.primary,
                      isDarkOverride: isDark,
                      child: Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.arrow_right_outlined
                            : Icons.arrow_right_rounded,
                        size: 28,
                        color: isDark
                            ? Colors.white
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}
