import 'dart:ui';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:sliding_sheet/sliding_sheet.dart';
import 'package:budget/widgets/scrollbarWrap.dart';
import 'package:budget/core/haptics/haptic_service.dart';

/// Marks descendants inside an active Pro blurred bottom sheet so
/// [PopupFramework] avoids painting an opaque surface over the blur layer.
class ProBlurSheetMarker extends InheritedWidget {
  const ProBlurSheetMarker({
    super.key,
    required this.useBlur,
    required super.child,
  });

  final bool useBlur;

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<ProBlurSheetMarker>()
            ?.useBlur ??
        false;
  }

  @override
  bool updateShouldNotify(ProBlurSheetMarker oldWidget) =>
      oldWidget.useBlur != useBlur;
}

bool getIsFullScreen(context) {
  return getWidthNavigationSidebar(context) > 0;
  double maxWidth = 700;
  return MediaQuery.sizeOf(context).width > maxWidth;
}

double getWidthBottomSheet(context) {
  double maxWidth = 650;
  return MediaQuery.sizeOf(context).width - getWidthNavigationSidebar(context) >
          maxWidth
      ? maxWidth
      : MediaQuery.sizeOf(context).width - getWidthNavigationSidebar(context);
}

double getHorizontalPaddingConstrained(BuildContext context,
    {bool enabled = true, double? customWidthToCalculateOn}) {
  if (enabled == false) return 0;
  double fullWidth =
      customWidthToCalculateOn ?? MediaQuery.sizeOf(context).width;
  if (fullWidth >= 550 &&
      fullWidth <= 1000 &&
      getIsFullScreen(context) == false) {
    double returnedPadding = 0;
    returnedPadding = fullWidth / 3 - 140;
    return returnedPadding < 0 ? 0 : returnedPadding;
  } else if (fullWidth <= 1000 &&
      getIsFullScreen(context) &&
      appStateSettings["expandedNavigationSidebar"] == true) {
    double returnedPadding = 0;
    returnedPadding = fullWidth / 5 - 125;
    return returnedPadding < 0 ? 0 : returnedPadding;
  }
  // When the navigation bar is closed
  else if (fullWidth <= 1000 &&
      getIsFullScreen(context) &&
      appStateSettings["expandedNavigationSidebar"] == false) {
    double returnedPadding = 0;
    returnedPadding = fullWidth / 3.5 - 125;
    return returnedPadding < 0 ? 0 : returnedPadding;
  } else if (getIsFullScreen(context) &&
      appStateSettings["expandedNavigationSidebar"] == false) {
    double returnedPadding = 0;
    returnedPadding = (fullWidth - 500) / 3;
    return returnedPadding < 0 ? 0 : returnedPadding;
  }

  return (fullWidth - getWidthBottomSheet(context)) / 3;
}

Color getPopupBackgroundColor(BuildContext context) {
  if (isProStyleActive()) {
    return getActiveProTokens(Theme.of(context).brightness).bgElevated2;
  }
  return appStateSettings["materialYou"]
      ? dynamicPastel(context, Theme.of(context).colorScheme.secondaryContainer,
          amountDark: 0.3, amountLight: 0.6)
      : getColor(context, "lightDarkAccent");
}

SheetController? bottomSheetControllerGlobalCustomAssigned;

