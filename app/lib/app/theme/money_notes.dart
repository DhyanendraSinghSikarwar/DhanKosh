import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Decorative bank notes for the money rain (FR-28-36). Drawn as vectors, so
/// they stay sharp on any screen. Portraits are drawn art; there is no issuer
/// or signature and each note is marked SPECIMEN: ornament, not currency.
abstract final class MoneyNotes {
  /// Drawing size of one note.
  static const size = Size(150, 66);

  /// Pixels per drawing unit of the stored image: sharp on a phone.
  static const resolution = 3.0;

  static final Map<String, ui.Image> _cache = {};

  /// Rupee faces: 500 stone grey, 200 bright yellow, 1000 (withdrawn) rose.
  static List<ui.Image> get rupees => [
        _note('₹', '500', const Color(0xFFB9BAAE), const Color(0xFF55594E)),
        _note('₹', '200', const Color(0xFFF6BE45), const Color(0xFF8A4E0B)),
        _note('₹', '1000', const Color(0xFFDFAA9F), const Color(0xFF7C3B45)),
      ];

  /// Dollar faces: the one-dollar note carries Washington.
  static List<ui.Image> get dollars => [
        _note(r'$', '1', const Color(0xFFD3DDC0), const Color(0xFF2F5A3C)),
      ];

