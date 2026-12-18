/// Hybrid Logical Clock (HLC) for deterministic Last-Write-Wins (LWW) ordering
/// across offline devices with minor wall-clock skew.
class HlcTimestamp implements Comparable<HlcTimestamp> {
  final int wallTimeMs;
  final int counter;
  final String deviceId;

  const HlcTimestamp({
    required this.wallTimeMs,
    required this.counter,
    required this.deviceId,
  });

  /// Lexicographically sortable format: `<16-digit ms>-<5-digit counter>-<deviceId>`
  String serialize() {
    final ms = wallTimeMs.toString().padLeft(16, '0');
    final cnt = counter.toString().padLeft(5, '0');
    return '$ms-$cnt-$deviceId';
  }

  static HlcTimestamp parse(String raw) {
    final firstDash = raw.indexOf('-');
    final secondDash = raw.indexOf('-', firstDash + 1);
    if (firstDash <= 0 || secondDash <= firstDash) {
      throw FormatException('Invalid HLC timestamp: $raw');
    }
    return HlcTimestamp(
      wallTimeMs: int.parse(raw.substring(0, firstDash)),
      counter: int.parse(raw.substring(firstDash + 1, secondDash)),
      deviceId: raw.substring(secondDash + 1),
    );
  }

  @override
  int compareTo(HlcTimestamp other) {
    final msCmp = wallTimeMs.compareTo(other.wallTimeMs);
    if (msCmp != 0) return msCmp;
    final cntCmp = counter.compareTo(other.counter);
    if (cntCmp != 0) return cntCmp;
    return deviceId.compareTo(other.deviceId);
  }

  @override
  bool operator ==(Object other) =>
      other is HlcTimestamp &&
      wallTimeMs == other.wallTimeMs &&
      counter == other.counter &&
      deviceId == other.deviceId;

  @override
  int get hashCode => Object.hash(wallTimeMs, counter, deviceId);

  @override
  String toString() => serialize();
}

class HlcClock {
  final String deviceId;
  final int Function() _nowMs;
  int _lastWallMs = 0;
  int _counter = 0;

  HlcClock({
    required this.deviceId,
    int Function()? nowMs,
  }) : _nowMs = nowMs ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch);

  HlcTimestamp tick() {
    final physical = _nowMs();
    if (physical > _lastWallMs) {
      _lastWallMs = physical;
      _counter = 0;
    } else {
      _counter += 1;
    }
    return HlcTimestamp(
      wallTimeMs: _lastWallMs,
      counter: _counter,
      deviceId: deviceId,
    );
  }

  HlcTimestamp receive(HlcTimestamp remote) {
    final physical = _nowMs();
    final maxWall = [physical, _lastWallMs, remote.wallTimeMs]
        .reduce((a, b) => a > b ? a : b);

    if (maxWall == _lastWallMs && maxWall == remote.wallTimeMs) {
      _counter = (_counter > remote.counter ? _counter : remote.counter) + 1;
    } else if (maxWall == _lastWallMs) {
      _counter += 1;
    } else if (maxWall == remote.wallTimeMs) {
      _counter = remote.counter + 1;
    } else {
      _counter = 0;
    }
    _lastWallMs = maxWall;

    return HlcTimestamp(
      wallTimeMs: _lastWallMs,
      counter: _counter,
      deviceId: deviceId,
    );
  }
}
