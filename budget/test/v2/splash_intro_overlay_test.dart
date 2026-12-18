import 'package:budget/v2_core/widgets/splash_intro_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _FakeVideoPlayerPlatform extends VideoPlayerPlatform {
  int createCalls = 0;
  int playCalls = 0;
  int disposeCalls = 0;

  final Map<int, _FakePlayerState> _players = {};

  @override
  Future<void> init() async {}

  @override
  Future<int?> create(DataSource dataSource) async {
    createCalls++;
    final id = createCalls;
    _players[id] = _FakePlayerState();
    return id;
  }

  @override
  Future<void> dispose(int textureId) async {
    disposeCalls++;
    await _players.remove(textureId)?.close();
  }

  @override
  Future<void> setLooping(int textureId, bool looping) async {}

  @override
  Future<void> setVolume(int textureId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int textureId, double speed) async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> seekTo(int textureId, Duration position) async {}

  @override
  Future<void> play(int textureId) async {
    playCalls++;
  }

  @override
  Future<void> pause(int textureId) async {}

  @override
  Future<Duration> getPosition(int textureId) async => Duration.zero;

  @override
  Stream<VideoEvent> videoEventsFor(int textureId) {
    final player = _players[textureId]!;
    return player.stream;
  }

  @override
  Widget buildView(int textureId) => const SizedBox.expand();

  void emitCompleted(int textureId) {
    _players[textureId]?.add(VideoEvent(eventType: VideoEventType.completed));
  }
}

class _FakePlayerState {
  final _controller = StreamControllerBroadcast<VideoEvent>();

  Stream<VideoEvent> get stream => _controller.stream;

  void add(VideoEvent event) => _controller.add(event);

  Future<void> close() => _controller.close();
}

/// Simple broadcast helper that emits the initialized event when subscribed.
class StreamControllerBroadcast<T> {
  final List<void Function(T)> _listeners = [];
  bool _closed = false;

  late final Stream<VideoEvent> stream = Stream<VideoEvent>.multi((controller) {
    void forward(VideoEvent event) {
      if (!controller.isClosed) {
        controller.add(event);
      }
    }

    _listeners.add(forward as void Function(T));
    Future.microtask(() {
      if (!controller.isClosed) {
        controller.add(
          VideoEvent(
            eventType: VideoEventType.initialized,
            size: const Size(2160, 2160),
            duration: const Duration(milliseconds: 2400),
          ),
        );
      }
    });
    controller.onCancel = () {
      _listeners.remove(forward);
    };
  });

  void add(T event) {
    if (_closed) return;
    for (final listener in List<void Function(T)>.from(_listeners)) {
      listener(event);
    }
  }

  Future<void> close() async {
    _closed = true;
    _listeners.clear();
  }
}

void main() {
  testWidgets(
      'SplashIntroOverlay uses BoxFit.cover, keeps playing across rotation, and fades out 150ms on completion',
      (tester) async {
    final fakePlatform = _FakeVideoPlayerPlatform();
    final previousPlatform = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = fakePlatform;
    addTearDown(() {
      VideoPlayerPlatform.instance = previousPlatform;
    });

    var completedCalled = false;

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            const ColoredBox(color: kSplashAppBg, child: SizedBox.expand()),
            SplashIntroOverlay(
              key: const ValueKey('SplashIntroOverlay'),
              enabledOverride: true,
              onCompleted: () => completedCalled = true,
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(fakePlatform.createCalls, 1);
    expect(fakePlatform.playCalls, 1);
    expect(completedCalled, isFalse);

    final fittedBox = tester.widget<FittedBox>(find.byType(FittedBox));
    expect(fittedBox.fit, BoxFit.cover);
    expect(fittedBox.alignment, Alignment.center);

    final animatedOpacity =
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(animatedOpacity.duration, const Duration(milliseconds: 150));
    expect(animatedOpacity.opacity, 1.0);

    // Simulate rotating phone to landscape & tablet ratio while video plays:
    // controller must NOT be recreated or restarted.
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pump();
    expect(fakePlatform.createCalls, 1);
    expect(fakePlatform.playCalls, 1);

    await tester.binding.setSurfaceSize(const Size(700, 630));
    await tester.pump();
    expect(fakePlatform.createCalls, 1);
    expect(fakePlatform.playCalls, 1);

    // Emit completion at final APP_BG frame -> triggers 150ms fade-out.
    fakePlatform.emitCompleted(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    final fadingOpacity =
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(fadingOpacity.opacity, 0.0);

    await tester.pump(const Duration(milliseconds: 180));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();

    expect(completedCalled, isTrue);
    expect(find.byType(FittedBox), findsNothing);
    expect(fakePlatform.disposeCalls, 1);
  });
}