  static ui.Image _note(
    String symbol,
    String value,
    Color paper,
    Color ink,
  ) =>
      _cache.putIfAbsent('$symbol$value', () {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)..scale(resolution);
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
        // Portrait, in the note's own ink like an engraving.
        const oval = Rect.fromLTWH(80, 8, 36, 50);
        canvas
          ..drawOval(
            oval,
            Paint()..color = Color.lerp(paper, const Color(0xFFFFFFFF), 0.55)!,
          )
          ..save()
          ..clipPath(Path()..addOval(oval))
          ..translate(oval.left, oval.top);
        symbol == '₹' ? _gandhi(canvas, ink) : _washington(canvas, ink);
        canvas
          ..restore()
          ..drawOval(oval, line(0.9, 0.8))
          ..drawOval(oval.inflate(1.6), line(0.4, 0.6));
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
        // Drawn once; every frame then only places the picture.
        final picture = recorder.endRecording();
        final image = picture.toImageSync(
          (size.width * resolution).round(),
          (size.height * resolution).round(),
        );
        picture.dispose();
        return image;
      });

  static Paint _fill(Color ink, double alpha) =>
      Paint()..color = ink.withValues(alpha: alpha);

  static Paint _stroke(Color ink, double width, [double alpha = 0.95]) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = ink.withValues(alpha: alpha);

  // In a 36 x 50 box: bald head, large ears, round glasses, moustache, shawl.
  static void _gandhi(ui.Canvas canvas, Color ink) {
    final head = Path()
      ..moveTo(18, 7)
      ..cubicTo(26, 7, 28.5, 13, 27.5, 20)
      ..cubicTo(27, 28, 23, 35, 18, 35)
      ..cubicTo(13, 35, 9, 28, 8.5, 20)
      ..cubicTo(7.5, 13, 10, 7, 18, 7)
      ..close();
    final shawl = Path()
      ..moveTo(0, 50)
      ..quadraticBezierTo(4, 37, 14, 35)
      ..lineTo(18, 41)
      ..lineTo(22, 35)
      ..quadraticBezierTo(32, 37, 36, 50)
      ..close();
    canvas
      ..drawPath(shawl, _fill(ink, 0.3))
      ..drawPath(shawl, _stroke(ink, 0.7))
      ..drawLine(const Offset(6, 49), const Offset(20, 39), _stroke(ink, 0.6))
      ..drawLine(const Offset(12, 50), const Offset(24, 40), _stroke(ink, 0.5))
      // Ears.
      ..drawOval(const Rect.fromLTWH(5.6, 18, 4, 8), _stroke(ink, 0.9))
      ..drawOval(const Rect.fromLTWH(26.4, 18, 4, 8), _stroke(ink, 0.9))
      ..drawPath(head, _fill(ink, 0.16))
      ..drawPath(head, _stroke(ink, 0.9))
      // Round glasses.
      ..drawCircle(const Offset(13.6, 20.5), 3.5, _stroke(ink, 0.9))
      ..drawCircle(const Offset(22.4, 20.5), 3.5, _stroke(ink, 0.9))
      ..drawLine(
        const Offset(17.1, 20),
        const Offset(18.9, 20),
        _stroke(ink, 0.8),
      )
      ..drawLine(
        const Offset(10.1, 20),
        const Offset(8.6, 19.4),
        _stroke(ink, 0.7),
      )
      ..drawLine(
        const Offset(25.9, 20),
        const Offset(27.4, 19.4),
        _stroke(ink, 0.7),
      )
      ..drawCircle(const Offset(13.6, 20.8), 0.9, _fill(ink, 0.9))
      ..drawCircle(const Offset(22.4, 20.8), 0.9, _fill(ink, 0.9))
      // Nose, moustache and smile.
      ..drawPath(
        Path()
          ..moveTo(18, 21.5)
          ..quadraticBezierTo(16.4, 26, 18.8, 26.4),
        _stroke(ink, 0.8),
      )
      ..drawPath(
        Path()
          ..moveTo(12.8, 30.2)
          ..quadraticBezierTo(18, 25.6, 23.2, 30.2)
          ..quadraticBezierTo(18, 28.6, 12.8, 30.2)
          ..close(),
        _fill(ink, 0.85),
      )
      ..drawPath(
        Path()
          ..moveTo(14.8, 30.8)
          ..quadraticBezierTo(18, 32.8, 21.2, 30.8),
        _stroke(ink, 0.7),
      );
  }

  // Powdered wig with side curls, firm mouth, high collar and jabot.
  static void _washington(ui.Canvas canvas, Color ink) {
    final wig = Path()
      ..moveTo(18, 5)
      ..cubicTo(28, 5, 31, 13, 29, 20)
      ..cubicTo(33, 23, 32, 29, 29, 30)
      ..cubicTo(31, 34, 27, 37, 24, 34)
      ..lineTo(12, 34)
      ..cubicTo(9, 37, 5, 34, 7, 30)
      ..cubicTo(4, 29, 3, 23, 7, 20)
      ..cubicTo(5, 13, 8, 5, 18, 5)
      ..close();
    final face = Path()
      ..moveTo(18, 11)
      ..cubicTo(24, 11, 25.5, 15, 25, 21)
      ..cubicTo(25, 29, 22, 35, 18, 35)
      ..cubicTo(14, 35, 11, 29, 11, 21)
      ..cubicTo(10.5, 15, 12, 11, 18, 11)
      ..close();
    final coat = Path()
      ..moveTo(0, 50)
      ..quadraticBezierTo(3, 39, 13, 37)
      ..lineTo(18, 50)
      ..lineTo(23, 37)
      ..quadraticBezierTo(33, 39, 36, 50)
      ..close();
    canvas
      ..drawPath(coat, _fill(ink, 0.75))
      ..drawPath(wig, _fill(ink, 0.22))
      ..drawPath(wig, _stroke(ink, 0.8))
      ..drawCircle(const Offset(8.6, 27), 2.6, _stroke(ink, 0.6))
      ..drawCircle(const Offset(27.4, 27), 2.6, _stroke(ink, 0.6))
      ..drawPath(face, _fill(const Color(0xFFFFFFFF), 0.7))
      ..drawPath(face, _fill(ink, 0.1))
      ..drawPath(face, _stroke(ink, 0.8));
    // Jabot frills.
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromLTWH(14 + i * 0.4, 36 + i * 3.2, 8 - i * 0.8, 4),
        0,
        math.pi,
        false,
        _stroke(ink, 0.7),
      );
    }
    canvas
      ..drawLine(
        const Offset(13, 18),
        const Offset(16.6, 17.6),
        _stroke(ink, 0.9),
      )
      ..drawLine(
        const Offset(19.4, 17.6),
        const Offset(23, 18),
        _stroke(ink, 0.9),
      )
      ..drawCircle(const Offset(14.9, 20.2), 0.9, _fill(ink, 0.95))
      ..drawCircle(const Offset(21.1, 20.2), 0.9, _fill(ink, 0.95))
      ..drawPath(
        Path()
          ..moveTo(18.4, 19)
          ..lineTo(19.2, 25.4)
          ..lineTo(17, 26),
        _stroke(ink, 0.8),
      )
      ..drawLine(
        const Offset(14.8, 29.4),
        const Offset(21.2, 29.4),
        _stroke(ink, 0.9),
      )
      ..drawLine(
        const Offset(16.6, 32),
        const Offset(19.4, 32),
        _stroke(ink, 0.5),
      );
  }
}
