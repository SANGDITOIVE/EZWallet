import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

import '../localization/v2_locale.dart';

/// Safe bilingual lookup for `v2.stocks.*` keys.
/// Uses `easy_localization` (`vi.json` / `en.json`) whenever initialized, and
/// gracefully falls back to inline Vietnamese/English strings in isolated
/// widget tests without an [EasyLocalization] ancestor.
String stockTr(
  BuildContext context,
  String key, {
  required String vi,
  required String en,
}) {
  if (EasyLocalization.of(context) != null) {
    final localized = key.tr();
    if (localized != key && localized.isNotEmpty) {
      return localized;
    }
  }
  return isVietnameseLocale(context) ? vi : en;
}
