import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:intl/date_symbol_data_local.dart';

bool _viTranslationsLoaded = false;

/// Loads `assets/translations/generated/vi.json` into `easy_localization` and
/// initializes `intl` Vietnamese date formatting for isolated unit/widget tests.
Future<void> loadViTranslationsForTest() async {
  if (_viTranslationsLoaded) return;
  await initializeDateFormatting('vi');
  await initializeDateFormatting('en');

  final candidates = <String>[
    'assets/translations/generated/vi.json',
    'budget/assets/translations/generated/vi.json',
  ];
  File? file;
  for (final path in candidates) {
    final f = File(path);
    if (await f.exists()) {
      file = f;
      break;
    }
  }
  if (file == null) {
    throw StateError('Could not locate assets/translations/generated/vi.json');
  }
  final decoded =
      jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  Localization.load(
    const Locale('vi'),
    translations: Translations(decoded),
  );
  _viTranslationsLoaded = true;
}