late SheetController bottomSheetControllerGlobal;
// Set snap to false if there is a keyboard
Future openBottomSheet(
  context,
  child, {
  bool maxHeight = true,
  bool snap = true,
  bool resizeForKeyboard = true,
  bool showScrollbar = false,
  bool fullSnap = false,
  bool popupWithKeyboard =
      false, // If the popup is shown and an on screen keyboard focus is immediately required
  bool isDismissable = true,
  bool useCustomController = false,
  bool reAssignBottomSheetControllerGlobal = true,
  Widget Function(BuildContext context, ScrollController scrollController,
          SheetState sheetState)?
      customBuilder,
  bool useParentContextForTheme = true,
}) async {
  //minimize keyboard when open
  minimizeKeyboard(context);
  if (reAssignBottomSheetControllerGlobal)
    bottomSheetControllerGlobal = new SheetController();
  if (useCustomController == true)
    bottomSheetControllerGlobalCustomAssigned = new SheetController();

  // Fix over-scroll stretch when keyboard pops up quickly
  if (popupWithKeyboard) {
    Future.delayed(Duration(milliseconds: 100), () {
      (useCustomController
              ? bottomSheetControllerGlobalCustomAssigned
              : bottomSheetControllerGlobal)
          ?.scrollTo(0, duration: Duration(milliseconds: 100));
    });
  }

  BuildContext? themeContext =
      useParentContextForTheme && isContextValidForTheme(context)
          ? context
          : null;

  return await showSlidingBottomSheet(
    context,
    useRootNavigator: false,
    resizeToAvoidBottomInset: resizeForKeyboard,
    // getOSInsideWeb() == "iOS" ? false : resizeForKeyboard,
    builder: (context) {
      if (checkIfDefaultThemeData(themeContext)) themeContext = null;

      double deviceAspectRatio =
          MediaQuery.sizeOf(context).height / MediaQuery.sizeOf(context).width;
      final BuildContext effectiveThemeCtx = themeContext ?? context;
      final bool isPro = isProStyleActive();
      final bool useProBlur = isPro && allowProBackdropBlur();
      final ProTokens? proTokens =
          isPro ? getActiveProTokens(Theme.of(effectiveThemeCtx).brightness) : null;
      final double cornerRadius = proTokens?.isPocket == true
          ? 28
          : (getPlatform() == PlatformOS.isIOS ? 10 : 20);
      Color bottomPaddingColor = getPopupBackgroundColor(effectiveThemeCtx);
      final Duration sheetDuration = ProExperienceScope.motionOf(context)
          .resolveDuration(context, const Duration(milliseconds: 300));

      Widget wrapProSheetSurface(BuildContext innerCtx, Widget content) {
        if (!isPro || proTokens == null) return content;
        final BorderRadius topRadius = BorderRadius.vertical(
          top: Radius.circular(cornerRadius),
        );
        final Widget decorated = DecoratedBox(
          decoration: BoxDecoration(
            color: useProBlur
                ? proTokens.bgElevated2.withOpacity(proTokens.isDark ? 0.86 : 0.90)
                : proTokens.bgElevated2,
            borderRadius: topRadius,
            border: Border(
              top: BorderSide(color: proTokens.borderGlow, width: 1.0),
            ),
          ),
          child: ProBlurSheetMarker(
            useBlur: useProBlur,
            child: content,
          ),
        );
        if (!useProBlur) {
          return decorated;
        }
        return RepaintBoundary(
          child: ClipRRect(
            borderRadius: topRadius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: decorated,
            ),
          ),
        );
      }

      bool didFireTopSnapHaptic = false;
      return SlidingSheetDialog(
        isDismissable: isDismissable,
        maxWidth: getWidthBottomSheet(context),
        scrollSpec: ScrollSpec(
          overscroll: false,
          overscrollColor: Colors.transparent,
          showScrollbar: showScrollbar,
          scrollbar: ((child) => ScrollbarWrap(child: child)),
        ),
        controller: useCustomController
            ? bottomSheetControllerGlobalCustomAssigned
            : bottomSheetControllerGlobal,
        elevation: 0,
        isBackdropInteractable: true,
        dismissOnBackdropTap: true,
        cornerRadiusOnFullscreen: 0,
        avoidStatusBar: true,
        extendBody: true,
        // Add a header builder so that we get proper extension when full screen sliding sheets
        // extend properly past that notification bar
        headerBuilder: (context, state) {
          return SizedBox(height: 0);
        },
        // headerBuilder: (context, _) {
        //   if (handle) {
        //     return Padding(
        //       padding: const EdgeInsetsDirectional.only(bottom: 5.0),
        //       child: Container(
        //         width: 40,
        //         height: 5,
        //         decoration: BoxDecoration(
        //           shape: BoxShape.circle,
        //           color: Colors.red,
        //         ),
        //       ),
        //     );
        //   } else {
        //     return SizedBox();
        //   }
        // },
        snapSpec: SnapSpec(
          snap: snap,
          // Max snapping when on-screen keyboard because the keyboard takes up screen space!
          snappings: popupWithKeyboard == false &&
                  fullSnap == false &&
                  getIsFullScreen(context) == false &&
                  deviceAspectRatio > 2
              ? [0.6, 1]
              : [0.95, 1],
          positioning: SnapPositioning.relativeToAvailableSpace,
        ),
        customBuilder: customBuilder != null
            ? (context, controller, state) {
                if (checkIfDefaultThemeData(themeContext)) themeContext = null;

                return Material(
                  color: useProBlur ? Colors.transparent : null,
                  child: Theme(
                    data: Theme.of(themeContext ?? context),
                    child: wrapProSheetSurface(
                      context,
                      Container(
                        color: useProBlur ? Colors.transparent : bottomPaddingColor,
                        child: customBuilder(context, controller, state),
                      ),
                    ),
                  ),
                );
              }
            : null,
        listener: (SheetState state) {
          final bool atTop =
              state.maxExtent == 1 && state.isExpanded && state.isAtTop && state.progress == 1;
          if (atTop &&
              !didFireTopSnapHaptic &&
              state.currentScrollOffset == 0 &&
              ScrollConfiguration.of(context)
                      .getScrollPhysics(context)
                      .toString() !=
                  "BouncingScrollPhysics" &&
              getPlatform() != PlatformOS.isIOS) {
            didFireTopSnapHaptic = true;
            HapticService.instance.play(Haptic.snap);
          } else if (state.progress < 0.95) {
            didFireTopSnapHaptic = false;
          }
        },
        color: useProBlur ? Colors.transparent : bottomPaddingColor,
        cornerRadius: cornerRadius,
        duration: sheetDuration,
        builder: customBuilder != null
            ? null
            : (context, state) {
                if (checkIfDefaultThemeData(themeContext)) themeContext = null;

                return Material(
                  color: useProBlur ? Colors.transparent : null,
                  child: Theme(
                    data: Theme.of(themeContext ?? context),
                    child: wrapProSheetSurface(
                      context,
                      SingleChildScrollView(
                        child: child,
                      ),
                    ),
                  ),
                );
              },
      );
    },
  );
}

