import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hisaab/app/theme/money_notes.dart';
import 'package:hisaab/features/theming_customisation/domain/appearance.dart';

/// Moving background (FR-28-33). Only the app's own switches stop it
/// (FR-28-35).
class BackgroundEffectLayer extends StatefulWidget {
  /// Creates the layer.
  const BackgroundEffectLayer({
    required this.effect,
    required this.dark,
    required this.accent,
    this.motion = true,
    super.key,
  });

  /// Whether the user wants it to move.
  final bool motion;

  /// What to draw.
  final BackgroundEffect effect;

  /// Dark mode.
  final bool dark;

  /// Palette accent.
  final Color accent;

  @override
  State<BackgroundEffectLayer> createState() => _BackgroundEffectLayerState();
}

class _BackgroundEffectLayerState extends State<BackgroundEffectLayer>
    with SingleTickerProviderStateMixin {
  // Starts a little in, so a still frame is well scattered.
  final _seconds = ValueNotifier<double>(4);
  late final Ticker _ticker;
  double _from = 4;

  @override
  void initState() {
    super.initState();
    // 30 frames a second is smooth for slow particles and halves the work.
    _ticker = createTicker((d) {
      final next = _from + d.inMicroseconds / 1e6;
      if (next - _seconds.value >= 0.031 || next < _seconds.value) {
        _seconds.value = next;
      }
    });
    _sync();
  }

  @override
  void didUpdateWidget(BackgroundEffectLayer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  // Stopping keeps every particle where it is; starting carries on from there.
  // The phone's "remove animations" is not consulted: the user picked a moving
  // background and has a switch to still it.
  void _sync() {
    if (!widget.motion) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _from = _seconds.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: RepaintBoundary(
            child: CustomPaint(
              key: Key('effect-${widget.effect.name}'),
              size: Size.infinite,
              painter: BackgroundEffectPainter(
                widget.effect,
                _seconds,
                dark: widget.dark,
                accent: widget.accent,
              ),
            ),
          ),
        ),
      );
}

/// Draws particles whose place depends only on their index and the time.
class BackgroundEffectPainter extends CustomPainter {
  /// Creates the painter.
  BackgroundEffectPainter(
    this.effect,
    this.seconds, {
    required this.dark,
    required this.accent,
  }) : super(repaint: seconds);

  /// What to draw.
  final BackgroundEffect effect;

  /// Running time.
  final ValueNotifier<double> seconds;

  /// Dark mode.
  final bool dark;

  /// Palette accent.
  final Color accent;

