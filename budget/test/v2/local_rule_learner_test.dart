import 'dart:convert';
import 'dart:io';

import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_data/parsers/bank_rule_engine.dart';
import 'package:budget/v2_data/parsers/local_rule_learner.dart';
import 'package:budget/v2_data/parsers/rules_ota_updater.dart';
import 'package:budget/v2_data/parsers/structural_fingerprint.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    BankRuleEngine.instance.resetToFallback();
    SharedPreferences.setMockInitialValues({});
  });

  group('Step 3 — LocalRuleLearner Self-Healing & OTA Verification', () {
    test('learns from 2 consistent corrections and activates locally', () async {
      final prefs = await SharedPreferences.getInstance();

      const pkg = 'com.newbank.vn';
      const snippet1 = 'TK 1234567890 GD: 75.000 tai Cafe A. SD: 2.000.000';
      const snippet2 = 'TK 1234567890 GD: 120.000 tai Cafe B. SD: 1.880.000';

      final r1 = await LocalRuleLearner.learnFromCorrection(
        prefs: prefs,
        packageName: pkg,
        rawSnippet: snippet1,
        correctedAmountMinor: 75000,
        correctedDirection: 'expense',
      );
      expect(r1, isNotNull);
      expect(r1!.hitCount, 1);
      expect(r1.isActive, isFalse);

      // Should not activate after only 1 hit
      final beforeActivation = LocalRuleLearner.matchFromRules(
        rules: LocalRuleLearner.loadRules(prefs),
        packageName: pkg,
        bodyWithoutBalance:
            BankRuleEngine.instance.stripBalances('TK 1234 GD: 90.000 tai Shop C'),
      );
      expect(beforeActivation, isNull);

      final r2 = await LocalRuleLearner.learnFromCorrection(
        prefs: prefs,
        packageName: pkg,
        rawSnippet: snippet2,
        correctedAmountMinor: 120000,
        correctedDirection: 'expense',
      );
      expect(r2, isNotNull);
      expect(r2!.hitCount, 2);
      expect(r2.isActive, isTrue);

      // Now active locally
      final matched = LocalRuleLearner.matchFromRules(
        rules: LocalRuleLearner.loadRules(prefs),
        packageName: pkg,
        bodyWithoutBalance:
            BankRuleEngine.instance.stripBalances('TK 1234 GD: 90.000 tai Shop C'),
      );
      expect(matched, isNotNull);
      expect(matched!.amountMinor, 90000);
      expect(matched.direction, 'expense');
    });

    test('rejects ambiguous amount matches to prevent false learning', () async {
      final prefs = await SharedPreferences.getInstance();
      final res = await LocalRuleLearner.learnFromCorrection(
        prefs: prefs,
        packageName: 'com.newbank.vn',
        rawSnippet: 'GD: 50.000 phi 50.000 tai Shop X',
        correctedAmountMinor: 50000,
        correctedDirection: 'expense',
      );
      expect(res, isNull);
    });

    test('RulesOtaUpdater rejects tampered JSON when SHA-256 mismatches', () async {
      final prefs = await SharedPreferences.getInstance();
      final validJson = File('assets/rules/vn_bank_rules.json')
          .readAsStringSync()
          .replaceFirst('"rulesVersion": 2026122001', '"rulesVersion": 2026122199');
      final tamperedJson = '$validJson ';
      final validHash = sha256.convert(utf8.encode(validJson)).toString();

      final mockClient = MockClient((req) async {
        if (req.url.path.endsWith('manifest.json')) {
          return http.Response(
            jsonEncode({
              'rulesVersion': 2026122199,
              'rulesUrl': 'http://localhost:8080/vn_bank_rules.json',
              'sha256': validHash,
            }),
            200,
          );
        }
        return http.Response(tamperedJson, 200);
      });

      final applied = await RulesOtaUpdater.checkAndApplyUpdate(
        prefs: prefs,
        manifestUrlOverride: 'http://localhost:8080/manifest.json',
        client: mockClient,
        force: true,
      );
      expect(applied, isFalse);
      expect(BankRuleEngine.instance.activePack.rulesVersion, 2026122001);
    });

    test('SignalUploader makes 0 HTTP requests when user opts out', () async {
      final prefs = await SharedPreferences.getInstance();
      await AutoRuleConsentPrefs.setEnabled(prefs, false);

      int callCount = 0;
      final mockClient = MockClient((req) async {
        callCount++;
        return http.Response('{"ok":true}', 200);
      });

      final payload = StructuralFingerprint.extract(
        packageName: 'com.VCB',
        rawSnippet: 'TK 12345678 -50,000 VND tai Cafe',
        direction: 'expense',
        appBuild: 2459,
        deviceSeed: 'seed',
      )!;

      final sent = await SignalUploader.sendIfEligible(
        prefs: prefs,
        payload: payload,
        endpointUrlOverride: 'http://localhost:8080/v1/signals',
        client: mockClient,
      );
      expect(sent, isFalse);
      expect(callCount, 0);
    });
  });
}
