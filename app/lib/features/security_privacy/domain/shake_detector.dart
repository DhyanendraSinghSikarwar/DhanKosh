import 'dart:math' as math;

/// Tells a deliberate shake of the phone from a bump (FR-25-27). Fed one
/// accelerometer reading at a time; pure.
class ShakeDetector {
  /// Creates a detector: [spikes] strong readings, each above [gForce] times
  /// gravity, inside [windowMs], count as one shake; readings closer than
  /// [gapMs] count once; a shake is not reported again within [cooldownMs].
  ShakeDetector({
    this.gForce = 2.5,
    this.spikes = 3,
    this.windowMs = 1000,
    this.gapMs = 120,
    this.cooldownMs = 1500,
  });

  /// Strength of a spike, in multiples of gravity.
  final double gForce;

  /// Spikes needed.
  final int spikes;

  /// Window the spikes must fall in.
  final int windowMs;

  /// Least time between two spikes.
  final int gapMs;

  /// Quiet time after a shake.
  final int cooldownMs;

  static const _gravity = 9.80665;

  final List<int> _hits = [];
  int _lastShake = -1 << 40;

  /// Feeds a reading (m/s², gravity included) taken at [atMs]; true when this
  /// reading completes a shake.
  bool add(double x, double y, double z, int atMs) {
    if (atMs - _lastShake < cooldownMs) return false;
    final g = math.sqrt(x * x + y * y + z * z) / _gravity;
    if (g < gForce) return false;
    if (_hits.isNotEmpty && atMs - _hits.last < gapMs) return false;
    _hits
      ..add(atMs)
      ..removeWhere((t) => atMs - t > windowMs);
    if (_hits.length < spikes) return false;
    _hits.clear();
    _lastShake = atMs;
    return true;
  }
}
