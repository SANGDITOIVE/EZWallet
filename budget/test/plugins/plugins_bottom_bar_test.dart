import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/plugins/widgets/plugins_bottom_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAssetLoader extends AssetLoader {
  const _TestAssetLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    if (locale.languageCode == 'vi') {
      return {
        'plugins.installed': 'Đã cài',
        'plugins.explore': 'Khám phá',
        'plugins.status': 'Trạng thái',
        'plugins.select_all': 'Chọn hết',
        'plugins.deselect_all': 'Bỏ chọn',
        'plugins.delete': 'Xóa',
        'plugins.update': 'Cập nhật',
        'plugins.download': 'Tải',
        'plugins.cancel': 'Hủy',
      };
    }
    return {
      'plugins.installed': 'Installed',
      'plugins.explore': 'Explore',
      'plugins.status': 'Status',
      'plugins.select_all': 'All',
      'plugins.deselect_all': 'None',
      'plugins.delete': 'Delete',
      'plugins.update': 'Update',
      'plugins.download': 'Install',
      'plugins.cancel': 'Cancel',
    };
  }
}

Widget _wrap(Widget child, {Brightness brightness = Brightness.dark, Locale locale = const Locale('vi')}) {
  return EasyLocalization(
    supportedLocales: const [Locale('en'), Locale('vi')],
    path: 'unused',
    startLocale: locale,
    fallbackLocale: const Locale('en'),
    assetLoader: const _TestAssetLoader(),
    child: Builder(
      builder: (context) => MaterialApp(
        locale: context.locale,
        supportedLocales: context.supportedLocales,
        localizationsDelegates: context.localizationDelegates,
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: child,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('PluginsBottomBar renders 3 tabs with center compass icon and fires callbacks', (tester) async {
    int? tappedTab;
    await tester.pumpWidget(
      _wrap(
        PluginsBottomBar(
          activeTab: 0,
          installedCount: 3,
          onTabChanged: (t) => tappedTab = t,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(EzLucide.compass), findsOneWidget);
    expect(find.text('Đã cài (3)'), findsOneWidget);
    expect(find.text('Trạng thái'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plugins_tab_explore')));
    await tester.pumpAndSettle();
    expect(tappedTab, 1);

    await tester.tap(find.byKey(const ValueKey('plugins_tab_status')));
    await tester.pumpAndSettle();
    expect(tappedTab, 2);
  });

  testWidgets('PluginsBatchActionBar switches actions for Installed vs Explore', (tester) async {
    bool deleteCalled = false;
    bool updateCalled = false;
    bool installCalled = false;
    bool cancelCalled = false;

    await tester.pumpWidget(
      _wrap(
        PluginsBatchActionBar(
          activeTab: 0,
          selectedCount: 2,
          allSelected: false,
          hasEligibleItems: true,
          updatableSelectedCount: 1,
          busy: false,
          onToggleSelectAll: () {},
          onCancel: () => cancelCalled = true,
          onDeleteSelected: () => deleteCalled = true,
          onUpdateSelected: () => updateCalled = true,
        ),
        brightness: Brightness.light,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Delete (2)'), findsOneWidget);
    expect(find.text('Update (1)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plugins_batch_delete')));
    expect(deleteCalled, isTrue);
    await tester.tap(find.byKey(const ValueKey('plugins_batch_update')));
    expect(updateCalled, isTrue);
    await tester.tap(find.byKey(const ValueKey('plugins_batch_cancel')));
    expect(cancelCalled, isTrue);
  });

  testWidgets('PluginsBatchActionBar renders Explore install action in Vietnamese dark mode', (tester) async {
    bool installCalled = false;

    await tester.pumpWidget(
      _wrap(
        PluginsBatchActionBar(
          activeTab: 1,
          selectedCount: 3,
          allSelected: true,
          hasEligibleItems: true,
          updatableSelectedCount: 0,
          busy: false,
          onToggleSelectAll: () {},
          onCancel: () {},
          onInstallSelected: () => installCalled = true,
        ),
        brightness: Brightness.dark,
        locale: const Locale('vi'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tải (3)'), findsOneWidget);
    expect(find.text('Bỏ chọn'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plugins_batch_install')));
    expect(installCalled, isTrue);
  });
}
