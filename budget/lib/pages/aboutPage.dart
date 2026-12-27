import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/accountsPage.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/debugPage.dart';
import 'package:budget/pages/detailedChangelogPage.dart';
import 'package:budget/pages/legalDocsPage.dart';
import 'package:budget/pages/onBoardingPage.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/app_icon_presets.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/ginger_cat_unlock_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_registry_service.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/ratingPopup.dart';
import 'package:budget/widgets/showChangelog.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:budget/colors.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({Key? key}) : super(key: key);

  @override
  State<AboutPage> createState() => AboutPageState();
}

class AboutPageState extends State<AboutPage> {
  @override
  Widget build(BuildContext context) {
    final bool isVi = context.locale.languageCode == 'vi';
    bool fullScreenLayout = enableDoubleColumn(context);
    Color containerColor = appStateSettings["materialYou"]
        ? dynamicPastel(
            context, Theme.of(context).colorScheme.secondaryContainer,
            amountLight: 0.2, amountDark: 0.6)
        : ProTokens.of(context).bgElevated;

    final ProTokens pro = context.pro;
    Widget ezwalletInformation = Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: FeatureSceneMedia(
            scene: OnboardingMediaScene.welcome,
            height: 176,
            borderRadius: BorderRadius.circular(20),
            showBottomScrim: true,
            scrimOpacity: pro.isDark ? 0.90 : 0.92,
            borderColor: pro.borderSubtle,
            alignment: const Alignment(0, -0.15),
            overlayChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image(
                      image: AssetImage(AppIconService.activePreset.assetPath),
                      height: 60,
                      width: 60,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Tappable(
                          borderRadius:
                              getPlatform() == PlatformOS.isIOS ? 10 : 15,
                          onLongPress: () {
                            if (allowDebugFlags) {
                              pushRoute(
                                context,
                                DebugPage(),
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                                vertical: 2, horizontal: 6),
                            child: TextFont(
                              text: globalAppName,
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                              textColor: pro.textPrimary,
                              textAlign: TextAlign.start,
                              maxLines: 2,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                              vertical: 0, horizontal: 6),
                          child: TextFont(
                            text: getVersionString(),
                            fontSize: 13.5,
                            textColor: pro.textSecondary,
                            textAlign: TextAlign.start,
                            maxLines: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 15),
          child: TextFont(
            text: isVi
                ? "Ứng dụng quản lý tài chính cá nhân thông minh, tối giản và ưu tiên quyền riêng tư."
                : "Smart, minimalist personal finance & expense tracker built with privacy first.",
            fontSize: 14,
            textColor: ProTokens.of(context).textSecondary,
            textAlign: TextAlign.center,
            maxLines: 4,
          ),
        ),
      ],
    );

    Widget ezwalletHighlights = Padding(
      padding:
          const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 5),
      child: Container(
        decoration: BoxDecoration(
          color: containerColor,
          borderRadius:
              BorderRadius.circular(getPlatform() == PlatformOS.isIOS ? 10 : 15),
        ),
        padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFont(
              text: isVi ? "Về EZwallet" : "About EZwallet",
              fontSize: 17,
              fontWeight: FontWeight.bold,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _AboutBullet(
              icon: Icons.bolt_rounded,
              text: isVi
                  ? "Ghi chép chi tiêu, thu nhập, chuyển khoản và quét hóa đơn nhanh chóng trong vài chạm."
                  : "Record expenses, income, transfers, and receipt scans in just a few taps.",
            ),
            _AboutBullet(
              icon: Icons.notifications_active_rounded,
              text: isVi
                  ? "Tự động đọc biến động số dư ngân hàng cục bộ ngay trên thiết bị, không gửi dữ liệu ra máy chủ ngoài."
                  : "Local on-device bank notification parsing with zero external server tracking.",
            ),
            _AboutBullet(
              icon: Icons.cloud_done_rounded,
              text: isVi
                  ? "Sao lưu & đồng bộ Delta Sync an toàn trực tiếp qua Google Drive cá nhân của bạn."
                  : "Secure Delta Sync backup directly through your personal Google Drive.",
            ),
            _AboutBullet(
              icon: Icons.insights_rounded,
              text: isVi
                  ? "Theo dõi ngân sách, khoản vay, mục tiêu tiết kiệm và biểu đồ phân tích chi tiêu trực quan."
                  : "Track budgets, loans, savings goals, and interactive spending analytics.",
            ),
          ],
        ),
      ),
    );

    List<Widget> authorSection = [
      Padding(
        padding:
            const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 7),
        child: Center(
          child: TextFont(
            text: isVi ? "Phát triển bởi" : "Created by",
            fontSize: 20,
            fontWeight: FontWeight.bold,
            textAlign: TextAlign.center,
            maxLines: 2,
          ),
        ),
      ),
      GingerLabAuthorCard(
        containerColor: containerColor,
        isVi: isVi,
      ),
    ];

