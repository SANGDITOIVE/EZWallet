// Path: test/settings_golden_capture_test.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/features/settings/components/health_ring.dart';
import 'package:budget/features/settings/components/live_preview_card.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildShowcase({
  required ProTokens? proTokens,
  required Brightness brightness,
  required ProStyle proStyle,
  required String styleLabel,
}) {
  final ThemeData base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0075DE),
      brightness: brightness,
    ),
    extensions: <ThemeExtension<dynamic>>[
      if (proTokens != null) proTokens,
    ],
  );

  final List<SettingHub> hubs = SettingHub.values;

  return ProExperienceScope(
    motion: const MotionSettings(),
    haptics: HapticService.instance,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base,
      home: SettingsScaffold(
        title: 'Settings',
        showBackButton: false,
        children: <Widget>[
          SettingsSearchField(
            controller: TextEditingController(),
            onChanged: (_) {},
          ),
          const SizedBox(height: 12),
          HealthStripCard(
            subsystems: const <HealthSubsystem>[
              HealthSubsystem(
                id: 'auto',
                label: 'Auto-capture',
                statusText: 'Ready (2/2)',
                status: HealthStatus.healthy,
                icon: Icons.notifications_active_outlined,
              ),
              HealthSubsystem(
                id: 'sync',
                label: 'Cloud sync',
                statusText: 'Connected',
                status: HealthStatus.healthy,
                icon: Icons.cloud_sync_outlined,
              ),
              HealthSubsystem(
                id: 'backup',
                label: 'Backup',
                statusText: 'Ready',
                status: HealthStatus.healthy,
                icon: Icons.backup_outlined,
              ),
              HealthSubsystem(
                id: 'ai',
                label: 'AI',
                statusText: '1/3 API keys',
                status: HealthStatus.healthy,
                icon: Icons.auto_awesome_outlined,
              ),
              HealthSubsystem(
                id: 'update',
                label: 'Update',
                statusText: 'Up to date',
                status: HealthStatus.healthy,
                icon: Icons.system_update_outlined,
              ),
            ],
            onOpenSheet: () {},
          ),
          const SizedBox(height: 12),
          LivePreviewCard(
            isPro: proTokens != null,
            proStyle: proStyle,
            isDark: brightness == Brightness.dark,
            lightGlass: false,
            onSwipeProStyle: (_) {},
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < 4; i += 2) ...<Widget>[
            if (i > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: HubTile(
                      icon: hubs[i].icon,
                      title: hubs[i].id,
                      liveStatus: styleLabel,
                      onTap: () {},
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HubTile(
                      icon: hubs[i + 1].icon,
                      title: hubs[i + 1].id,
                      liveStatus: 'Ready',
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('capture 3-style visual renders (Classic, OKX, Pocket Glass)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cases = <({
      String file,
      ProTokens? tokens,
      Brightness brightness,
      ProStyle proStyle,
      String label,
    })>[
      (
        file: 'goldens/settings_classic_light.png',
        tokens: null,
        brightness: Brightness.light,
        proStyle: ProStyle.okx,
        label: 'Classic · Light',
      ),
      (
        file: 'goldens/settings_pro_okx_dark.png',
        tokens: ProTokens.okxDark,
        brightness: Brightness.dark,
        proStyle: ProStyle.okx,
        label: 'OKX · Dark',
      ),
      (
        file: 'goldens/settings_pro_pocket_glass_light.png',
        tokens: ProTokens.pocketLight,
        brightness: Brightness.light,
        proStyle: ProStyle.pocketGlass,
        label: 'Pocket Glass · Light',
      ),
    ];

    for (final c in cases) {
      await tester.pumpWidget(
        _buildShowcase(
          proTokens: c.tokens,
          brightness: c.brightness,
          proStyle: c.proStyle,
          styleLabel: c.label,
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(c.file),
      );
    }
  });
}
