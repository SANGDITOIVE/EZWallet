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

  static String resolveAssetPath({
    required bool noSearchResultsVariation,
    required bool isPocket,
    required bool isDark,
  }) {
    final String kind = noSearchResultsVariation ? 'empty_search' : 'empty_tx';
    final String style = isPocket ? 'pocket' : 'web3';
    final String tone = isDark ? 'dark' : 'light';
    return 'assets/images/${kind}_${style}_$tone.webp';
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens? proTokens = context.maybePro;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isPocket = proTokens?.isPocket ?? false;

    return FadeIn(
      duration: const Duration(milliseconds: 200),
      child: Opacity(
        opacity: isDark ? 0.92 : 1,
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
                  final String assetPath = NoResults.resolveAssetPath(
                    noSearchResultsVariation: noSearchResultsVariation,
                    isPocket: isPocket,
                    isDark: isDark,
                  );
                  final Widget bundledIllustration = Container(
                    constraints: BoxConstraints(
                      maxWidth: maxWidth,
                      maxHeight: maxWidth,
                    ),
                    child: Image.asset(
                      assetPath,
                      width: maxWidth,
                      height: maxWidth,
                      cacheWidth: 512,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
                  );
                  if (proTokens != null) {
                    return ValueListenableBuilder<
                        Map<String, ActiveDecorationPackState>>(
                      valueListenable: AssetPackRuntime.activeDecorations,
                      builder: (context, _, __) {
                        final bool usePro3dPlugin =
                            AssetPackRuntime.isPro3dActive && !isPocket;
                        if (!usePro3dPlugin) {
                          return EmptyStateBreathing(
                            child: RepaintBoundary(
                              child: bundledIllustration,
                            ),
                          );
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
                                fallback: bundledIllustration,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  }
                  return bundledIllustration;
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
