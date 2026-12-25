import 'dart:typed_data';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/v2_core/voice/voice_stt_isolate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Default preferences & currency regression tests', () {
    test('Default preferences enable haptics at light intensity', () async {
      final prefs = await getDefaultPreferences();
      expect(prefs[ProSettingKeys.hapticsEnabled], true);
      expect(prefs[ProSettingKeys.hapticIntensity], 'light');
      expect(prefs[ProSettingKeys.hapticsPromptDismissed], true);
      expect(ProSettingKeys.parseIntensity(null), HapticIntensity.light);
      expect(const HapticSettings().enabled, true);
      expect(const HapticSettings().intensity, HapticIntensity.light);
    });

    test('Default currency is always VND with 0 decimals', () {
      expect(popularCurrencies.first, 'vnd');
      expect(getDevicesDefaultCurrencyCode(), 'vnd');
      final wallet = defaultWallet();
      expect(wallet.currency, 'vnd');
      expect(wallet.decimals, 0);
    });
  });

  group('Voice STT silenced PCM detection', () {
    test('Detects empty and all-zero PCM16 buffers as silenced', () {
      expect(isPcmBufferAllZero(Uint8List(0)), true);
      expect(isPcmBufferAllZero(Uint8List(1)), true);
      expect(isPcmBufferAllZero(Uint8List(64)), true);
    });

    test('Detects non-zero PCM16 buffer as active audio', () {
      final bytes = Uint8List(64);
      final data = ByteData.sublistView(bytes);
      data.setInt16(10, 42, Endian.little);
      expect(isPcmBufferAllZero(bytes), false);
    });
  });
}
