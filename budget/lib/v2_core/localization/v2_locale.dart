import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

/// Safe locale lookup that never throws when a widget is mounted without an
/// [EasyLocalization] ancestor (e.g. isolated widget/golden tests or dialogs).
Locale safeLocaleOf(
  BuildContext context, {
  Locale fallback = const Locale('vi'),
}) {
  return EasyLocalization.of(context)?.locale ?? fallback;
}

/// Returns true when the active locale (or safe fallback) is Vietnamese.
bool isVietnameseLocale(BuildContext context) {
  return safeLocaleOf(context).languageCode == 'vi';
}
