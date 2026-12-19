import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DistortionWave renders child and plays via controller',
      (WidgetTester tester) async {
    final controller = DistortionWaveController();
    bool? finishedWith;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 200,
            child: DistortionWave(
              controller: controller,
              type: DistortionWaveType.center,
              palette: DistortionWavePalette.ocean,
              cornerRadius: 16,
              waveStyle: const DistortionWaveStyle(
                duration: Duration(milliseconds: 200),
                particleCount: 8,
              ),
              onFinish: (revealed) => finishedWith = revealed,
              overlay: const Align(
                alignment: Alignment.bottomCenter,
                child: Text('Live Overlay'),
              ),
              child: const ColoredBox(
                color: Colors.white,
                child: Center(child: Text('Base View')),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Base View'), findsOneWidget);
    expect(find.text('Live Overlay'), findsOneWidget);

    controller.play(originNormalized: const Offset(0.5, 0.5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(finishedWith, isTrue);
  });

  testWidgets('DistortionWave switches to revealedContent and respects reducedMotion',
      (WidgetTester tester) async {
    bool revealed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  SizedBox(
                    width: 300,
                    height: 160,
                    child: DistortionWave(
                      revealed: revealed,
                      reducedMotion: true,
                      type: DistortionWaveType.vertical,
                      palette: DistortionWavePalette.green,
                      revealedContent: const ColoredBox(
                        color: Colors.green,
                        child: Center(child: Text('Receipt')),
                      ),
                      child: const ColoredBox(
                        color: Colors.white,
                        child: Center(child: Text('Review')),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => revealed = !revealed),
                    child: const Text('Toggle'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Toggle'));
    await tester.pumpAndSettle();

    expect(find.text('Receipt'), findsOneWidget);
  });

  testWidgets('showDistortionWaveOverlay runs and cleans up without error',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDistortionWaveOverlay(
                context,
                type: DistortionWaveType.horizontal,
                palette: DistortionWavePalette.sunset,
                waveStyle: const DistortionWaveStyle(
                  duration: Duration(milliseconds: 180),
                ),
              ),
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    await tester.pumpAndSettle();

    expect(find.text('Trigger'), findsOneWidget);
  });
}
