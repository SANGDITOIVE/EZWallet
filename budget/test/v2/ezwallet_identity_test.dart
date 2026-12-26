import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EZwallet Identity & Cashew Removal', () {
    test('globalAppName is EZwallet', () {
      final langMap = File('lib/struct/languageMap.dart').readAsStringSync();
      expect(langMap, contains('String globalAppName = "EZwallet";'));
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

    test('iOS bundle ID and display name belong to EZwallet', () {
      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      expect(pbxproj, contains('PRODUCT_BUNDLE_IDENTIFIER = "com.sangditoive.ezwallet";'));
      expect(pbxproj, contains('INFOPLIST_KEY_CFBundleDisplayName = EZwallet;'));
      expect(pbxproj, isNot(contains('com.budget.tracker-app')));
      expect(pbxproj, isNot(contains('INFOPLIST_KEY_CFBundleDisplayName = Cashew;')));
    });

    test("AboutPage credits GINGER's Lab, hides open-source row, and contains no Cashew / James / YuYing", () {
      final aboutSrc = File('lib/pages/aboutPage.dart').readAsStringSync();
      expect(aboutSrc, contains("GINGER's Lab"));
      expect(aboutSrc, contains('GingerLabAuthorCard'));
      expect(aboutSrc, contains('EzWalletPublisherInfo'));
      expect(aboutSrc, isNot(contains('app-is-open-source')));
      expect(aboutSrc.toLowerCase(), isNot(contains('cashew')));
      expect(aboutSrc, isNot(contains('dapperappdeveloper')));
      expect(aboutSrc, isNot(contains('James')));
      expect(aboutSrc, isNot(contains('YuYing')));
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
