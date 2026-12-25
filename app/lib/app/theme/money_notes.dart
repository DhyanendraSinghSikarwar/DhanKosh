import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Decorative bank notes for the money rain (FR-28-36). Drawn as vectors, so
/// they stay sharp on any screen. No portrait, issuer or signature, and marked
/// SPECIMEN: they are ornament, not copies of currency.
abstract final class MoneyNotes {
  /// Drawing size of one note.
  static const size = Size(150, 66);

  static final Map<String, ui.Picture> _cache = {};

  /// Rupee faces: 500 stone grey, 200 bright yellow, 1000 (withdrawn) rose.
  static List<ui.Picture> get rupees => [
        _note('₹', '500', const Color(0xFFB9BAAE), const Color(0xFF55594E)),
        _note('₹', '200', const Color(0xFFF6BE45), const Color(0xFF8A4E0B)),
        _note('₹', '1000', const Color(0xFFDFAA9F), const Color(0xFF7C3B45)),
      ];

  /// Dollar faces.
  static List<ui.Picture> get dollars => [
        _note(r'$', '100', const Color(0xFFCFDDBE), const Color(0xFF2F5A3C)),
        _note(r'$', '20', const Color(0xFFD6DDC4), const Color(0xFF3C5E45)),
      ];

  static ui.Picture _note(
    String symbol,
    String value,
    Color paper,
    Color ink,
  ) =>
      _cache.putIfAbsent('$symbol$value', () {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        final rect = Offset.zero & size;
        final body = RRect.fromRectAndRadius(rect, const Radius.circular(3));
        Paint line(double width, double alpha) => Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = ink.withValues(alpha: alpha);

        canvas
          ..clipRRect(body)
          ..drawRRect(
            body,
            Paint()
              ..shader = ui.Gradient.linear(
                rect.topLeft,
                rect.bottomRight,
                [
                  Color.lerp(paper, const Color(0xFFFFFFFF), 0.35)!,
                  paper,
                  Color.lerp(paper, ink, 0.18)!,
                ],
                [0, 0.5, 1],
              ),
          );
        // Fine wavy lines across the paper.
        for (var y = 3.0; y < size.height; y += 3.2) {
          final wave = Path()..moveTo(0, y);
          for (var x = 0.0; x <= size.width; x += 3) {
            wave.lineTo(x, y + math.sin(x / 9 + y / 7) * 1.3);
          }
          canvas.drawPath(wave, line(0.25, 0.22));
        }
        // Paper grain.
        final grain = math.Random(value.length * 31 + symbol.codeUnitAt(0));
        for (var i = 0; i < 420; i++) {
          canvas.drawCircle(
            Offset(
              grain.nextDouble() * size.width,
              grain.nextDouble() * size.height,
            ),
            0.35,
            Paint()
              ..color = (i.isEven ? ink : const Color(0xFFFFFFFF))
                  .withValues(alpha: 0.22),
          );
        }
        // Rosette.
        const centre = Offset(98, 33);
        for (var ring = 0; ring < 3; ring++) {
          final rose = Path();
          for (var a = 0; a <= 360; a += 2) {
            final t = a * math.pi / 180;
            final r = 19 - ring * 5 + 3 * math.sin(t * (12 - ring * 2));
            final p = centre + Offset(math.cos(t) * r, math.sin(t) * r);
            a == 0 ? rose.moveTo(p.dx, p.dy) : rose.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(rose..close(), line(0.4, 0.55));
        }
        // Frame, watermark window and security thread.
        canvas
          ..drawRect(rect.deflate(3), line(1.1, 0.7))
          ..drawRect(rect.deflate(5), line(0.4, 0.5))
          ..drawOval(
            const Rect.fromLTWH(118, 14, 24, 38),
            Paint()..color = const Color(0x55FFFFFF),
          )
          ..drawOval(const Rect.fromLTWH(118, 14, 24, 38), line(0.5, 0.45));
        for (var y = 5.0; y < size.height - 6; y += 9) {
          canvas.drawRect(
            Rect.fromLTWH(70, y, 2.6, 6),
            Paint()..color = const Color(0xB3207A5A),
          );
        }
        void write(String s, Offset at, double fontSize, {double alpha = 1}) {
          TextPainter(
            text: TextSpan(
              text: s,
              style: TextStyle(
                color: ink.withValues(alpha: alpha),
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
            textDirection: TextDirection.ltr,
          )
            ..layout()
            ..paint(canvas, at)
            ..dispose();
        }

        write('$symbol$value', const Offset(9, 22), 21);
        write(value, const Offset(9, 9), 9);
        write(value, Offset(size.width - 9 - value.length * 5.6, 52), 9);
        write('SPECIMEN', const Offset(10, 49), 7, alpha: 0.75);
        canvas.drawRRect(body, line(0.8, 0.6));
        return recorder.endRecording();
      });
}
