import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_surface_decoration.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/database/tables.dart' show ObjectiveType;
import 'package:budget/pages/aboutPage.dart';
import 'package:budget/pages/billSplitter.dart';
import 'package:budget/pages/budgetsListPage.dart';
import 'package:budget/pages/creditDebtTransactionsPage.dart';
import 'package:budget/pages/editAssociatedTitlesPage.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/editCategoriesPage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/notificationsPage.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/pages/settingsPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/v2_features/home/ezwallet_tabs.dart';
import 'package:budget/v2_features/settings_auto/customize_nav_bar_page.dart';
import 'package:budget/v2_features/widgets/widget_localization.dart';
import 'package:budget/v2_features/widgets/widgets_gallery_page.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/ratingPopup.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/widgets/status_bar_progressive_blur.dart';
import 'package:flutter/material.dart';

/// Rebuilt "More" ("Tiện ích mở rộng") hub screen matching the exact visual
/// design, palette, sections, and custom flat-outlined vector iconography.
class ExtendedUtilitiesView extends StatelessWidget {
  final ScrollController scrollController;

  const ExtendedUtilitiesView({
    super.key,
    required this.scrollController,
  });

  void _openPage(BuildContext context, Widget page) {
    HapticService.instance.play(Haptic.tap);
    pushRoute(context, page);
  }

  void _switchToStackedPage(int pageIndex) {
    HapticService.instance.play(Haptic.select);
    pageNavigationFrameworkKey.currentState?.changePage(pageIndex);
  }

