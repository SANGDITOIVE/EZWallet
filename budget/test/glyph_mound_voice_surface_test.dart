import 'package:budget/v2_features/home/glyph_mound_voice_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('GlyphMoundVoiceSurface renders dark and light themes with timer and label',
      (WidgetTester tester) async {
    final ValueNotifier<double> amp = ValueNotifier<double>(0.0);
    final ValueNotifier<String> transcript = ValueNotifier<String>('');
    addTearDown(amp.dispose);
    addTearDown(transcript.dispose);

    for (final Brightness brightness in <Brightness>[
      Brightness.dark,
      Brightness.light,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 380,
                height: 136,
                child: GlyphMoundVoiceSurface(
                  amplitude: amp,
                  partialTranscript: transcript,
                  elapsed: const Duration(seconds: 1),
                  listeningLabel: 'Đang nghe…',
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.takeException(), isNull);
      expect(find.text('Đang nghe…'), findsOneWidget);
      expect(find.text('0:01'), findsOneWidget);
    }
  });

  testWidgets('GlyphMoundVoiceSurface animates live amplitude and transcript words',
      (WidgetTester tester) async {
    final ValueNotifier<double> amp = ValueNotifier<double>(0.1);
    final ValueNotifier<String> transcript = ValueNotifier<String>('');
    addTearDown(amp.dispose);
    addTearDown(transcript.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 136,
              child: GlyphMoundVoiceSurface(
                amplitude: amp,
                partialTranscript: transcript,
                elapsed: const Duration(seconds: 2),
                listeningLabel: 'Đang nghe…',
              ),
            ),
          ),
        ),
      ),
    );

    // Pump with loud speech amplitude to exercise ambient spark particles.
    amp.value = 0.85;
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('Đang nghe…'), findsOneWidget);

    // Emit partial transcript words and verify they appear & listening label fades.
    transcript.value = 'cà phê sáng 45 nghìn';
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('cà'), findsOneWidget);
    expect(find.text('phê'), findsOneWidget);
    expect(find.text('sáng'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('nghìn'), findsOneWidget);
    expect(find.text('Đang nghe…'), findsNothing);
  });

  testWidgets('GlyphMoundVoiceSurface handles reduced motion cleanly',
      (WidgetTester tester) async {
    final ValueNotifier<double> amp = ValueNotifier<double>(0.7);
    final ValueNotifier<String> transcript =
        ValueNotifier<String>('ăn phở 50 nghìn');
    addTearDown(amp.dispose);
    addTearDown(transcript.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 120,
                child: GlyphMoundVoiceSurface(
                  amplitude: amp,
                  partialTranscript: transcript,
                  elapsed: const Duration(seconds: 3),
                  listeningLabel: 'Listening…',
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.text('ăn'), findsOneWidget);
    expect(find.text('phở'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('nghìn'), findsOneWidget);
    expect(find.text('0:03'), findsOneWidget);
  });

  testWidgets('GlyphMoundVoiceSurface has zero overflow in compact and narrow sizes',
      (WidgetTester tester) async {
    final ValueNotifier<double> amp = ValueNotifier<double>(0.5);
    final ValueNotifier<String> transcript =
        ValueNotifier<String>('đổ xăng 80 nghìn tại cây xăng số 1');
    addTearDown(amp.dispose);
    addTearDown(transcript.dispose);

    for (final Size size in const <Size>[
      Size(160, 56),
      Size(220, 120),
      Size(380, 136),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: GlyphMoundVoiceSurface(
                  amplitude: amp,
                  partialTranscript: transcript,
                  elapsed: const Duration(seconds: 12),
                  textLeftInset: size.width < 200 ? 12.0 : 18.0,
                  textRightInset: size.width < 200 ? 48.0 : 72.0,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull,
          reason: 'Expected zero overflow at size $size');
    }
  });

  testWidgets('GlyphMoundVoiceSurface updates refined trailing words in-place smoothly',
      (WidgetTester tester) async {
    final ValueNotifier<double> amp = ValueNotifier<double>(0.35);
    final ValueNotifier<String> transcript = ValueNotifier<String>('Ăn phơ');
    addTearDown(amp.dispose);
    addTearDown(transcript.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 136,
              child: GlyphMoundVoiceSurface(
                amplitude: amp,
                partialTranscript: transcript,
                elapsed: const Duration(seconds: 1),
              ),
            ),
          ),
        ),
      ),
    );

    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Ăn'), findsOneWidget);
    expect(find.text('phơ'), findsOneWidget);

    // Simulate rolling live decode refining "phơ" -> "phở" and extending phrase
    transcript.value = 'Ăn phở bò 50k';
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('Ăn'), findsOneWidget);
    expect(find.text('phở'), findsOneWidget);
    expect(find.text('phơ'), findsNothing);
    expect(find.text('bò'), findsOneWidget);
    expect(find.text('50k'), findsOneWidget);
  });
}
