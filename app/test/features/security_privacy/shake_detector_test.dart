// FR-25-27: a shake is several strong readings close together, not a bump.
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/security_privacy/domain/shake_detector.dart';

void main() {
  const strong = 32.0; // about 3.3 g on one axis
  const rest = 9.8;

  test('three strong readings inside a second are a shake', () {
    final d = ShakeDetector();
    expect(d.add(strong, 0, 0, 0), isFalse);
    expect(d.add(-strong, 0, 0, 200), isFalse);
    expect(d.add(strong, 0, 0, 400), isTrue);
  });

  test('one bump, or a phone at rest, is not a shake', () {
    final d = ShakeDetector();
    expect(d.add(0, 0, rest, 0), isFalse);
    expect(d.add(strong, 0, 0, 100), isFalse);
    expect(d.add(0, 0, rest, 300), isFalse);
    expect(d.add(0, 0, rest, 5000), isFalse);
  });

  test('spikes spread over more than the window do not add up', () {
    final d = ShakeDetector();
    expect(d.add(strong, 0, 0, 0), isFalse);
    expect(d.add(strong, 0, 0, 600), isFalse);
    expect(d.add(strong, 0, 0, 1300), isFalse);
  });

  test('readings in the same instant count once', () {
    final d = ShakeDetector();
    expect(d.add(strong, 0, 0, 0), isFalse);
    expect(d.add(strong, 0, 0, 20), isFalse);
    expect(d.add(strong, 0, 0, 40), isFalse);
  });

  test('a shake is not reported twice in a row', () {
    final d = ShakeDetector()
      ..add(strong, 0, 0, 0)
      ..add(strong, 0, 0, 200);
    expect(d.add(strong, 0, 0, 400), isTrue);
    expect(d.add(strong, 0, 0, 600), isFalse);
    expect(d.add(strong, 0, 0, 800), isFalse);
    expect(d.add(strong, 0, 0, 1000), isFalse);
  });
}