    List<Widget> graphics = [
      AboutInfoBox(
        title: "freepik-credit".tr(),
        link: "https://www.flaticon.com/authors/freepik",
      ),
      AboutInfoBox(
        title: "font-awesome-credit".tr(),
        link: "https://fontawesome.com/",
      ),
      AboutInfoBox(
        title: "pch-vector-credit".tr(),
        link: "https://www.freepik.com/author/pch-vector",
      ),
    ];

    List<Widget> majorTools = [
      AboutInfoBox(
        title: "Flutter",
        link: "https://flutter.dev/",
        padding: fullScreenLayout
            ? const EdgeInsetsDirectional.symmetric(
                horizontal: 7.5, vertical: 5)
            : null,
      ),
      AboutInfoBox(
        title: "Drift SQL Database",
        link: "https://drift.simonbinder.eu/",
        padding: fullScreenLayout
            ? const EdgeInsetsDirectional.symmetric(
                horizontal: 7.5, vertical: 5)
            : null,
      ),
      AboutInfoBox(
        title: "FL Charts",
        link: "https://github.com/imaNNeoFighT/fl_chart",
        padding: fullScreenLayout
            ? const EdgeInsetsDirectional.symmetric(
                horizontal: 7.5, vertical: 5)
            : null,
      ),
      AboutInfoBox(
        title: "Google Drive API",
        link: "https://developers.google.com/drive",
        padding: fullScreenLayout
            ? const EdgeInsetsDirectional.symmetric(
                horizontal: 7.5, vertical: 5)
            : null,
      ),
      AboutInfoBox(
        title: "exchange-rates-api".tr(),
        link: "https://github.com/fawazahmed0/exchange-api",
        padding: fullScreenLayout
            ? const EdgeInsetsDirectional.symmetric(
                horizontal: 7.5, vertical: 5)
            : null,
      ),
    ];

