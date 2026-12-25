// FR-28-35: the user can hold the moving background still.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/app/theme/background_effect_layer.dart';
import 'package:hisaab/features/theming_customisation/domain/appearance.dart';

void main() {
  testWidgets('motion off stops the ticker, on starts it (FR-28-35)',
      (t) async {
    Widget layer({required bool motion}) => Directionality(
          textDirection: TextDirection.ltr,
          child: BackgroundEffectLayer(
            effect: BackgroundEffect.snowfall,
            dark: true,
            accent: Colors.teal,
            motion: motion,
          ),
        );
    await t.pumpWidget(layer(motion: true));
    await t.pump(const Duration(seconds: 1));
    expect(t.binding.hasScheduledFrame, isTrue);
    await t.pumpWidget(layer(motion: false));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
    await t.pumpWidget(layer(motion: true));
    await t.pump();
    expect(t.binding.hasScheduledFrame, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
      'every effect moves even with phone animations off '
      '(FR-28-35, FR-28-36)', (t) async {
    for (final effect in BackgroundEffect.values) {
      if (effect == BackgroundEffect.none) continue;
      final key = GlobalKey();
      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: key,
              child: BackgroundEffectLayer(
                key: ValueKey(effect),
                effect: effect,
                dark: true,
                accent: Colors.teal,
              ),
            ),
          ),
        ),
      );
      Future<List<int>> frame() async => (await t.runAsync(() async {
            final box = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await box.toImage();
            final data = await image.toByteData();
            image.dispose();
            return data!.buffer.asUint8List().toList();
          }))!;
      await t.pump(const Duration(milliseconds: 100));
      final first = await frame();
      await t.pump(const Duration(seconds: 1));
      expect(await frame(), isNot(equals(first)), reason: effect.name);
      await t.pumpWidget(const SizedBox());
    }
  });
}
