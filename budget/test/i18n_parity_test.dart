import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('vi.json and en.json have exact key parity, non-empty values, matching placeholders, and cover all static .tr() keys', () {
    final viFile = File('assets/translations/generated/vi.json');
    final enFile = File('assets/translations/generated/en.json');
    expect(viFile.existsSync(), isTrue);
    expect(enFile.existsSync(), isTrue);

    final Map<String, dynamic> vi =
        jsonDecode(viFile.readAsStringSync()) as Map<String, dynamic>;
    final Map<String, dynamic> en =
        jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;

    final onlyInVi = vi.keys.toSet().difference(en.keys.toSet()).toList()..sort();
    final onlyInEn = en.keys.toSet().difference(vi.keys.toSet()).toList()..sort();
    expect(onlyInVi, isEmpty, reason: 'Keys missing from en.json: $onlyInVi');
    expect(onlyInEn, isEmpty, reason: 'Keys missing from vi.json: $onlyInEn');

    final placeholderRe = RegExp(r'\{[a-zA-Z0-9_]+\}');
    final emptyVi = <String>[];
    final emptyEn = <String>[];
    final placeholderMismatches = <String>[];

    for (final key in vi.keys) {
      final vVal = vi[key]?.toString() ?? '';
      final eVal = en[key]?.toString() ?? '';
      if (vVal.trim().isEmpty) emptyVi.add(key);
      if (eVal.trim().isEmpty) emptyEn.add(key);

      final vPh = placeholderRe.allMatches(vVal).map((m) => m.group(0)!).toList()..sort();
      final ePh = placeholderRe.allMatches(eVal).map((m) => m.group(0)!).toList()..sort();
      if (vPh.join(',') != ePh.join(',')) {
        placeholderMismatches.add('$key: vi=$vPh en=$ePh');
      }
    }

    expect(emptyVi, isEmpty, reason: 'Empty VI values: $emptyVi');
    expect(emptyEn, isEmpty, reason: 'Empty EN values: $emptyEn');
    expect(
      placeholderMismatches,
      isEmpty,
      reason: 'Placeholder mismatches: $placeholderMismatches',
    );

    final trRe = RegExp(r'''(['"])([^'"\n\\]{1,120})\1\s*\.tr\s*\(''');
    final missingStatic = <String>{};
    final libDir = Directory('lib');
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      for (final match in trRe.allMatches(content)) {
        final key = match.group(2)!;
        if (key.contains(r'$')) continue; // skip interpolated keys
        if (!vi.containsKey(key) || !en.containsKey(key)) {
          missingStatic.add(key);
        }
      }
    }
    expect(
      missingStatic.toList()..sort(),
      isEmpty,
      reason: 'Static .tr() keys missing from vi.json/en.json: $missingStatic',
    );
  });
}
