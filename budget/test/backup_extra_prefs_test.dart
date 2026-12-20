import 'package:budget/struct/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('exportExtraSharedPreferences round-trips all types and excludes device/model keys', () async {
    SharedPreferences.setMockInitialValues({
      'userSettings': '{"theme":"pro"}',
      'clientID': 'device-123',
      'dateOfLastSyncedWithClient': '{"a":1}',
      'voice_model_zipformer_path': '/data/voice/zipformer.onnx',
      'sherpa_vad_downloaded': true,
      'voice_learned_brands_v1': '[{"k":"gho et 25","n":"GS25","h":3,"t":1000}]',
      'voice_default_language': 'vi',
      'voice_offline_auto_approve': true,
      'billSplitterMultiplierAmount': 1.1,
      'exportCSVWalletList': ['w1', 'w2'],
      'someCounter': 42,
    });

    final sourcePrefs = await SharedPreferences.getInstance();
    final exported = exportExtraSharedPreferences(sourcePrefs);

    expect(exported.containsKey('userSettings'), isFalse);
    expect(exported.containsKey('clientID'), isFalse);
    expect(exported.containsKey('dateOfLastSyncedWithClient'), isFalse);
    expect(exported.containsKey('voice_model_zipformer_path'), isFalse);
    expect(exported.containsKey('sherpa_vad_downloaded'), isFalse);

    expect(exported.containsKey('voice_learned_brands_v1'), isTrue);
    expect(exported.containsKey('voice_default_language'), isTrue);
    expect(exported.containsKey('voice_offline_auto_approve'), isTrue);
    expect(exported.containsKey('billSplitterMultiplierAmount'), isTrue);
    expect(exported.containsKey('exportCSVWalletList'), isTrue);
    expect(exported.containsKey('someCounter'), isTrue);

    // Restore into a fresh SharedPreferences instance (simulating a new device)
    SharedPreferences.setMockInitialValues({
      'clientID': 'new-device-999',
    });
    final targetPrefs = await SharedPreferences.getInstance();
    final count = await restoreExtraSharedPreferences(targetPrefs, exported);

    expect(count, 6);
    expect(targetPrefs.getString('clientID'), 'new-device-999');
    expect(
      targetPrefs.getString('voice_learned_brands_v1'),
      '[{"k":"gho et 25","n":"GS25","h":3,"t":1000}]',
    );
    expect(targetPrefs.getString('voice_default_language'), 'vi');
    expect(targetPrefs.getBool('voice_offline_auto_approve'), isTrue);
    expect(targetPrefs.getDouble('billSplitterMultiplierAmount'), 1.1);
    expect(targetPrefs.getStringList('exportCSVWalletList'), ['w1', 'w2']);
    expect(targetPrefs.getInt('someCounter'), 42);
  });
}