bool isContextValidForTheme(context) {
  try {
    Theme.of(context);
    return true;
  } catch (e) {
    return false;
  }
}

bool checkIfDefaultThemeData(BuildContext? context) {
  try {
    return context != null &&
        Theme.of(context).primaryColor == ThemeData().primaryColor &&
        Theme.of(context).secondaryHeaderColor ==
            ThemeData().secondaryHeaderColor &&
        Theme.of(context).colorScheme.background ==
            ThemeData().colorScheme.background &&
        Theme.of(context).cardColor == ThemeData().cardColor;
  } catch (e) {
    return true;
  }
}

// openBottomSheetWithKeyboard(context, child,
//     {bool maxHeight: true, bool handle: true}) {
//   //minimize keyboard when open
//   FocusScope.of(context).unfocus();
//   showModalBottomSheet(
//     shape: RoundedRectangleBorder(
//       borderRadius: BorderRadiusDirectional.circular(16),
//     ),
//     isScrollControlled: true,
//     isDismissible: false,
//     context: context,
//     backgroundColor: Colors.transparent,
//     builder: (contextBuilder) {
//       return Padding(
//         padding: EdgeInsetsDirectional.only(top: MediaQuery.paddingOf(context).top),
//         child: GestureDetector(
//           onTap: () {
//             popRoute(context);
//           },
//           child: Align(
//             alignment: AlignmentDirectional.bottomCenter,
//             child: Container(
//               padding: EdgeInsetsDirectional.only(
//                 bottom: MediaQuery.of(contextBuilder).viewInsets.bottom,
//               ),
//               decoration: BoxDecoration(
//                 color: getColor(context, "lightDarkAccent"),
//                 borderRadius: BorderRadiusDirectional.only(
//                   topend: Radius.circular(20),
//                   topstart: Radius.circular(20),
//                 ),
//               ),
//               child: child,
//             ),
//           ),
//         ),
//       );
//     },
//   );
// }
