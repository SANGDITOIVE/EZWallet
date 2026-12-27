import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:timer_builder/timer_builder.dart';

class HomePageUsername extends StatelessWidget {
  final AnimationController animationControllerHeader;
  final AnimationController animationControllerHeader2;
  final bool showUsername;
  final bool showGreeting;
  final String username;
  final Function enterNameBottomSheet;

  HomePageUsername({
    required this.animationControllerHeader,
    required this.animationControllerHeader2,
    required this.showUsername,
    required this.showGreeting,
    required this.username,
    required this.enterNameBottomSheet,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (showUsername && showGreeting)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 9),
            child: AnimatedBuilder(
              animation: animationControllerHeader,
              builder: (_, child) {
                return Transform.translate(
                  offset: Offset(
                    0,
                    20 - 20 * (animationControllerHeader.value),
                  ),
                  child: child,
                );
              },
              child: FadeTransition(
                opacity: animationControllerHeader2,
                child: PartyHat(
                  size: 20,
                  enabled: showUsername,
                  child: TextFont(
                    text: getWelcomeMessage(),
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                    textColor: context.appTokens.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        AnimatedBuilder(
          animation: animationControllerHeader,
          builder: (_, child) {
            return Transform.scale(
              alignment: AlignmentDirectional.bottomStart,
              scale: animationControllerHeader.value < 0.5
                  ? 0.5 * 0.4 + 0.6
                  : (animationControllerHeader.value) * 0.4 + 0.6,
              child: Tappable(
                color: Colors.transparent,
                onTap: () {
                  enterNameBottomSheet(context);
                },
                onLongPress: () {
                  enterNameBottomSheet(context);
                },
                borderRadius: 15,
                child: child ?? SizedBox.shrink(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 9),
            child: MediaQuery.withNoTextScaling(
              child: PartyHat(
                size: 28,
                enabled: !(showUsername && showGreeting),
                child: TextFont(
                  text: !showUsername ? "home".tr() : username,
                  fontWeight: FontWeight.w700,
                  fontSize: 28,
                  textColor: context.appTokens.textPrimary,
                ),
              ),
            ),
          ),
        ),
        // D2: Compact date/time directly under greeting on tablet ONLY (replaces sidebar clock).
        if (context.isTabletWindow)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 9, end: 9, top: 4),
            child: TimerBuilder.periodic(
              const Duration(seconds: 30),
              builder: (context) {
                final DateTime now = DateTime.now();
                final String locale = context.locale.toString();
                final String dateLabel = DateFormat('EEEE, d MMM · HH:mm', locale)
                    .format(now);
                return TextFont(
                  text: dateLabel,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  textColor: context.appTokens.textSecondary,
                  maxLines: 1,
                );
              },
            ),
          ),
      ],
    );
  }
}

class HomePageWelcomeBannerSmall extends StatelessWidget {
  const HomePageWelcomeBannerSmall(
      {required this.showUsername,
      required this.showGreeting,
      required this.username,
      super.key});
  final bool showUsername;
  final bool showGreeting;
  final String username;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 17, end: 5),
      child: PartyHat(
        child: TextFont(
          text:
              showGreeting && showUsername ? getWelcomeMessage() : "home".tr(),
          fontWeight: FontWeight.w700,
          fontSize: getIsFullScreen(context) ? 24 : 26,
          textColor: context.appTokens.textPrimary,
        ),
      ),
    );
  }
}

class PartyHat extends StatelessWidget {
  const PartyHat(
      {required this.child, this.enabled = true, this.size = 25, super.key});
  final Widget child;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    // T12: Never overlap seasonal hat on tablet Home title (phone untouched).
    if (enabled == false || context.maybePro != null || context.isTabletWindow) {
      return child;
    }
    String? hatIcon;
    if (DateTime.now().month == 12 && DateTime.now().day == 31) {
      hatIcon = "party-hat.png";
    } else if (DateTime.now().month == 1 && DateTime.now().day == 1) {
      hatIcon = "party-hat.png";
    } else if (DateTime.now().month == 12 && DateTime.now().day >= 15) {
      hatIcon = "santa-hat.png";
    }
    if (hatIcon == null) return child;
    final hatFile = AssetPackRuntime.activeIconPack.value.resolveImageFile(hatIcon);
    if (hatFile == null) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        PositionedDirectional(
          start: -7,
          top: -16.6,
          child: Transform.rotate(
            angle: -0.24,
            child: Image.file(
              hatFile,
              width: size,
            ),
          ),
        ),
      ],
    );
  }
}