  @override
  Widget build(BuildContext context) {
    safeLocaleOf(context).toString();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVi = isVietnameseLocale(context);
    final hasSideNavigation = getIsFullScreen(context);

    final tokens = context.appTokens;
    final ProTokens? pro = context.maybePro;
    const bgColor = Colors.transparent;
    final sectionLabelColor = tokens.textSecondary;
    final headingBlue = pro?.textPrimary ?? tokens.accent;
    final subtitleColor = tokens.textSecondary;
    final cardTitleColor = tokens.textPrimary;

    // Tabs currently pinned on the bottom menu bar are hidden from "More" ("Thêm")
    // and vice versa (mutual exclusion).
    final Set<String> pinnedTabs =
        hasSideNavigation ? <String>{} : getActiveNavBarTabKeys().toSet();

    final bool showHome = !pinnedTabs.contains('home');
    final bool showTransactions = !pinnedTabs.contains('transactions');
    final bool showAllSpending = !pinnedTabs.contains('allSpending');
    final bool showBudgets = !pinnedTabs.contains('budgets');
    final bool showGoals = !pinnedTabs.contains('goals');
    final bool showLoans = !pinnedTabs.contains('loans');
    final bool showSubscriptions = !pinnedTabs.contains('subscriptions');
    final bool showScheduled = !pinnedTabs.contains('scheduled');

    final List<Widget> unpinnedMainCards = <Widget>[
      if (showHome)
        _PlanTileCard(
          label: isVi ? 'Trang chủ' : 'Home',
          bgColor: isDark ? const Color(0xFF17243A) : const Color(0xFFE8F1FD),
          borderColor:
              isDark ? const Color(0xFF284166) : const Color(0xFFC5DBFA),
          textColor: cardTitleColor,
          icon: Icon(
            Icons.home_rounded,
            size: 24,
            color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
          ),
          onTap: () => _switchToStackedPage(0),
        ),
      if (showTransactions)
        _PlanTileCard(
          label: isVi ? 'Giao dịch' : 'Transactions',
          bgColor: isDark ? const Color(0xFF142A36) : const Color(0xFFE3F3FC),
          borderColor:
              isDark ? const Color(0xFF214A60) : const Color(0xFFBAE0F7),
          textColor: cardTitleColor,
          icon: Icon(
            Icons.payments_rounded,
            size: 23,
            color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
          ),
          onTap: () => _switchToStackedPage(1),
        ),
    ];

    final List<Widget> financeCards = <Widget>[
      _FinanceSquareCard(
        label: isVi ? 'Tài khoản' : 'Accounts',
        bgColor: isDark ? const Color(0xFF17243A) : const Color(0xFFE8F1FD),
        borderColor: isDark ? const Color(0xFF284166) : const Color(0xFFC5DBFA),
        textColor: cardTitleColor,
        icon: pro != null
            ? _Pro3DIconTile(
                icon: Icons.account_balance_wallet_rounded,
                pro: pro,
              )
            : const SizedBox(
                width: 34,
                height: 30,
                child: CustomPaint(painter: _WalletIconPainter()),
              ),
        onTap: () => _openPage(context, EditWalletsPage()),
      ),
      if (showBudgets)
        _FinanceSquareCard(
          label: isVi ? 'Ngân sách' : 'Budgets',
          bgColor: isDark ? const Color(0xFF2E2614) : const Color(0xFFFFF2CC),
          borderColor:
              isDark ? const Color(0xFF52421F) : const Color(0xFFF5DC93),
          textColor: cardTitleColor,
          icon: pro != null
              ? _Pro3DIconTile(
                  icon: Icons.pie_chart_rounded,
                  pro: pro,
                )
              : const SizedBox(
                  width: 32,
                  height: 30,
                  child: CustomPaint(painter: _PieChartIconPainter()),
                ),
          onTap: () => _openPage(
            context,
            BudgetsListPage(enableBackButton: true),
          ),
        ),
      _FinanceSquareCard(
        label: isVi ? 'Danh mục' : 'Categories',
        bgColor: isDark ? const Color(0xFF261A36) : const Color(0xFFF3E8FD),
        borderColor: isDark ? const Color(0xFF452D63) : const Color(0xFFDEC4FA),
        textColor: cardTitleColor,
        icon: pro != null
            ? _Pro3DIconTile(
                icon: Icons.grid_view_rounded,
                pro: pro,
              )
            : const SizedBox(
                width: 32,
                height: 30,
                child: CustomPaint(painter: _CategoriesIconPainter()),
              ),
        onTap: () => _openPage(context, EditCategoriesPage()),
      ),
      _FinanceSquareCard(
        label: isVi ? 'Nhãn chi tiêu' : 'Titles',
        bgColor: isDark ? const Color(0xFF331D18) : const Color(0xFFFCE8E2),
        borderColor: isDark ? const Color(0xFF5C3128) : const Color(0xFFF5C7BA),
        textColor: cardTitleColor,
        icon: pro != null
            ? _Pro3DIconTile(
                icon: Icons.sell_rounded,
                pro: pro,
              )
            : const SizedBox(
                width: 30,
                height: 30,
                child: CustomPaint(painter: _TagIconPainter()),
              ),
        onTap: () => _openPage(context, EditAssociatedTitlesPage()),
      ),
    ];

    final List<Widget> planCards = <Widget>[
      if (showGoals)
        _PlanTileCard(
          label: isVi ? 'Mục tiêu' : 'Goals',
          bgColor: isDark ? const Color(0xFF331A1D) : const Color(0xFFFDE7E7),
          borderColor:
              isDark ? const Color(0xFF5C2B31) : const Color(0xFFF6C1C1),
          textColor: cardTitleColor,
          icon: pro != null
              ? _Pro3DIconTile(
                  icon: Icons.track_changes_rounded,
                  pro: pro,
                  size: 30,
                )
              : const SizedBox(
                  width: 26,
                  height: 26,
                  child: CustomPaint(painter: _TargetIconPainter()),
                ),
          onTap: () => _openPage(
            context,
            ObjectivesListPage(backButton: true),
          ),
        ),
      if (showLoans)
        _PlanTileCard(
          label: isVi ? 'Khoản vay & Nợ' : 'Loans & Debt',
          bgColor: isDark ? const Color(0xFF2E2614) : const Color(0xFFFFF2CC),
          borderColor:
              isDark ? const Color(0xFF52421F) : const Color(0xFFF5DC93),
          textColor: cardTitleColor,
          icon: pro != null
              ? _Pro3DIconTile(
                  icon: Icons.currency_exchange_rounded,
                  pro: pro,
                  size: 30,
                )
              : const SizedBox(
                  width: 26,
                  height: 26,
                  child: CustomPaint(painter: _LoanCoinIconPainter()),
                ),
          onTap: () => _openPage(
            context,
            CreditDebtTransactions(isCredit: null),
          ),
        ),
      if (showSubscriptions)
        _PlanTileCard(
          label: isVi ? 'Gói đăng ký' : 'Subscriptions',
          bgColor: isDark ? const Color(0xFF142C2E) : const Color(0xFFE0F4F4),
          borderColor:
              isDark ? const Color(0xFF234D52) : const Color(0xFFB5E2E2),
          textColor: cardTitleColor,
          icon: pro != null
              ? _Pro3DIconTile(
                  icon: Icons.autorenew_rounded,
                  pro: pro,
                  size: 30,
                )
              : const SizedBox(
                  width: 26,
                  height: 26,
                  child: CustomPaint(
                    painter: _SubscriptionCalendarIconPainter(),
                  ),
                ),
          onTap: () => _openPage(context, SubscriptionsPage()),
        ),
      if (showScheduled)
        _PlanTileCard(
          label: isVi ? 'Giao dịch định kỳ' : 'Scheduled',
          bgColor: isDark ? const Color(0xFF162D1D) : const Color(0xFFE3F6E8),
          borderColor:
              isDark ? const Color(0xFF265234) : const Color(0xFFB9E4C5),
          textColor: cardTitleColor,
          icon: pro != null
              ? _Pro3DIconTile(
                  icon: Icons.event_repeat_rounded,
                  pro: pro,
                  size: 30,
                )
              : const SizedBox(
                  width: 26,
                  height: 26,
                  child: CustomPaint(
                    painter: _ScheduledCalendarIconPainter(),
                  ),
                ),
          onTap: () => _openPage(
            context,
            UpcomingOverdueTransactions(overdueTransactions: null),
          ),
        ),
    ];

    return ColoredBox(
      color: bgColor,
      child: Stack(
        children: [
          if (pro != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ProAmbientHeaderBackdrop(
                height: 200,
                artworkOpacity: pro.isDark ? 0.24 : 0.18,
                artwork: ProAssets.image(
                  ProAssets.of(context).headerDiscs,
                  fit: BoxFit.cover,
                  alignment: Alignment.topRight,
                  cacheWidth: 720,
                ),
              ),
            ),
          SingleChildScrollView(
          controller: scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 10,
            16,
            hasSideNavigation ? 36 : 112,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: hasSideNavigation ? NavTokens.listMaxWidth : 640,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top-right "? Trợ giúp" pill
                  Align(
                    alignment: Alignment.centerRight,
                    child: _HelpPillButton(
                      label: isVi ? 'Trợ giúp' : 'Help',
                      isDark: isDark,
                      onTap: () {
                        HapticService.instance.play(Haptic.tap);
                        openUrl(
                            "https://github.com/SANGDITOIVE/EZWallet#readme");
                      },
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Header: Piggy bank badge + "Tiện ích mở rộng"
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      pro != null
                          ? ShaderMask(
                              shaderCallback: (Rect bounds) =>
                                  const RadialGradient(
                                center: Alignment.center,
                                radius: 0.54,
                                colors: <Color>[
                                  Colors.white,
                                  Colors.white,
                                  Colors.transparent,
                                ],
                                stops: <double>[0.0, 0.72, 1.0],
                              ).createShader(bounds),
                              blendMode: BlendMode.dstIn,
                              child: ProAssets.image(
                                ProAssets.of(context).badgeEz,
                                width: 48,
                                height: 48,
                                cacheWidth: 192,
                              ),
                            )
                          : Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1C2738)
                                    : const Color(0xFFEAF1FB),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF2B3A52)
                                      : const Color(0xFFD9E6FA),
                                  width: 1,
                                ),
                              ),
                              child: const Center(
                                child: SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: CustomPaint(
                                    painter: _PiggyBankPainter(),
                                  ),
                                ),
                              ),
                            ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isVi ? 'Tiện ích mở rộng' : 'Extended Utilities',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: headingBlue,
                                letterSpacing: -0.4,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isVi
                                  ? 'Khám phá các tính năng của EZwallet'
                                  : 'Explore EZwallet features',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                                color: subtitleColor,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Hero Banner Card: "Tổng quan chi tiêu" (hidden if pinned on menu bar)
                  if (showAllSpending) ...[
                    _SpendingSummaryHeroCard(
                      title: isVi ? 'Tổng quan chi tiêu' : 'Spending Overview',
                      subtitle: isVi
                          ? 'Thống kê chi tiêu toàn diện tại một nơi'
                          : 'Comprehensive spending stats in one place',
                      ctaLabel: isVi ? 'Xem thống kê' : 'View stats',
                      isDark: isDark,
                      onTap: () => _openPage(
                        context,
                        WalletDetailsPage(wallet: null),
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Unpinned main tabs (Home / Transactions) if user removed them from menu bar
                  if (unpinnedMainCards.isNotEmpty) ...[
                    _SectionHeading(
                      text: isVi ? 'TRANG CHÍNH' : 'MAIN TABS',
                      color: sectionLabelColor,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (int i = 0; i < unpinnedMainCards.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(child: unpinnedMainCards[i]),
                        ],
                      ],
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Section 1: QUẢN LÝ TÀI CHÍNH
                  _SectionHeading(
                    text: isVi ? 'QUẢN LÝ TÀI CHÍNH' : 'FINANCIAL MANAGEMENT',
                    color: sectionLabelColor,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (int i = 0; i < financeCards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: financeCards[i]),
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Section 2: KẾ HOẠCH & MỤC TIÊU (dynamically hides tabs on menu bar)
                  if (planCards.isNotEmpty) ...[
                    _SectionHeading(
                      text: isVi ? 'KẾ HOẠCH & MỤC TIÊU' : 'PLANS & GOALS',
                      color: sectionLabelColor,
                    ),
                    const SizedBox(height: 10),
                    for (int row = 0; row < planCards.length; row += 2) ...[
                      if (row > 0) const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: planCards[row]),
                          if (row + 1 < planCards.length) ...[
                            const SizedBox(width: 10),
                            Expanded(child: planCards[row + 1]),
                          ],
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                  ],

                  // Section 2.5: CÔNG CỤ / TOOLS (Bill Splitter)
                  _SectionHeading(
                    text: isVi ? 'CÔNG CỤ' : 'TOOLS',
                    color: sectionLabelColor,
                  ),
                  const SizedBox(height: 10),
                  _SettingsSystemCard(
                    title: isVi ? 'Chia hóa đơn' : 'Bill Splitter',
                    chips: isVi
                        ? const ['Chia nhóm', 'Tính nhanh', 'Tự động chia đều']
                        : const ['Group split', 'Quick math', 'Auto split'],
                    isDark: isDark,
                    textColor: cardTitleColor,
                    leadingIcon: pro != null
                        ? _Pro3DIconTile(
                            icon: Icons.receipt_long_rounded,
                            pro: pro,
                            size: 38,
                          )
                        : Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF2E2214)
                                  : const Color(0xFFFFF3E0),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF5A3F1E)
                                    : const Color(0xFFFFD8A8),
                              ),
                            ),
                            child: Icon(
                              Icons.receipt_long_rounded,
                              size: 20,
                              color: isDark
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFD97706),
                            ),
                          ),
                    onTap: () => _openPage(
                      context,
                      const BillSplitter(),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Section 3: CÀI ĐẶT & HỆ THỐNG
                  _SectionHeading(
                    text: isVi ? 'CÀI ĐẶT & HỆ THỐNG' : 'SETTINGS & SYSTEM',
                    color: sectionLabelColor,
                  ),
                  const SizedBox(height: 10),
                  _SettingsSystemCard(
                    title: isVi
                        ? 'Cài đặt & Tùy chỉnh'
                        : 'Settings & Customization',
                    chips: isVi
                        ? const ['Giao diện', 'Ngôn ngữ', 'Xuất file CSV']
                        : const ['Appearance', 'Language', 'Export CSV'],
                    isDark: isDark,
                    textColor: cardTitleColor,
                    onTap: () => _openPage(
                      context,
                      SettingsPageFramework(
                        key: settingsPageFrameworkStateKey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsSystemCard(
                    title: WidgetLocalization.text(
                      isVi ? 'vi' : 'en',
                      'w_gallery_title',
                    ),
                    chips: isVi
                        ? const ['14 mẫu', '4 chủ đề', 'Đồng bộ trực tiếp']
                        : const ['14 styles', '4 themes', 'Live sync'],
                    isDark: isDark,
                    textColor: cardTitleColor,
                    leadingIcon: pro != null
                        ? _Pro3DIconTile(
                            icon: Icons.widgets_rounded,
                            pro: pro,
                            size: 38,
                          )
                        : Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF17243A)
                                  : const Color(0xFFE3EFFD),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF284166)
                                    : const Color(0xFFB5D2FA),
                              ),
                            ),
                            child: Icon(
                              Icons.widgets_rounded,
                              size: 20,
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF0075DE),
                            ),
                          ),
                    onTap: () => _openPage(
                      context,
                      const WidgetsGalleryPage(),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Section 4: HỖ TRỢ & THÔNG TIN
                  _SectionHeading(
                    text: isVi ? 'HỖ TRỢ & THÔNG TIN' : 'SUPPORT & INFO',
                    color: sectionLabelColor,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 10,
                        child: _SupportActionCard(
                          label: isVi ? 'Thông báo' : 'Alerts',
                          isDark: isDark,
                          textColor: cardTitleColor,
                          icon: pro != null
                              ? _Pro3DIconTile(
                                  icon: Icons.notifications_rounded,
                                  pro: pro,
                                  size: 24,
                                )
                              : const SizedBox(
                                  width: 19,
                                  height: 19,
                                  child: CustomPaint(
                                    painter: _NotificationBellIconPainter(),
                                  ),
                                ),
                          onTap: () => _openPage(context, NotificationsPage()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 10,
                        child: _SupportActionCard(
                          label: isVi ? 'Về EZwallet' : 'About',
                          isDark: isDark,
                          textColor: cardTitleColor,
                          icon: Icon(
                            Icons.info_outline_rounded,
                            size: 19,
                            color: isDark
                                ? const Color(0xFFCBD5E1)
                                : const Color(0xFF4B5563),
                          ),
                          onTap: () => _openPage(context, AboutPage()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 13,
                        child: _SupportActionCard(
                          label: isVi ? 'Góp ý & Phản hồi' : 'Feedback',
                          isDark: isDark,
                          textColor: cardTitleColor,
                          icon: Icon(
                            Icons.rate_review_outlined,
                            size: 18,
                            color: isDark
                                ? const Color(0xFFCBD5E1)
                                : const Color(0xFF4B5563),
                          ),
                          onTap: () {
                            HapticService.instance.play(Haptic.tap);
                            openBottomSheet(
                              context,
                              RatingPopup(),
                              fullSnap: true,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  if (hasSideNavigation) ...[
                    const SizedBox(height: 22),
                    // D3 (TABLET ONLY): Keep former sidebar shortcuts reachable; phone untouched.
                    _SectionHeading(
                      text: isVi ? 'TỰ ĐỘNG & DỮ LIỆU' : 'AUTOMATION & DATA',
                      color: sectionLabelColor,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _PlanTileCard(
                            label: isVi ? 'Tự động & Đồng bộ' : 'Automation & Sync',
                            bgColor: tokens.surface,
                            borderColor: tokens.divider,
                            textColor: cardTitleColor,
                            icon: Icon(
                              Icons.sync_rounded,
                              size: 22,
                              color: tokens.accent,
                            ),
                            onTap: () => _openPage(
                              context,
                              const EZwalletAutoSyncPage(showBackButton: true),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _PlanTileCard(
                            label: isVi ? 'Sửa ngân sách' : 'Edit Budgets',
                            bgColor: tokens.surface,
                            borderColor: tokens.divider,
                            textColor: cardTitleColor,
                            icon: Icon(
                              Icons.edit_note_rounded,
                              size: 22,
                              color: tokens.accent,
                            ),
                            onTap: () => _openPage(
                              context,
                              EditBudgetPage(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _PlanTileCard(
                            label: isVi ? 'Sửa mục tiêu' : 'Edit Goals',
                            bgColor: tokens.surface,
                            borderColor: tokens.divider,
                            textColor: cardTitleColor,
                            icon: Icon(
                              Icons.flag_outlined,
                              size: 22,
                              color: tokens.accent,
                            ),
                            onTap: () => _openPage(
                              context,
                              EditObjectivesPage(
                                objectiveType: ObjectiveType.goal,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
          const StatusBarProgressiveBlur(),
        ],
      ),
    );
  }
}

class _HelpPillButton extends StatelessWidget {
  final String label;
  final bool isDark;
  final VoidCallback onTap;

  const _HelpPillButton({
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final bg = pro != null
        ? pro.surfaceHigh
        : (isDark ? const Color(0xFF1A2840) : const Color(0xFFE8F1FF));
    final border = pro != null
        ? pro.borderSubtle
        : (isDark ? const Color(0xFF2B4166) : const Color(0xFFD5E5FF));
    final fg = pro != null
        ? pro.textPrimary
        : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1862D6));

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.help_outline_rounded, size: 17, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String text;
  final Color color;

  const _SectionHeading({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: color,
        ),
      ),
    );
  }
}

class _SpendingSummaryHeroCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String ctaLabel;
  final bool isDark;
  final VoidCallback onTap;

  const _SpendingSummaryHeroCard({
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final border = pro != null
        ? pro.borderSubtle
        : (isDark ? const Color(0xFF2C3E57) : const Color(0xFFC8D9F2));
    final titleColor = pro != null
        ? pro.textPrimary
        : (isDark ? const Color(0xFFF3F4F6) : const Color(0xFF14213D));
    final subtitleColor = pro != null
        ? pro.textSecondary
        : (isDark ? const Color(0xFFB4C0D3) : const Color(0xFF536278));
    final ctaFg = pro != null
        ? pro.textOnAccent
        : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1862D6));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: pro != null
            ? pro.gradHero
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [
                        Color(0xFF172338),
                        Color(0xFF162833),
                        Color(0xFF152D26),
                      ]
                    : const [
                        Color(0xFFE5EEFF),
                        Color(0xFFEBF5FC),
                        Color(0xFFE2F8EC),
                      ],
              ),
        border: Border.all(color: border, width: 1),
        boxShadow: pro != null
            ? [
                pro.shadowAmbient,
                pro.shadowKey,
                if (pro.isDark)
                  BoxShadow(
                    color: pro.accentGlow,
                    blurRadius: 18,
                    spreadRadius: -6,
                  ),
              ]
            : [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withOpacity(0.28)
                      : const Color(0x141862D6),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: subtitleColor,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          gradient: pro?.gradButton,
                          color: pro != null
                              ? null
                              : (isDark
                                  ? const Color(0xFF1D2B42)
                                  : Colors.white.withOpacity(0.92)),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: pro != null
                                ? Colors.transparent
                                : (isDark
                                    ? const Color(0xFF3A5C8F)
                                    : const Color(0xFFA7C6F7)),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              ctaLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: ctaFg,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: ctaFg,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                pro != null
                    ? ProAssets.image(
                        ProAssets.of(context).bannerOverview,
                        width: 118,
                        height: 88,
                        cacheWidth: 512,
                        borderRadius: BorderRadius.circular(14),
                      )
                    : const SizedBox(
                        width: 108,
                        height: 84,
                        child: CustomPaint(
                            painter: _HeroStatsIllustrationPainter()),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FinanceSquareCard extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final Widget icon;
  final VoidCallback onTap;

  const _FinanceSquareCard({
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final Widget inner = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 15),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: pro?.textPrimary ?? textColor,
                    letterSpacing: -0.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (pro != null) {
      return ProElevatedSurface(
        borderRadius: BorderRadius.circular(16),
        child: inner,
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: inner,
    );
  }
}

class _PlanTileCard extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final Widget icon;
  final VoidCallback onTap;

  const _PlanTileCard({
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final Widget inner = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: pro?.textPrimary ?? textColor,
                      letterSpacing: -0.15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (pro != null) {
      return ProElevatedSurface(
        borderRadius: BorderRadius.circular(14),
        child: inner,
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: inner,
    );
  }
}

class _SettingsSystemCard extends StatelessWidget {
  final String title;
  final List<String> chips;
  final bool isDark;
  final Color textColor;
  final VoidCallback onTap;
  final Widget? leadingIcon;

  const _SettingsSystemCard({
    required this.title,
    required this.chips,
    required this.isDark,
    required this.textColor,
    required this.onTap,
    this.leadingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final cardBg = pro != null
        ? pro.surface
        : (isDark ? const Color(0xFF191F28) : const Color(0xFFF1F5FA));
    final borderColor = pro != null
        ? pro.borderSubtle
        : (isDark ? const Color(0xFF2B3442) : const Color(0xFFD9E1ED));
    final chipBg = pro != null
        ? pro.bgElevated
        : (isDark ? const Color(0xFF232B38) : Colors.white);
    final chipBorder = pro != null
        ? pro.borderSubtle
        : (isDark ? const Color(0xFF333F52) : const Color(0xFFDCE3EE));
    final chipText = pro != null
        ? pro.textSecondary
        : (isDark ? const Color(0xFFB5C0D0) : const Color(0xFF5A6577));

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(
              children: [
                leadingIcon ??
                    (pro != null
                        ? _Pro3DIconTile(
                            icon: Icons.tune_rounded,
                            pro: pro,
                            size: 38,
                          )
                        : const SizedBox(
                            width: 36,
                            height: 36,
                            child: CustomPaint(painter: _GearIconPainter()),
                          )),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 7),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = 0; i < chips.length; i++) ...[
                              if (i > 0) const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8.5, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: chipBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: chipBorder, width: 1),
                                ),
                                child: Text(
                                  chips[i],
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: chipText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: isDark
                      ? const Color(0xFF7B8798)
                      : const Color(0xFF8C97A8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SupportActionCard extends StatelessWidget {
  final String label;
  final bool isDark;
  final Color textColor;
  final Widget icon;
  final VoidCallback onTap;

  const _SupportActionCard({
    required this.label,
    required this.isDark,
    required this.textColor,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final bg = pro != null
        ? pro.surface
        : (isDark ? const Color(0xFF191F28) : Colors.white);
    final border = pro != null
        ? pro.borderSubtle
        : (isDark ? const Color(0xFF2B3442) : const Color(0xFFDCE3EE));

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor,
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

// =============================================================================
// Custom Flat-Outlined Vector Illustrations & Icons (matching Image 1)
// =============================================================================

const Color _kStrokeNavy = Color(0xFF253858);

Paint _strokePaint([double width = 1.6, Color color = _kStrokeNavy]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fillPaint(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.fill;

class _Pro3DIconTile extends StatelessWidget {
  const _Pro3DIconTile({
    required this.icon,
    required this.pro,
    this.size = 36,
    this.highlightLime = false,
  });

  final IconData icon;
  final ProTokens pro;
  final double size;
  final bool highlightLime;

  @override
  Widget build(BuildContext context) {
    final double radius = size * 0.30;
    final Color iconColor = highlightLime ? pro.brandLimeText : pro.textPrimary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pro.isDark
              ? (highlightLime
                  ? const <Color>[Color(0xFF232A18), Color(0xFF141517)]
                  : const <Color>[Color(0xFF27272E), Color(0xFF141418)])
              : (highlightLime
                  ? const <Color>[Color(0xFFF3FBE0), Color(0xFFE7F2D0)]
                  : const <Color>[Color(0xFFFFFFFF), Color(0xFFEDEEF3)]),
        ),
        border: Border.all(
          color: highlightLime
              ? (pro.isDark
                  ? pro.brandLime.withOpacity(0.35)
                  : pro.brandLimeText.withOpacity(0.24))
              : pro.borderStrong,
          width: 0.9,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(pro.isDark ? 0.35 : 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          size: size * 0.52,
          color: iconColor,
        ),
      ),
    );
  }
}

class _PiggyBankPainter extends CustomPainter {
  const _PiggyBankPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Gold coin on top
    final coinCenter = Offset(w * 0.50, h * 0.22);
    canvas.drawCircle(coinCenter, w * 0.14, _fillPaint(const Color(0xFFF6C445)));
    canvas.drawCircle(coinCenter, w * 0.14, _strokePaint(1.3));

    // Ears
    final leftEar = Path()
      ..moveTo(w * 0.26, h * 0.36)
      ..lineTo(w * 0.17, h * 0.23)
      ..lineTo(w * 0.36, h * 0.29)
      ..close();
    final rightEar = Path()
      ..moveTo(w * 0.74, h * 0.36)
      ..lineTo(w * 0.83, h * 0.23)
      ..lineTo(w * 0.64, h * 0.29)
      ..close();
    canvas.drawPath(leftEar, _fillPaint(const Color(0xFFF4A5B8)));
    canvas.drawPath(leftEar, _strokePaint(1.3));
    canvas.drawPath(rightEar, _fillPaint(const Color(0xFFF4A5B8)));
    canvas.drawPath(rightEar, _strokePaint(1.3));

    // Legs
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.26, h * 0.78, w * 0.14, h * 0.14),
          const Radius.circular(3)),
      _fillPaint(const Color(0xFFF4A5B8)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.26, h * 0.78, w * 0.14, h * 0.14),
          const Radius.circular(3)),
      _strokePaint(1.3),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.60, h * 0.78, w * 0.14, h * 0.14),
          const Radius.circular(3)),
      _fillPaint(const Color(0xFFF4A5B8)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.60, h * 0.78, w * 0.14, h * 0.14),
          const Radius.circular(3)),
      _strokePaint(1.3),
    );

    // Body / head
    final bodyRect = Rect.fromLTWH(w * 0.16, h * 0.28, w * 0.68, h * 0.56);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(w * 0.26)),
      _fillPaint(const Color(0xFFF9B8C8)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(w * 0.26)),
      _strokePaint(1.4),
    );

    // Coin slot
    canvas.drawLine(
      Offset(w * 0.42, h * 0.34),
      Offset(w * 0.58, h * 0.34),
      _strokePaint(1.4),
    );

    // Eyes
    canvas.drawCircle(Offset(w * 0.35, h * 0.50), 1.6, _fillPaint(_kStrokeNavy));
    canvas.drawCircle(Offset(w * 0.65, h * 0.50), 1.6, _fillPaint(_kStrokeNavy));

    // Snout
    final snoutRect = Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.60), width: w * 0.26, height: h * 0.17);
    canvas.drawOval(snoutRect, _fillPaint(const Color(0xFFF48FA8)));
    canvas.drawOval(snoutRect, _strokePaint(1.2));
    canvas.drawCircle(Offset(w * 0.45, h * 0.60), 1.1, _fillPaint(_kStrokeNavy));
    canvas.drawCircle(Offset(w * 0.55, h * 0.60), 1.1, _fillPaint(_kStrokeNavy));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeroStatsIllustrationPainter extends CustomPainter {
  const _HeroStatsIllustrationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final baseY = h * 0.90;

    // Trend line top-left
    final p1 = Offset(w * 0.12, h * 0.42);
    final p2 = Offset(w * 0.30, h * 0.24);
    canvas.drawLine(p1, p2, _strokePaint(1.5));
    canvas.drawCircle(p1, 3.2, _fillPaint(const Color(0xFF7CB7F9)));
    canvas.drawCircle(p1, 3.2, _strokePaint(1.4));
    canvas.drawCircle(p2, 3.2, _fillPaint(const Color(0xFF7CB7F9)));
    canvas.drawCircle(p2, 3.2, _strokePaint(1.4));

    // Pie chart top-center-right
    final pieCenter = Offset(w * 0.57, h * 0.28);
    final pieR = w * 0.19;
    final pieRect = Rect.fromCircle(center: pieCenter, radius: pieR);
    // Green slice
    canvas.drawArc(pieRect, -math.pi * 0.5, math.pi * 0.85, true,
        _fillPaint(const Color(0xFF6DD39C)));
    // Purple slice
    canvas.drawArc(pieRect, math.pi * 0.35, math.pi * 0.9, true,
        _fillPaint(const Color(0xFF9C8CE8)));
    // Popped yellow slice
    final popCenter = pieCenter + const Offset(3, -3);
    final popRect = Rect.fromCircle(center: popCenter, radius: pieR * 0.95);
    canvas.drawArc(popRect, -math.pi * 0.48, math.pi * 0.45, true,
        _fillPaint(const Color(0xFFF6C445)));
    canvas.drawArc(popRect, -math.pi * 0.48, math.pi * 0.45, true,
        _strokePaint(1.4));
    canvas.drawArc(pieRect, -math.pi * 0.5, math.pi * 0.85, true,
        _strokePaint(1.4));
    canvas.drawArc(pieRect, math.pi * 0.35, math.pi * 0.9, true,
        _strokePaint(1.4));

    // 4 Bars
    final bars = [
      (w * 0.08, h * 0.30, const Color(0xFF6DA8F7)),
      (w * 0.23, h * 0.48, const Color(0xFF6DD39C)),
      (w * 0.38, h * 0.34, const Color(0xFFF6C445)),
      (w * 0.53, h * 0.20, const Color(0xFFF29668)),
    ];
    for (final b in bars) {
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(b.$1, baseY - b.$2, w * 0.11, b.$2),
        topLeft: const Radius.circular(3.5),
        topRight: const Radius.circular(3.5),
      );
      canvas.drawRRect(rect, _fillPaint(b.$3));
      canvas.drawRRect(rect, _strokePaint(1.4));
    }

    // Potted coin plant on the right
    final plantX = w * 0.83;
    // Stem
    canvas.drawLine(
      Offset(plantX, baseY - h * 0.17),
      Offset(plantX, baseY - h * 0.35),
      _strokePaint(1.5),
    );
    // Leaves
    final leftLeaf = Path()
      ..moveTo(plantX, baseY - h * 0.22)
      ..quadraticBezierTo(plantX - 11, baseY - h * 0.26, plantX - 9, baseY - h * 0.33)
      ..quadraticBezierTo(plantX - 2, baseY - h * 0.31, plantX, baseY - h * 0.22);
    final rightLeaf = Path()
      ..moveTo(plantX, baseY - h * 0.22)
      ..quadraticBezierTo(plantX + 11, baseY - h * 0.26, plantX + 9, baseY - h * 0.33)
      ..quadraticBezierTo(plantX + 2, baseY - h * 0.31, plantX, baseY - h * 0.22);
    canvas.drawPath(leftLeaf, _fillPaint(const Color(0xFF6DD39C)));
    canvas.drawPath(leftLeaf, _strokePaint(1.2));
    canvas.drawPath(rightLeaf, _fillPaint(const Color(0xFF6DD39C)));
    canvas.drawPath(rightLeaf, _strokePaint(1.2));

    // Coin flower
    final coinC = Offset(plantX, baseY - h * 0.43);
    canvas.drawCircle(coinC, 9.5, _fillPaint(const Color(0xFFF6C445)));
    canvas.drawCircle(coinC, 9.5, _strokePaint(1.4));
    final tp = TextPainter(
      text: const TextSpan(
        text: '\$',
        style: TextStyle(
          color: _kStrokeNavy,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, coinC - Offset(tp.width / 2, tp.height / 2));

    // Pot
    final pot = Path()
      ..moveTo(plantX - 8, baseY - h * 0.17)
      ..lineTo(plantX + 8, baseY - h * 0.17)
      ..lineTo(plantX + 6, baseY)
      ..lineTo(plantX - 6, baseY)
      ..close();
    canvas.drawPath(pot, _fillPaint(const Color(0xFFD98762)));
    canvas.drawPath(pot, _strokePaint(1.4));

    // Baseline
    canvas.drawLine(
      Offset(w * 0.02, baseY),
      Offset(w * 0.96, baseY),
      _strokePaint(1.5),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WalletIconPainter extends CustomPainter {
  const _WalletIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Flap
    final flap = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.10, w * 0.66, h * 0.30),
      const Radius.circular(5),
    );
    canvas.drawRRect(flap, _fillPaint(const Color(0xFF9AC5FC)));
    canvas.drawRRect(flap, _strokePaint(1.6, const Color(0xFF1F4E99)));

    // Main body
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.22, w * 0.80, h * 0.66),
      const Radius.circular(6),
    );
    canvas.drawRRect(body, _fillPaint(const Color(0xFF6DA8F7)));
    canvas.drawRRect(body, _strokePaint(1.6, const Color(0xFF1F4E99)));

    // Clasp
    final clasp = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.64, h * 0.44, w * 0.28, h * 0.22),
      const Radius.circular(4),
    );
    canvas.drawRRect(clasp, _fillPaint(const Color(0xFFAED0FC)));
    canvas.drawRRect(clasp, _strokePaint(1.5, const Color(0xFF1F4E99)));
    canvas.drawCircle(
      Offset(w * 0.74, h * 0.55),
      2.0,
      _fillPaint(const Color(0xFF1F4E99)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PieChartIconPainter extends CustomPainter {
  const _PieChartIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.46, size.height * 0.54);
    final r = size.height * 0.40;
    final rect = Rect.fromCircle(center: c, radius: r);
    const stroke = Color(0xFF8C5B00);

    canvas.drawArc(
      rect,
      0.08,
      math.pi * 1.44,
      true,
      _fillPaint(const Color(0xFFF6C445)),
    );
    canvas.drawArc(
      rect,
      0.08,
      math.pi * 1.44,
      true,
      _strokePaint(1.6, stroke),
    );

    final popC = c + const Offset(3.5, -3.0);
    final popRect = Rect.fromCircle(center: popC, radius: r * 0.92);
    canvas.drawArc(
      popRect,
      -math.pi * 0.48,
      math.pi * 0.46,
      true,
      _fillPaint(const Color(0xFFFCE08B)),
    );
    canvas.drawArc(
      popRect,
      -math.pi * 0.48,
      math.pi * 0.46,
      true,
      _strokePaint(1.6, stroke),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CategoriesIconPainter extends CustomPainter {
  const _CategoriesIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const fill = Color(0xFFAE8CF2);
    const stroke = Color(0xFF533391);

    // Top triangle
    final tri = Path()
      ..moveTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.70, h * 0.44)
      ..lineTo(w * 0.30, h * 0.44)
      ..close();
    canvas.drawPath(tri, _fillPaint(fill));
    canvas.drawPath(tri, _strokePaint(1.6, stroke));

    // Bottom-left square
    final sq = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.54, w * 0.30, h * 0.34),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(sq, _fillPaint(fill));
    canvas.drawRRect(sq, _strokePaint(1.6, stroke));

    // Bottom-right circle
    canvas.drawCircle(
      Offset(w * 0.71, h * 0.71),
      w * 0.16,
      _fillPaint(fill),
    );
    canvas.drawCircle(
      Offset(w * 0.71, h * 0.71),
      w * 0.16,
      _strokePaint(1.6, stroke),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TagIconPainter extends CustomPainter {
  const _TagIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const fill = Color(0xFFEF8369);
    const stroke = Color(0xFF8E3422);

    final tag = Path()
      ..moveTo(w * 0.18, h * 0.18)
      ..lineTo(w * 0.52, h * 0.18)
      ..lineTo(w * 0.88, h * 0.54)
      ..lineTo(w * 0.54, h * 0.88)
      ..lineTo(w * 0.18, h * 0.52)
      ..close();
    canvas.drawPath(tag, _fillPaint(fill));
    canvas.drawPath(tag, _strokePaint(1.6, stroke));

    canvas.drawCircle(
      Offset(w * 0.36, h * 0.36),
      2.6,
      _fillPaint(const Color(0xFFFCE8E2)),
    );
    canvas.drawCircle(
      Offset(w * 0.36, h * 0.36),
      2.6,
      _strokePaint(1.4, stroke),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TargetIconPainter extends CustomPainter {
  const _TargetIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.45, size.height * 0.55);
    final r = size.width * 0.38;
    const stroke = Color(0xFF7A2835);

    canvas.drawCircle(c, r, _fillPaint(const Color(0xFFE87382)));
    canvas.drawCircle(c, r, _strokePaint(1.4, stroke));
    canvas.drawCircle(c, r * 0.65, _fillPaint(Colors.white));
    canvas.drawCircle(c, r * 0.65, _strokePaint(1.3, stroke));
    canvas.drawCircle(c, r * 0.32, _fillPaint(const Color(0xFFE87382)));
    canvas.drawCircle(c, r * 0.32, _strokePaint(1.2, stroke));

    // Arrow
    final tip = c + const Offset(1, -1);
    final tail = Offset(size.width * 0.88, size.height * 0.14);
    canvas.drawLine(tail, tip, _strokePaint(1.6, stroke));
    canvas.drawLine(
        tail, tail + const Offset(-5, 0), _strokePaint(1.4, stroke));
    canvas.drawLine(
        tail, tail + const Offset(0, 5), _strokePaint(1.4, stroke));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LoanCoinIconPainter extends CustomPainter {
  const _LoanCoinIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const stroke = Color(0xFF6B5314);

    // Coin
    final coinC = Offset(w * 0.56, h * 0.32);
    canvas.drawCircle(coinC, w * 0.24, _fillPaint(const Color(0xFFF6C445)));
    canvas.drawCircle(coinC, w * 0.24, _strokePaint(1.4, stroke));
    final tp = TextPainter(
      text: const TextSpan(
        text: '\$',
        style: TextStyle(
          color: stroke,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, coinC - Offset(tp.width / 2, tp.height / 2));

    // Hand
    final hand = Path()
      ..moveTo(w * 0.14, h * 0.66)
      ..lineTo(w * 0.44, h * 0.66)
      ..lineTo(w * 0.78, h * 0.58)
      ..lineTo(w * 0.88, h * 0.66)
      ..lineTo(w * 0.54, h * 0.84)
      ..lineTo(w * 0.14, h * 0.84)
      ..close();
    canvas.drawPath(hand, _fillPaint(const Color(0xFF94A3B8)));
    canvas.drawPath(hand, _strokePaint(1.4, _kStrokeNavy));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SubscriptionCalendarIconPainter extends CustomPainter {
  const _SubscriptionCalendarIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const stroke = Color(0xFF235A60);

    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, h * 0.18, w * 0.70, h * 0.66),
      const Radius.circular(4),
    );
    canvas.drawRRect(body, _fillPaint(const Color(0xFFE6F9F9)));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.10, h * 0.18, w * 0.70, h * 0.22),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      _fillPaint(const Color(0xFF7FD1D4)),
    );
    canvas.drawRRect(body, _strokePaint(1.4, stroke));
    canvas.drawLine(Offset(w * 0.28, h * 0.10), Offset(w * 0.28, h * 0.24),
        _strokePaint(1.5, stroke));
    canvas.drawLine(Offset(w * 0.62, h * 0.10), Offset(w * 0.62, h * 0.24),
        _strokePaint(1.5, stroke));

    // Refresh badge bottom-right
    final c = Offset(w * 0.74, h * 0.74);
    canvas.drawCircle(c, w * 0.20, _fillPaint(const Color(0xFF9DE3E6)));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: w * 0.16),
      -math.pi * 0.7,
      math.pi * 1.4,
      false,
      _strokePaint(1.4, stroke),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ScheduledCalendarIconPainter extends CustomPainter {
  const _ScheduledCalendarIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const stroke = Color(0xFF235D3A);

    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, h * 0.18, w * 0.70, h * 0.66),
      const Radius.circular(4),
    );
    canvas.drawRRect(body, _fillPaint(const Color(0xFFEAFBF0)));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.10, h * 0.18, w * 0.70, h * 0.22),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      _fillPaint(const Color(0xFF83D9A0)),
    );
    canvas.drawRRect(body, _strokePaint(1.4, stroke));
    canvas.drawLine(Offset(w * 0.28, h * 0.10), Offset(w * 0.28, h * 0.24),
        _strokePaint(1.5, stroke));
    canvas.drawLine(Offset(w * 0.62, h * 0.10), Offset(w * 0.62, h * 0.24),
        _strokePaint(1.5, stroke));

    // Clock badge bottom-right
    final c = Offset(w * 0.74, h * 0.74);
    canvas.drawCircle(c, w * 0.20, _fillPaint(const Color(0xFFA7E8BC)));
    canvas.drawCircle(c, w * 0.20, _strokePaint(1.4, stroke));
    canvas.drawLine(c, c + const Offset(0, -3.5), _strokePaint(1.3, stroke));
    canvas.drawLine(c, c + const Offset(2.8, 1.2), _strokePaint(1.3, stroke));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GearIconPainter extends CustomPainter {
  const _GearIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final outerR = size.width * 0.44;
    final innerR = size.width * 0.34;
    const teeth = 8;
    final path = Path();

    for (int i = 0; i < teeth * 2; i++) {
      final angle = (i * math.pi) / teeth;
      final r = i.isEven ? outerR : innerR;
      final pt = Offset(c.dx + r * math.cos(angle), c.dy + r * math.sin(angle));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    canvas.drawPath(path, _fillPaint(const Color(0xFFC5D0E0)));
    canvas.drawPath(path, _strokePaint(1.5, const Color(0xFF475569)));

    canvas.drawCircle(c, size.width * 0.16, _fillPaint(const Color(0xFFF1F5FA)));
    canvas.drawCircle(
        c, size.width * 0.16, _strokePaint(1.5, const Color(0xFF475569)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NotificationBellIconPainter extends CustomPainter {
  const _NotificationBellIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const stroke = Color(0xFF4B5563);

    final bell = Path()
      ..moveTo(w * 0.22, h * 0.72)
      ..lineTo(w * 0.78, h * 0.72)
      ..quadraticBezierTo(w * 0.72, h * 0.62, w * 0.72, h * 0.44)
      ..arcToPoint(
        Offset(w * 0.28, h * 0.44),
        radius: Radius.circular(w * 0.22),
        clockwise: false,
      )
      ..quadraticBezierTo(w * 0.28, h * 0.62, w * 0.22, h * 0.72)
      ..close();

    canvas.drawPath(bell, _strokePaint(1.5, stroke));
    canvas.drawArc(
      Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.74), width: w * 0.24, height: h * 0.20),
      0,
      math.pi,
      false,
      _strokePaint(1.5, stroke),
    );
    // Red notification dot
    canvas.drawCircle(
      Offset(w * 0.76, h * 0.24),
      w * 0.15,
      _fillPaint(const Color(0xFFEF4444)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
