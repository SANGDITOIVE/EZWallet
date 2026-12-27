import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EZwallet Identity & Cashew Removal', () {
    test('globalAppName is EZwallet', () {
      final langMap = File('lib/struct/languageMap.dart').readAsStringSync();
      expect(langMap, contains('String globalAppName = "EZwallet";'));
    });

    test('LICENSE belongs to EZwallet / SANGDITOIVE with no Cashew or James Kokoska', () {
      final license = File('../LICENSE').readAsStringSync();
      expect(license, contains('EZwallet'));
      expect(license, contains('SANGDITOIVE'));
      expect(license.toLowerCase(), isNot(contains('cashew')));
      expect(license.toLowerCase(), isNot(contains('james kokoska')));
    });

    test('pubspec.yaml uses pub.dev reorderable_grid_view with no jameskokoska git fork', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('reorderable_grid_view: ^2.2.8'));
      expect(pubspec.toLowerCase(), isNot(contains('jameskokoska')));
      expect(pubspec, isNot(contains('A budget and financial tracking application designed for you')));
    });

    test(
        'Android build.gradle uses com.sangditoive.ezwallet and removes legacy google-services',
        () {
      final gradle = File('android/app/build.gradle').readAsStringSync();
      expect(gradle, contains('namespace "com.sangditoive.ezwallet"'));
      expect(gradle, contains('applicationId "com.sangditoive.ezwallet"'));
      expect(gradle, isNot(contains('com.budget.tracker_app')));
      expect(
          gradle, isNot(contains("apply plugin: 'com.google.gms.google-services'")));
    });

    test('AndroidManifest.xml has no Cashew host or old package name', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, isNot(contains('cashewapp.web.app')));
      expect(manifest, isNot(contains('com.budget.tracker_app')));
      expect(manifest, contains('com.sangditoive.ezwallet.UpdateFileProvider'));
    });

    test('iOS bundle ID, display name, Info.plist, and web configs are free of Cashew IDs', () {
      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      expect(pbxproj, contains('PRODUCT_BUNDLE_IDENTIFIER = "com.sangditoive.ezwallet";'));
      expect(pbxproj, contains('INFOPLIST_KEY_CFBundleDisplayName = EZwallet;'));
      expect(pbxproj, isNot(contains('com.budget.tracker-app')));
      expect(pbxproj, isNot(contains('INFOPLIST_KEY_CFBundleDisplayName = Cashew;')));
      expect(pbxproj, isNot(contains('HCL9V2D3XY')));

      final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(infoPlist, isNot(contains('267621253497')));

      final webIndex = File('web/index.html').readAsStringSync();
      expect(webIndex, isNot(contains('267621253497')));
      expect(webIndex, isNot(contains('budget-app-flutter')));
    });

    test("AboutPage credits GINGER's Lab, removes old graphic credits, and contains no Cashew / James / YuYing", () {
      final aboutSrc = File('lib/pages/aboutPage.dart').readAsStringSync();
      expect(aboutSrc, contains("GINGER's Lab"));
      expect(aboutSrc, contains('GingerLabAuthorCard'));
      expect(aboutSrc, contains('EzWalletPublisherInfo'));
      expect(aboutSrc, contains('Lucide Icons'));
      expect(aboutSrc, isNot(contains('app-is-open-source')));
      expect(aboutSrc, isNot(contains('freepik-credit')));
      expect(aboutSrc, isNot(contains('font-awesome-credit')));
      expect(aboutSrc, isNot(contains('pch-vector-credit')));
      expect(aboutSrc.toLowerCase(), isNot(contains('flaticon')));
      expect(aboutSrc.toLowerCase(), isNot(contains('fontawesome')));
      expect(aboutSrc.toLowerCase(), isNot(contains('pch-vector')));
      expect(aboutSrc.toLowerCase(), isNot(contains('cashew')));
      expect(aboutSrc, isNot(contains('dapperappdeveloper')));
      expect(aboutSrc, isNot(contains('James')));
      expect(aboutSrc, isNot(contains('YuYing')));
    });

    test('importCSV.dart, main.dart, and homePage.dart remove Cashew sheet links and keys', () {
      final importCsv = File('lib/widgets/importCSV.dart').readAsStringSync();
      expect(importCsv, isNot(contains('1Eiib2fiaC8SNdau8T8TBQql')));
      expect(importCsv, isNot(contains('getGoogleSheetTemplate')));

      final mainDart = File('lib/main.dart').readAsStringSync();
      expect(mainDart, contains("ValueKey('EZwalletAppMain')"));
      expect(mainDart, isNot(contains('CashewAppMain')));

      final homeDart = File('lib/pages/homePage/homePage.dart').readAsStringSync();
      expect(homeDart, isNot(contains('enjoying-cashew-question')));
      expect(homeDart, contains('enjoying-ezwallet-question'));
    });

    test('Legacy Cashew images, Firebase files, orphan drawables, and Avenir pack are removed', () {
      const removedPaths = [
        '.firebaserc',
        'firebase.json',
        '../.github/workflows/firebase-hosting-pull-request.yml',
        'assets/images/empty.png',
        'assets/images/empty-filter.png',
        'assets/images/no-search.png',
        'assets/images/no-search-filter.png',
        'assets/images/empty_state_ginger.png',
        'assets/images/no_search_ginger.png',
        'plugin_samples/font_pack_avenir',
        'assets/plugins/art/font-pack-avenir.webp',
        '../plugins/packages/font-pack-avenir-1.0.0.ezplugin',
        'android/app/src/main/res/drawable/piechart.png',
        'android/app/src/main/res/drawable/plus.png',
        'android/app/src/main/res/drawable/plus_button.png',
        'android/app/src/main/res/drawable/transfer.png',
        'android/app/src/main/res/layout/net_worth_widget_layout.xml',
        'android/app/src/main/res/layout/net_worth_plus_widget_layout.xml',
        'android/app/src/main/res/layout/plus_widget_layout.xml',
        'android/app/src/main/res/layout/transfer_widget_layout.xml',
      ];
      for (final rel in removedPaths) {
        expect(
          File(rel).existsSync() || Directory(rel).existsSync(),
          isFalse,
          reason: 'Legacy artifact should be removed: $rel',
        );
      }

      const expectedEmptyWebps = [
        'assets/images/empty_tx_web3_dark.webp',
        'assets/images/empty_tx_web3_light.webp',
        'assets/images/empty_tx_pocket_light.webp',
        'assets/images/empty_tx_pocket_dark.webp',
        'assets/images/empty_search_web3_dark.webp',
        'assets/images/empty_search_web3_light.webp',
        'assets/images/empty_search_pocket_light.webp',
        'assets/images/empty_search_pocket_dark.webp',
      ];
      for (final rel in expectedEmptyWebps) {
        final f = File(rel);
        expect(f.existsSync(), isTrue, reason: 'Missing empty-state WebP: $rel');
        expect(f.lengthSync(), greaterThan(1024), reason: 'Empty-state WebP too small: $rel');
      }
      expect(File('assets/images/ginger_lab_cat.png').existsSync(), isTrue);

      final registry = File('../plugins/registry.json').readAsStringSync();
      expect(registry, isNot(contains('font-pack-avenir')));
    });

    test('README.md introduces EZwallet by SANGDITOIVE with no Cashew branding', () {
      final readme = File('../README.md').readAsStringSync();
      expect(readme, contains('EZwallet'));
      expect(readme, contains('SANGDITOIVE'));
      expect(readme, contains('com.sangditoive.ezwallet'));
      expect(readme.toLowerCase(), isNot(contains('cashew')));
      expect(readme, isNot(contains('jameskokoska')));
      expect(readme, isNot(contains('dapperappdeveloper')));
    });

    test('MethodChannel bridges use com.sangditoive.ezwallet namespace', () {
      final updater =
          File('lib/v2_core/update/in_app_update_service.dart').readAsStringSync();
      final queue =
          File('lib/v2_data/parsers/native_queue_bridge.dart').readAsStringSync();
      final share =
          File('lib/v2_features/receipt_ocr/share_intent_bridge.dart').readAsStringSync();
      final mainActivity =
          File('android/app/src/main/kotlin/com/sangditoive/ezwallet/MainActivity.kt')
              .readAsStringSync();

      expect(updater, contains('com.sangditoive.ezwallet/v2_in_app_update'));
      expect(queue, contains('com.sangditoive.ezwallet/v2_native_queue'));
      expect(share, contains('com.sangditoive.ezwallet/v2_share_intent'));
      expect(mainActivity, contains('package com.sangditoive.ezwallet'));
      expect(mainActivity, contains('com.sangditoive.ezwallet/v2_native_queue'));
      expect(mainActivity, contains('com.sangditoive.ezwallet/v2_share_intent'));
      expect(mainActivity, contains('com.sangditoive.ezwallet/v2_in_app_update'));
    });
  });
}