  /// Stable pseudo random number in [0, 1) for particle [i], trait [k].
  static double noise(int i, int k) {
    final v = math.sin(i * 127.1 + k * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds.value;
    switch (effect) {
      case BackgroundEffect.none:
        return;
      case BackgroundEffect.snowfall:
        _snow(canvas, size, t);
      case BackgroundEffect.rain:
        _rain(canvas, size, t);
      case BackgroundEffect.starlight:
        _stars(canvas, size, t);
      case BackgroundEffect.fireflies:
        _fireflies(canvas, size, t);
      case BackgroundEffect.bubbles:
        _bubbles(canvas, size, t);
      case BackgroundEffect.petals:
        _petals(canvas, size, t);
      case BackgroundEffect.rupees:
        _money(canvas, size, t, MoneyNotes.rupees);
      case BackgroundEffect.dollars:
        _money(canvas, size, t, MoneyNotes.dollars);
    }
  }

  void _snow(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : const Color(0xFF7C9CBF);
    for (var i = 0; i < 70; i++) {
      final depth = noise(i, 1);
      final y = (noise(i, 2) + t * (0.06 + depth * 0.1)) % 1.0;
      final sway = math.sin(t * (0.4 + noise(i, 3)) + i) * (6 + depth * 14);
      canvas.drawCircle(
        Offset(noise(i, 4) * size.width + sway, y * (size.height + 12) - 6),
        1 + depth * 2.4,
        Paint()..color = color.withValues(alpha: 0.25 + depth * 0.45),
      );
    }
  }

  void _rain(Canvas canvas, Size size, double t) {
    final color = dark ? const Color(0xFF9CC4E8) : const Color(0xFF4F7EA8);
    for (var i = 0; i < 90; i++) {
      final depth = noise(i, 1);
      final y = (noise(i, 2) + t * (0.8 + depth * 0.6)) % 1.0;
      final length = 12 + depth * 20;
      final at = Offset(
        noise(i, 4) * size.width,
        y * (size.height + length) - length,
      );
      canvas.drawLine(
        at,
        at + Offset(-length * 0.12, length),
        Paint()
          ..color = color.withValues(alpha: 0.28 + depth * 0.4)
          ..strokeWidth = 1 + depth * 1.1
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _stars(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : accent;
    for (var i = 0; i < 80; i++) {
      final glow =
          0.5 + 0.5 * math.sin(t * (1.2 + noise(i, 1) * 2.4) + noise(i, 2) * 6);
      canvas.drawCircle(
        Offset(noise(i, 3) * size.width, noise(i, 4) * size.height),
        0.6 + noise(i, 5) * 1.3,
        Paint()..color = color.withValues(alpha: 0.10 + glow * 0.55),
      );
    }
    // One shooting star every eight seconds.
    final phase = t % 8;
    if (phase < 0.9) {
      final n = t ~/ 8;
      final from = Offset(
        size.width * (0.3 + noise(n, 6) * 0.6),
        size.height * (0.05 + noise(n, 7) * 0.3),
      );
      final head = from + const Offset(-220, 130) * phase;
      canvas.drawLine(
        head,
        head + const Offset(34, -20),
        Paint()
          ..color = color.withValues(alpha: 0.7 * (1 - phase / 0.9))
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _fireflies(Canvas canvas, Size size, double t) {
    final color = dark ? const Color(0xFFF2E27A) : const Color(0xFFC59A1B);
    for (var i = 0; i < 26; i++) {
      final pace = 0.5 + noise(i, 1) * 0.6;
      final at = Offset(
        noise(i, 2) * size.width + math.sin(t * pace + i) * 40,
        noise(i, 3) * size.height + math.cos(t * pace * 1.3 + i) * 30,
      );
      final glow = 0.5 + 0.5 * math.sin(t * (0.8 + noise(i, 4)) + i);
      canvas
        ..drawCircle(
          at,
          12,
          Paint()..color = color.withValues(alpha: 0.10 * glow),
        )
        ..drawCircle(
          at,
          6,
          Paint()..color = color.withValues(alpha: 0.22 * glow),
        )
        ..drawCircle(
          at,
          2.6,
          Paint()..color = color.withValues(alpha: 0.45 + 0.55 * glow),
        );
    }
  }

  void _bubbles(Canvas canvas, Size size, double t) {
    for (var i = 0; i < 28; i++) {
      final depth = noise(i, 1);
      final rise = (noise(i, 2) + t * (0.05 + depth * 0.07)) % 1.0;
      final r = 4 + depth * 14;
      // Each bubble wanders on two waves of its own, so no two move alike.
      final wander =
          math.sin(t * (0.5 + noise(i, 4)) + i) * (14 + noise(i, 5) * 24) +
              math.sin(t * (1.1 + noise(i, 6)) + i * 3) * 8;
      final bob = math.sin(t * (0.7 + noise(i, 7)) + i * 2) * 12;
      final at = Offset(
        noise(i, 3) * size.width + wander,
        size.height + r - rise * (size.height + r * 2) + bob,
      );
      canvas
        ..drawCircle(
          at,
          r,
          Paint()..color = accent.withValues(alpha: 0.05),
        )
        ..drawCircle(
          at,
          r,
          Paint()
            ..color = accent.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
    }
  }

  void _petals(Canvas canvas, Size size, double t) {
    final color = dark ? const Color(0xFFF2A7BE) : const Color(0xFFD9688C);
    for (var i = 0; i < 32; i++) {
      final depth = noise(i, 1);
      final y = (noise(i, 2) + t * (0.07 + depth * 0.08)) % 1.0;
      final w = 10 + depth * 9;
      canvas
        ..save()
        ..translate(
          noise(i, 3) * size.width + math.sin(t * 0.6 + i) * 26,
          y * (size.height + 20) - 10,
        )
        ..rotate(t * (noise(i, 4) - 0.5) * 2 + i)
        // A rounded petal with a notch at its tip.
        ..drawPath(
          Path()
            ..moveTo(-w / 2, 0)
            ..cubicTo(-w * 0.2, -w * 0.5, w * 0.4, -w * 0.45, w / 2, -w * 0.1)
            ..lineTo(w * 0.36, 0)
            ..lineTo(w / 2, w * 0.1)
            ..cubicTo(w * 0.4, w * 0.45, -w * 0.2, w * 0.5, -w / 2, 0)
            ..close(),
          Paint()..color = color.withValues(alpha: 0.4 + depth * 0.45),
        )
        ..restore();
    }
  }

  // Notes tumble as they fall: they sway, turn and show a shaded back.
  void _money(Canvas canvas, Size size, double t, List<ui.Image> notes) {
    const count = 14;
    final alpha = dark ? 0.82 : 0.7;
    final paint = Paint()
      ..color = Color.fromRGBO(0, 0, 0, alpha)
      ..filterQuality = FilterQuality.medium;
    // Far notes first.
    for (var i = 0; i < count; i++) {
      final depth = i / (count - 1);
      final scale = 0.42 + depth * 0.48;
      final h = MoneyNotes.size.width * scale;
      final fall = (noise(i, 2) + t * (0.05 + depth * 0.07)) % 1.0;
      final sway = math.sin(t * (0.7 + noise(i, 3)) + i) * (10 + depth * 22);
      final flip = math.cos(t * (0.8 + noise(i, 4) * 1.4) + i * 2);
      canvas
        ..save()
        ..translate(
          // Spread evenly across, then jittered.
          ((i * 0.618) % 1.0 * 0.9 + noise(i, 5) * 0.1) * size.width + sway,
          fall * (size.height + h * 2) - h,
        )
        ..rotate(math.sin(t * (0.3 + noise(i, 6) * 0.5) + i) * 0.7)
        ..scale(scale, scale * (flip.abs() < 0.3 ? 0.3 : flip))
        ..translate(-MoneyNotes.size.width / 2, -MoneyNotes.size.height / 2)
        ..drawImageRect(
          notes[i % notes.length],
          Offset.zero & (MoneyNotes.size * MoneyNotes.resolution),
          Offset.zero & MoneyNotes.size,
          paint,
        )
        ..drawRect(
          Offset.zero & MoneyNotes.size,
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, (1 - flip.abs()) * 0.35 * alpha),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(BackgroundEffectPainter old) =>
      old.effect != effect || old.dark != dark || old.accent != accent;
}
