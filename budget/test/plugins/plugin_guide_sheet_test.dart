import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/widgets/plugin_guide_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final spec in const [
    (id: 'fina-map', name: 'FinaMap — Bản đồ Chi tiêu'),
    (id: 'ai-copilot', name: 'AI Copilot — Trợ lý Tài chính'),
  ]) {
    testWidgets('showPluginUsageGuideSheet renders full guide for ${spec.id}',
        (tester) async {
      final meta = PluginCatalogMeta.forId(spec.id);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showPluginUsageGuideSheet(
                    ctx,
                    pluginId: spec.id,
                    pluginName: spec.name,
                  ),
                  child: const Text('Open Guide'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Guide'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text(spec.name), findsOneWidget);
      expect(find.text('Hướng dẫn sử dụng'), findsOneWidget);
      expect(find.text('Cách sử dụng'), findsOneWidget);
      expect(find.text(meta.guide!.intro), findsOneWidget);
      for (int i = 0; i < meta.guide!.steps.length; i++) {
        expect(find.text('${i + 1}'), findsOneWidget);
        expect(find.text(meta.guide!.steps[i]), findsOneWidget);
      }
      expect(find.text('Thay đổi trong ứng dụng'), findsOneWidget);
      for (final line in meta.whatChanges) {
        expect(find.text(line), findsOneWidget);
      }
      expect(find.text(meta.usageNote!), findsOneWidget);

      await tester.ensureVisible(find.text('Đã hiểu'));
      await tester.pump();
      await tester.tap(find.text('Đã hiểu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Cách sử dụng'), findsNothing);
    });
  }
}
