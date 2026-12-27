import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Web/non-IO stub so `extended_utilities_page.dart` compiles cleanly on
/// Flutter Web / PWA without pulling in `dart:io`.
class PluginsHubPage extends StatelessWidget {
  const PluginsHubPage({
    super.key,
    this.initialTab = 0,
    this.initialCategory = PluginStoreCategory.all,
  });

  final int initialTab;
  final PluginStoreCategory initialCategory;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('plugins.hub_title_full'.tr())),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Tính năng Plugin hiện chỉ hỗ trợ trên Android.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
