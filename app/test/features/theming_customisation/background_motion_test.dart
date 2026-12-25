// FR-28-35: the user can hold the moving background still.
import 'package:flutter/material.dart';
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
}