    return PageFramework(
      dragDownToDismiss: true,
      title: "about".tr(),
      getExtraHorizontalPadding: (context) {
        double maxWidth = 900;
        double widthOfScreen = MediaQuery.sizeOf(context).width -
            getWidthNavigationSidebar(context);
        return enableDoubleColumn(context)
            ? max(0, (widthOfScreen - maxWidth) / 2)
            : getHorizontalPaddingConstrained(context);
      },
      sliversBefore: false,
      slivers: const [
        SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
      listWidgets: fullScreenLayout
          ? [
              LayoutBuilder(
                builder: (context, constraints) {
                  // T13: Equal-width balanced 2-column layout on tablet.
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ezwalletInformation,
                            const SizedBox(height: 15),
                            ezwalletHighlights,
                            const SizedBox(height: 10),
                            AboutLinks(containerColor: containerColor),
                            const HorizontalBreak(
                                padding: EdgeInsetsDirectional.symmetric(
                                    horizontal: 10, vertical: 20)),
                            const AboutDeepLinking(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (Widget item in authorSection)
                              Row(children: [Expanded(child: item)]),
                            const HorizontalBreak(
                                padding: EdgeInsetsDirectional.symmetric(
                                    horizontal: 10, vertical: 20)),
                            for (Widget graphicAcknowledge in graphics)
                              Row(children: [
                                Expanded(child: graphicAcknowledge)
                              ]),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const HorizontalBreak(
                  padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 10, vertical: 20)),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 7.5),
                child: SpreadExpandFlex(majorTools: majorTools, maxPerRow: 3),
              ),
              const SizedBox(height: 24),
              const _AboutDangerZoneCard(),
            ]
          : [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 15, vertical: 7),
                child: ezwalletInformation,
              ),
              const SizedBox(height: 10),
              ezwalletHighlights,
              const SizedBox(height: 10),
              ...authorSection,
              const SizedBox(height: 10),
              const HorizontalBreak(),
              const SizedBox(height: 10),
              AboutLinks(containerColor: containerColor),
              const SizedBox(height: 5),
              if (getPlatform(ignoreEmulation: true) == PlatformOS.isAndroid ||
                  kIsWeb)
                Padding(
                  padding:
                      const EdgeInsetsDirectional.only(top: 10, bottom: 10),
                  child: HorizontalBreakAbove(
                      child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 15, vertical: 7),
                        child: Center(
                          child: TextFont(
                            text: "advanced-automation".tr(),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            textAlign: TextAlign.center,
                            maxLines: 5,
                          ),
                        ),
                      ),
                      const AboutDeepLinking(),
                      const SizedBox(height: 10),
                    ],
                  )),
                ),
              const HorizontalBreak(),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 15, vertical: 7),
                child: Center(
                  child: TextFont(
                    text: "major-tools".tr(),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    textAlign: TextAlign.center,
                    maxLines: 5,
                  ),
                ),
              ),
              ...majorTools,
              const SizedBox(height: 15),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 15, vertical: 7),
                child: Center(
                  child: TextFont(
                    text: "graphics".tr(),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    textAlign: TextAlign.center,
                    maxLines: 5,
                  ),
                ),
              ),
              ...graphics,
              const SizedBox(height: 20),
              // Keep Delete All Data inside Danger Zone on tablet only; phone layout unchanged.
              if (MediaQuery.sizeOf(context).width >= 600)
                const _AboutDangerZoneCard(),
              if (MediaQuery.sizeOf(context).width < 600)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 15, vertical: 5),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      getPlatform() == PlatformOS.isIOS ? 10 : 15,
                    ),
                    child: Tappable(
                      onTap: () => deleteAllDataFlow(context),
                      borderRadius: 0,
                      color: Colors.red.withOpacity(0.4),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                            start: 18, end: 18, top: 11, bottom: 11),
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_sweep_rounded,
                              size: 25,
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFont(
                                text: "delete-all-data".tr(),
                                fontSize: 17,
                                maxLines: 5,
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_right_rounded,
                              size: 22,
                              color: ProTokens.of(context).textPrimary.withOpacity(0.3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
    );
  }
}

class _AboutBullet extends StatelessWidget {
  const _AboutBullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 19,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextFont(
              text: text,
              fontSize: 13.5,
              textColor: ProTokens.of(context).textSecondary,
              maxLines: 5,
            ),
          ),
        ],
      ),
    );
  }
}

class SpreadExpandFlex extends StatelessWidget {
  final List<Widget> majorTools;
  final int maxPerRow;

  SpreadExpandFlex({required this.majorTools, this.maxPerRow = 3});

  @override
  Widget build(BuildContext context) {
    List<Row> rows = [];
    List<Widget> currentRow = [];

    for (int i = 0; i < majorTools.length; i++) {
      currentRow.add(Expanded(child: majorTools[i]));

      if ((i + 1) % maxPerRow == 0 || i == majorTools.length - 1) {
        rows.add(Row(
          children: currentRow,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
        ));
        currentRow = [];
      }
    }

    return Column(
      children: rows,
    );
  }
}

void showChangelogForce(BuildContext context) {
  showChangelog(
    context,
    forceShow: true,
    majorChangesOnly: true,
    extraWidget: Padding(
      padding: const EdgeInsetsDirectional.only(
        bottom: 10,
      ),
      child: Button(
        label: "view-detailed-changelog".tr(),
        onTap: () {
          popRoute(context);
          pushRoute(context, DetailedChangelogPage());
        },
      ),
    ),
  );
}

void openOnBoarding(BuildContext context) {
  pushRoute(
    context,
    OnBoardingPage(
      popNavigationWhenDone: true,
      showPreviewDemoButton: false,
    ),
  );
}

