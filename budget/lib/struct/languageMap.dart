import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

String globalAppName = "EZwallet";

const Map<String, Locale> supportedLocales = {
  "vi": Locale("vi"),
  "en": Locale("en"),
};

const Map<String, String> supportedLanguageNames = {
  "vi": "Tiếng Việt",
  "en": "English",
};

class InitializeLocalizations extends StatelessWidget {
  const InitializeLocalizations({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return EasyLocalization(
      useOnlyLangCode: true,
      supportedLocales: supportedLocales.values.toList(),
      path: 'assets/translations/generated',
      useFallbackTranslations: true,
      fallbackLocale: const Locale("en"),
      child: child,
    );
  }
}
