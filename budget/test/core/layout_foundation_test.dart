import 'package:budget/core/layout/app_insets.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WindowSizeClass', () {
    test('classifies compact, medium, and expanded strictly by width', () {
      expect(windowSizeClassForWidth(360), WindowSizeClass.compact);
      expect(windowSizeClassForWidth(599.9), WindowSizeClass.compact);
      expect(windowSizeClassForWidth(600), WindowSizeClass.medium);
      expect(windowSizeClassForWidth(839.9), WindowSizeClass.medium);
      expect(windowSizeClassForWidth(840), WindowSizeClass.expanded);
      expect(windowSizeClassForWidth(1728), WindowSizeClass.expanded);
    });

    test('isTabletWindowWidth stays false for phone widths', () {
      expect(isTabletWindowWidth(390), isFalse);
      expect(isTabletWindowWidth(599), isFalse);
      expect(isTabletWindowWidth(600), isTrue);
      expect(isTabletWindowWidth(1280), isTrue);
    });
  });

  group('resolveAppInsets', () {
    test('T2: uses native taskbar bottom inset when MediaQuery omits it', () {
      final resolved = resolveAppInsets(
        padding: const EdgeInsets.only(top: 24, bottom: 0),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 0),
        viewInsets: EdgeInsets.zero,
        native: const NativeWindowInsetsSnapshot(
          top: 24,
          tappableBottom: 56,
          navigationBarBottom: 48,
        ),
      );
      expect(resolved.bottom, 56);
      expect(resolved.hasNativeInsets, isTrue);
    });

    test('T4: prefers max top inset across padding, viewPadding, and native',
        () {
      final resolved = resolveAppInsets(
        padding: const EdgeInsets.only(top: 0),
        viewPadding: const EdgeInsets.only(top: 28),
        viewInsets: EdgeInsets.zero,
        native: const NativeWindowInsetsSnapshot(top: 36),
      );
      expect(resolved.top, 36);
    });

    test('falls back cleanly when native insets are unavailable', () {
      final resolved = resolveAppInsets(
        padding: const EdgeInsets.only(top: 24, bottom: 16, left: 4),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 20, left: 4),
        viewInsets: const EdgeInsets.only(bottom: 280),
        systemGestureInsets: const EdgeInsets.only(bottom: 32),
      );
      expect(resolved.top, 24);
      expect(resolved.bottom, 32);
      expect(resolved.left, 4);
      expect(resolved.keyboardBottom, 280);
      expect(resolved.bottomWithKeyboard, 280);
      expect(resolved.hasNativeInsets, isFalse);
    });

    test('parses NativeWindowInsetsSnapshot safely from map', () {
      final snap = NativeWindowInsetsSnapshot.fromMap(const <String, dynamic>{
        'top': 24,
        'bottom': 48,
        'left': 0,
        'right': -5,
        'tappableBottom': 60.5,
        'navigationBarBottom': 48,
        'imeBottom': double.nan,
      });
      expect(snap.top, 24);
      expect(snap.right, 0);
      expect(snap.maxSystemBottom, 60.5);
      expect(snap.imeBottom, 0);
    });
  });

  group('NavTokens grid compliance', () {
    test('key dimensions respect 4dp grid and minimum 48dp touch targets', () {
      for (final value in <double>[
        NavTokens.verticalPillWidth,
        NavTokens.verticalPillCornerRadius,
        NavTokens.verticalItemHeight,
        NavTokens.verticalIconSize,
        NavTokens.actionOrbDiameter,
        NavTokens.actionOrbGapToPill,
        NavTokens.navEdgeMargin,
        NavTokens.contentGutterGap,
        NavTokens.tabletContentLeftGutter,
        NavTokens.formMaxWidth,
        NavTokens.listMaxWidth,
        NavTokens.dashboardMaxWidth,
      ]) {
        expect(value % 4, 0, reason: '$value must be on 4dp grid');
      }
      expect(NavTokens.verticalItemHeight, greaterThanOrEqualTo(48));
      expect(NavTokens.actionOrbDiameter, greaterThanOrEqualTo(48));
      expect(
        NavTokens.tabletContentLeftGutter,
        NavTokens.navEdgeMargin +
            NavTokens.verticalPillWidth +
            NavTokens.contentGutterGap,
      );
    });
  });
}
