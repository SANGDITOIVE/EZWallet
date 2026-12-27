import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/material.dart';

class NoResults extends StatelessWidget {
  const NoResults({
    Key? key,
    required this.message,
    this.tintColor,
    this.padding,
    this.noSearchResultsVariation = false,
  }) : super(key: key);
  final String message;
  final Color? tintColor;
  final EdgeInsetsDirectional? padding;
  final bool noSearchResultsVariation;

  @override
  Widget build(BuildContext context) {
    return FadeIn(
      duration: const Duration(milliseconds: 200),
      child: Opacity(
        opacity: Theme.of(context).brightness == Brightness.light ? 1 : 0.92,
        child: Center(
          child: Padding(
            padding: padding ??
                EdgeInsetsDirectional.only(
                  top: MediaQuery.sizeOf(context).height * 0.4 > 400 ? 90 : 32,
                  end: 30,
                  start: 30,
                ),
            child: Column(
              children: [
                Builder(builder: (context) {
                  final double screenH = MediaQuery.sizeOf(context).height;
                  final double screenW = MediaQuery.sizeOf(context).width;
                  final double maxWidth = screenH <= screenW
                      ? (screenH * 0.4 > 260 ? 260 : screenH * 0.4)
                      : 230;
                  final Widget illustration = Container(
                    constraints: BoxConstraints(
                      maxWidth: maxWidth,
                      maxHeight: maxWidth,
                    ),
                    child: Image.asset(
                      noSearchResultsVariation
                          ? "assets/images/no_search_ginger.png"
                          : "assets/images/empty_state_ginger.png",
                      fit: BoxFit.contain,
                    ),
                  );
                  if (context.maybePro != null) {
                    return ValueListenableBuilder<
                        Map<String, ActiveDecorationPackState>>(
                      valueListenable: AssetPackRuntime.activeDecorations,
                      builder: (context, _, __) {
                        if (!AssetPackRuntime.isPro3dActive) {
                          return illustration;
                        }
                        return EmptyStateBreathing(
                          child: RepaintBoundary(
                            child: ShaderMask(
                              shaderCallback: (Rect bounds) =>
                                  const RadialGradient(
                                center: Alignment.center,
                                radius: 0.56,
                                colors: <Color>[
                                  Colors.white,
                                  Colors.white,
                                  Colors.transparent,
                                ],
                                stops: <double>[0.0, 0.62, 1.0],
                              ).createShader(bounds),
                              blendMode: BlendMode.dstIn,
                              child: ProAssets.image(
                                noSearchResultsVariation
                                    ? ProAssets.of(context).emptySearch
                                    : ProAssets.of(context).emptyTx,
                                width: 196,
                                height: 196,
                                cacheWidth: 480,
                                fallback: illustration,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  }
                  return illustration;
                }),
                SizedBox(height: 30),
                TextFont(
                  maxLines: 4,
                  fontSize: 15,
                  text: message,
                  textAlign: TextAlign.center,
                  textColor: ProTokens.of(context).textSecondary,
                ),
                // Lottie.asset('assets/animations/search-animation.json'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