void openLicensesPage(BuildContext context) {
  showLicensePage(
      context: context,
      applicationName: globalAppName,
      applicationVersion: getVersionString(),
      applicationLegalese:
          "EZwallet — ${EzWalletPublisherInfo.brandLabel}\n"
              "Email: ${EzWalletPublisherInfo.contactEmail}\n"
              "Region: ${EzWalletPublisherInfo.regionEn}\n\n"
              "THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE." +
              "\n\n" +
              "exchange-rate-notice-description".tr());
}

void deleteAllDataFlow(BuildContext context) {
  openPopup(
    context,
    title: "erase-everything".tr(),
    description: "erase-everything-description".tr(),
    icon: Icons.warning_rounded,
    onExtraLabel2: "erase-synced-data-and-cloud-backups".tr(),
    onExtra2: () {
      popRoute(context);
      openBottomSheet(
        context,
        PopupFramework(
          title: "erase-cloud-data".tr(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: 18,
                  start: 5,
                  end: 5,
                ),
                child: TextFont(
                  text: "erase-cloud-data-description".tr(),
                  fontSize: 16.5,
                  textAlign: TextAlign.center,
                  maxLines: 10,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: SyncCloudBackupButton(
                      onTap: () async {
                        popRoute(context);
                        pushRoute(context, AccountsPage());
                      },
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: BackupsCloudBackupButton(
                      onTap: () async {
                        popRoute(context);
                        pushRoute(context, AccountsPage());
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
    onSubmit: () async {
      popRoute(context);
      openPopup(
        context,
        title: "erase-everything-warning".tr(),
        description: "erase-everything-warning-description".tr(),
        icon: Icons.warning_amber_rounded,
        onSubmit: () async {
          popRoute(context);
          clearDatabase(context);
        },
        onSubmitLabel: "erase".tr(),
        onCancelLabel: "cancel".tr(),
        onCancel: () {
          popRoute(context);
        },
      );
    },
    onSubmitLabel: "erase".tr(),
    onCancelLabel: "cancel".tr(),
    onCancel: () {
      popRoute(context);
    },
  );
}

class AboutLinks extends StatelessWidget {
  const AboutLinks({required this.containerColor, Key? key}) : super(key: key);
  final Color containerColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 5),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          getPlatform() == PlatformOS.isIOS ? 10 : 15,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () => _openEZwalletFaqSheet(context),
              icon: Icons.live_help_rounded,
              text: "guide-and-faq".tr(),
            ),
            const HorizontalBreak(padding: EdgeInsetsDirectional.zero),
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () =>
                  openBottomSheet(context, RatingPopup(), fullSnap: true),
              icon: Icons.rate_review_rounded,
              text: "feedback".tr(),
            ),
            const HorizontalBreak(padding: EdgeInsetsDirectional.zero),
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () => showChangelogForce(context),
              icon: Icons.list_alt_rounded,
              text: "changelog".tr(),
            ),
            const HorizontalBreak(padding: EdgeInsetsDirectional.zero),
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () => openOnBoarding(context),
              icon: Icons.door_front_door_rounded,
              text: "view-app-intro".tr(),
            ),
            const HorizontalBreak(padding: EdgeInsetsDirectional.zero),
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () => openLegalDocPage(
                context,
                LegalDocType.privacyPolicy,
              ),
              icon: Icons.policy_rounded,
              text: "privacy-policy".tr(),
            ),
            const HorizontalBreak(padding: EdgeInsetsDirectional.zero),
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () => openLegalDocPage(
                context,
                LegalDocType.termsOfUse,
              ),
              icon: Icons.gavel_rounded,
              text: context.locale.languageCode == 'vi'
                  ? "Điều khoản sử dụng"
                  : "Terms of Use",
            ),
            const HorizontalBreak(padding: EdgeInsetsDirectional.zero),
            _buildTappable(
              context: context,
              isExternalLink: false,
              onTap: () => openLicensesPage(context),
              icon: Icons.account_balance_rounded,
              text: "view-licenses-and-legalese".tr(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTappable(
      {required BuildContext context,
      required VoidCallback onTap,
      required IconData icon,
      required String text,
      required bool isExternalLink,
      Color? color}) {
    return Tappable(
      onTap: onTap,
      borderRadius: 0,
      color: color ?? containerColor,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
            start: 18, end: 18, top: 11, bottom: 11),
        child: Row(
          children: [
            Icon(
              icon,
              size: 25,
              color: Theme.of(context).colorScheme.secondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFont(
                text: text,
                fontSize: 17,
                maxLines: 5,
              ),
            ),
            Icon(
              isExternalLink
                  ? Icons.open_in_new_rounded
                  : Icons.keyboard_arrow_right_rounded,
              size: 22,
              color: ProTokens.of(context).textPrimary.withOpacity(0.3),
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutDangerZoneCard extends StatelessWidget {
  const _AboutDangerZoneCard();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.errorContainer.withOpacity(0.38),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: scheme.error.withOpacity(0.45),
            width: 1.0,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: scheme.error, size: 22),
                const SizedBox(width: 8),
                TextFont(
                  text: "settings_v3.danger.title".tr(),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  textColor: scheme.error,
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextFont(
              text: "settings_v3.danger.subtitle".tr(),
              fontSize: 13,
              textColor: scheme.onSurfaceVariant,
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                  side: BorderSide(color: scheme.error.withOpacity(0.6)),
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => deleteAllDataFlow(context),
                icon: const Icon(Icons.delete_sweep_rounded),
                label: Text("delete-all-data".tr()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AboutDeepLinking extends StatelessWidget {
  const AboutDeepLinking({super.key});

  @override
  Widget build(BuildContext context) {
    return AboutInfoBox(
      title: "deep-linking".tr(),
      showLink: false,
      link: "https://github.com/SANGDITOIVE/EZWallet#readme",
      list: [
        "deep-linking-description".tr(),
      ],
    );
  }
}

// Note that this is different than forceDeleteDB()
Future clearDatabase(BuildContext context) async {
  openLoadingPopup(context);
  await Future.wait([database.deleteEverything(), sharedPreferences.clear()]);
  await database.close();
  popRoute(context);
  restartAppPopup(context);
}

class AboutInfoBox extends StatelessWidget {
  const AboutInfoBox({
    Key? key,
    required this.title,
    this.link,
    this.list,
    this.color,
    this.listTextColor,
    this.padding,
    this.showLink = true,
  }) : super(key: key);

  final String title;
  final String? link;
  final List<String>? list;
  final Color? color;
  final Color? listTextColor;
  final EdgeInsetsGeometry? padding;
  final bool showLink;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ??
          const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 5),
      child: Tappable(
        onTap: () async {
          if (link != null) openUrl(link ?? "");
        },
        onLongPress: () {
          if (link != null) copyToClipboard(link ?? "");
        },
        color: color ??
            (appStateSettings["materialYou"]
                ? dynamicPastel(
                    context, Theme.of(context).colorScheme.secondaryContainer,
                    amountLight: 0.2, amountDark: 0.6)
                : ProTokens.of(context).bgElevated),
        borderRadius: getPlatform() == PlatformOS.isIOS ? 10 : 15,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 13, vertical: 15),
          child: Column(
            children: [
              TextFont(
                text: title,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                textAlign: TextAlign.center,
                maxLines: 5,
              ),
              const SizedBox(height: 6),
              if (link != null && showLink)
                TextFont(
                  text: link ?? "",
                  fontSize: 14,
                  textAlign: TextAlign.center,
                  textColor: ProTokens.of(context).textSecondary,
                  maxLines: 1,
                ),
              for (String item in list ?? [])
                TextFont(
                  text: item,
                  fontSize: 14,
                  textAlign: TextAlign.center,
                  textColor: listTextColor ?? ProTokens.of(context).textSecondary,
                  maxLines: 10,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

void _openEZwalletFaqSheet(BuildContext context) {
  final bool isVi = context.locale.languageCode == 'vi';
  openBottomSheet(
    context,
    PopupFramework(
      title: "guide-and-faq".tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FaqTile(
            q: isVi
                ? "1. Cách thêm chi tiêu / thu nhập / chuyển khoản nhanh?"
                : "1. How do I quickly add expense, income, or transfer?",
            a: isVi
                ? "Chạm nút dấu + trên thanh điều hướng để mở nhanh Chi tiêu / Thu nhập / Chuyển khoản / Quét hóa đơn."
                : "Tap the + button in the navigation bar to quickly open Spend / Income / Transfer / Scan.",
          ),
          _FaqTile(
            q: isVi
                ? "2. Giao dịch tự động từ ngân hàng hoạt động thế nào?"
                : "2. How does automatic bank notification parsing work?",
            a: isVi
                ? "Bật quyền Đọc thông báo trong Cài đặt → Tự động & Đồng bộ. Khi có giao dịch mới, biểu tượng duyệt ở góc trên bên phải sẽ hiện thông báo để bạn xác nhận."
                : "Enable Notification Listener in Settings → Auto & Sync. Incoming transactions appear in the top-right review icon for quick approval.",
          ),
          _FaqTile(
            q: isVi
                ? "3. Dữ liệu có được đồng bộ lên Google Drive không?"
                : "3. Is my data synced to Google Drive?",
            a: isVi
                ? "Có. EZwallet hỗ trợ đồng bộ hóa Delta Sync an toàn qua tài khoản Google Drive cá nhân của bạn trong phần Cài đặt."
                : "Yes. EZwallet supports secure Delta Sync with your personal Google Drive account in Settings.",
          ),
          const SizedBox(height: 10),
          Button(
            label: isVi ? "Xem tài liệu trên GitHub" : "Open GitHub Docs",
            onTap: () => openUrl("https://github.com/SANGDITOIVE/EZWallet#readme"),
          ),
        ],
      ),
    ),
  );
}

class _FaqTile extends StatelessWidget {
  final String q;
  final String a;
  const _FaqTile({required this.q, required this.a});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFont(
            text: q,
            fontSize: 15,
            fontWeight: FontWeight.bold,
            maxLines: 3,
          ),
          const SizedBox(height: 4),
          TextFont(
            text: a,
            fontSize: 13.5,
            textColor: ProTokens.of(context).textSecondary,
            maxLines: 6,
          ),
        ],
      ),
    );
  }
}

class GingerLabAuthorCard extends StatefulWidget {
  const GingerLabAuthorCard({
    super.key,
    required this.containerColor,
    required this.isVi,
    this.onLongPressOverride,
    this.tapClockOverride,
    this.onUnlockGingerCatOverride,
    this.isAndroidOverride,
  });

  static const String wordmarkLightAsset =
      'assets/images/ginger_lab_wordmark_light.png';
  static const String wordmarkDarkAsset =
      'assets/images/ginger_lab_wordmark_dark.png';
  static const String catAsset = 'assets/images/ginger_lab_cat.png';

  final Color containerColor;
  final bool isVi;
  final VoidCallback? onLongPressOverride;
  final DateTime Function()? tapClockOverride;
  final Future<GingerCatUnlockResult> Function()? onUnlockGingerCatOverride;
  final bool? isAndroidOverride;

  @override
  State<GingerLabAuthorCard> createState() => _GingerLabAuthorCardState();
}

class _GingerLabAuthorCardState extends State<GingerLabAuthorCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _petController;
  late final Animation<double> _scaleAnim;
  late final ConsecutiveTapTracker _tapTracker;
  Timer? _hideWhisperTimer;
  int _petCount = 0;
  bool _unlockInFlight = false;
  String? _whisperText;

  @override
  void initState() {
    super.initState();
    _tapTracker = ConsecutiveTapTracker(
      requiredTaps: 5,
      maxGap: const Duration(seconds: 2),
      clock: widget.tapClockOverride,
    );
    _petController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.93)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.93, end: 1.06)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 43,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
    ]).animate(_petController);
  }

  @override
  void dispose() {
    _hideWhisperTimer?.cancel();
    _petController.dispose();
    super.dispose();
  }

  String _messageForPetCount(int count, bool isVi) {
    if (count == 1) {
      return isVi
          ? "Meow~ Cảm ơn bạn đã tin dùng EZwallet!"
          : "Meow~ Thanks for using EZwallet!";
    }
    if (count == 2) {
      return isVi
          ? "Purr... Giữ ví luôn rủng rỉnh nhé!"
          : "Purr... May your wallet stay full!";
    }
    if (count == 3 || count % 7 == 0) {
      return isVi
          ? "Gừ gừ~ Nhấn giữ thẻ để xem thông tin GINGER's Lab"
          : "Purr~ Long-press to view GINGER's Lab info";
    }
    if (count % 5 == 0) {
      return isVi
          ? "Meow! Bạn đã vuốt ve mèo Gừng $count lần rồi đó"
          : "Meow! You've petted the Ginger cat $count times";
    }
    final List<String> pool = isVi
        ? const [
            "Mèo Gừng chúc bạn chi tiêu thông minh mỗi ngày!",
            "Purr~ Tối giản, riêng tư và gọn gàng.",
            "Meow~ Một ngày tài chính thật nhẹ nhàng nhé!",
          ]
        : const [
            "Ginger cat wishes you smart spending every day!",
            "Purr~ Minimalist, private, and calm.",
            "Meow~ Have a smooth financial day!",
          ];
    return pool[count % pool.length];
  }

  Future<void> _runGingerCatUnlock() async {
    _unlockInFlight = true;
    try {
      final GingerCatUnlockResult result =
          widget.onUnlockGingerCatOverride != null
              ? await widget.onUnlockGingerCatOverride!()
              : await GingerCatUnlockService(
                  manager: PluginManager(database),
                  registryService: PluginRegistryService(),
                  allowDebugBundledFallback: kDebugMode,
                ).unlockAndInstall();
      if (!mounted) return;
      _hideWhisperTimer?.cancel();
      final String message;
      switch (result.outcome) {
        case GingerCatUnlockOutcome.unlockedAndInstalled:
        case GingerCatUnlockOutcome.alreadyInstalled:
          message = widget.isVi
              ? "Mèo GINGER đã sẵn sàng trên Trang chủ!"
              : "GINGER Cat is ready on Home!";
          break;
        case GingerCatUnlockOutcome.unlockedOffline:
          message = widget.isVi
              ? "Đã mở khóa Mèo GINGER! Kết nối mạng rồi vào Tiện ích > Trạng thái để tải về."
              : "GINGER Cat unlocked! Connect to the internet and download in Plugins > Status.";
          break;
        case GingerCatUnlockOutcome.unsupportedPlatform:
        case GingerCatUnlockOutcome.error:
          message = result.message ??
              (widget.isVi
                  ? "Chưa thể tải Mèo GINGER lúc này. Hãy thử lại trong Tiện ích > Trạng thái."
                  : "Unable to download GINGER Cat right now. Retry in Plugins > Status.");
          break;
      }
      setState(() {
        _whisperText = message;
      });
      _hideWhisperTimer = Timer(const Duration(milliseconds: 4500), () {
        if (!mounted) return;
        setState(() {
          _whisperText = null;
        });
      });
    } finally {
      _unlockInFlight = false;
    }
  }

  void _handlePetTap() {
    final int nextCount = _petCount + 1;
    final int streak = _tapTracker.recordTap();
    final bool canUsePlugin =
        widget.isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);
    final bool alreadyUnlocked = AssetPackRuntime.isGingerCatUnlocked;

    if (canUsePlugin && streak == 5 && !alreadyUnlocked && !_unlockInFlight) {
      HapticFeedback.lightImpact();
      _tapTracker.reset();
      _petController.forward(from: 0);
      _hideWhisperTimer?.cancel();
      setState(() {
        _petCount = nextCount;
        _whisperText = widget.isVi
            ? "Meow~ Bạn vừa mở khóa Mèo GINGER! Đang đón bé về Trang chủ..."
            : "Meow~ You unlocked GINGER Cat! Bringing it to Home...";
      });
      _hideWhisperTimer = Timer(const Duration(milliseconds: 4500), () {
        if (!mounted) return;
        setState(() {
          _whisperText = null;
        });
      });
      unawaited(_runGingerCatUnlock());
      return;
    }

    if (nextCount % 5 == 0) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    _petController.forward(from: 0);
    _hideWhisperTimer?.cancel();
    setState(() {
      _petCount = nextCount;
      _whisperText = _messageForPetCount(nextCount, widget.isVi);
    });
    _hideWhisperTimer = Timer(const Duration(milliseconds: 3800), () {
      if (!mounted) return;
      setState(() {
        _whisperText = null;
      });
    });
  }

  void _handleOpenStudioSheet() {
    HapticFeedback.mediumImpact();
    if (widget.onLongPressOverride != null) {
      widget.onLongPressOverride!();
      return;
    }
    _openGingerLabSheet(
      context,
      containerColor: widget.containerColor,
      isVi: widget.isVi,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String wordmarkAsset = isDark
        ? GingerLabAuthorCard.wordmarkDarkAsset
        : GingerLabAuthorCard.wordmarkLightAsset;
    final double tiltDirection = _petCount.isOdd ? 1.0 : -1.0;

    return Padding(
      padding:
          const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 5),
      child: Semantics(
        label: "GINGER's Lab",
        hint: widget.isVi
            ? "Chạm để vuốt ve mèo, nhấn giữ để xem thông tin GINGER's Lab"
            : "Tap to pet the cat, long-press to view GINGER's Lab info",
        button: true,
        child: Tappable(
          onTap: _handlePetTap,
          onLongPress: _handleOpenStudioSheet,
          color: widget.containerColor,
          borderRadius: getPlatform() == PlatformOS.isIOS ? 10 : 15,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Image.asset(
                  wordmarkAsset,
                  height: 22,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
                const SizedBox(height: 10),
                AnimatedBuilder(
                  animation: _petController,
                  builder: (context, child) {
                    final double tilt =
                        sin(_petController.value * pi * 2) * 0.032 * tiltDirection;
                    return Transform.rotate(
                      angle: tilt,
                      child: Transform.scale(
                        scale: _scaleAnim.value,
                        child: child,
                      ),
                    );
                  },
                  child: Image.asset(
                    GingerLabAuthorCard.catAsset,
                    height: 112,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _whisperText == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Row(
                              key: ValueKey<String>(_whisperText!),
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.pets_rounded,
                                  size: 14,
                                  color: Color(0xFFD9822B),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: TextFont(
                                    text: _whisperText!,
                                    fontSize: 12.5,
                                    textColor: ProTokens.of(context).textSecondary,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _openGingerLabSheet(
  BuildContext context, {
  required Color containerColor,
  required bool isVi,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final String wordmarkAsset = isDark
      ? GingerLabAuthorCard.wordmarkDarkAsset
      : GingerLabAuthorCard.wordmarkLightAsset;

  openBottomSheet(
    context,
    PopupFramework(
      title: "GINGER's Lab",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  wordmarkAsset,
                  height: 22,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
                const SizedBox(height: 8),
                Image.asset(
                  GingerLabAuthorCard.catAsset,
                  height: 92,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextFont(
            text: isVi
                ? "Studio phát triển ứng dụng độc lập tại ${EzWalletPublisherInfo.regionVi} — tập trung xây dựng những sản phẩm tối giản, ưu tiên quyền riêng tư và hữu ích mỗi ngày."
                : "Independent app studio based in ${EzWalletPublisherInfo.regionEn} — crafting minimalist, privacy-first tools for everyday life.",
            fontSize: 14,
            textColor: ProTokens.of(context).textSecondary,
            textAlign: TextAlign.center,
            maxLines: 5,
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFont(
                        text: isVi
                            ? EzWalletPublisherInfo.regionVi
                            : EzWalletPublisherInfo.regionEn,
                        fontSize: 13.5,
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.mail_outline_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: TextFont(
                        text: EzWalletPublisherInfo.contactEmail,
                        fontSize: 13.5,
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Button(
                  label: isVi ? "Sao chép Email" : "Copy Email",
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  textColor: Theme.of(context).colorScheme.onSecondaryContainer,
                  onTap: () {
                    copyToClipboard(EzWalletPublisherInfo.contactEmail);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Button(
                  label: isVi ? "Gửi Email" : "Send Email",
                  onTap: () {
                    openUrl(
                      "mailto:${EzWalletPublisherInfo.contactEmail}?subject=EZwallet%20Feedback",
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
