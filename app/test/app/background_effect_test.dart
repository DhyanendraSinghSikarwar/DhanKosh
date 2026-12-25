import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/app/theme/app_theme.dart';
import 'package:hisaab/app/theme/backdrop.dart';
import 'package:hisaab/app/theme/background_effect_layer.dart';
import 'package:hisaab/features/theming_customisation/domain/appearance.dart';

Widget _app(BackgroundEffect e, {bool still = false, bool black = false}) =>
    MaterialApp(
      theme: AppTheme.build(
        PaletteId.mint,
        Brightness.dark,
        pureBlack: black,
        backdrop: true,
        effect: e,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: child!,
      ),
      home: const Backdrop(child: SizedBox.expand()),
    );

void main() {
  for (final e in BackgroundEffect.values.skip(1)) {
    testWidgets('${e.name} draws and moves (FR-28-33)', (tester) async {
      await tester.pumpWidget(_app(e, black: true));
      await tester.pump(const Duration(seconds: 9));
      expect(find.byKey(Key('effect-${e.name}')), findsWidgets);
      expect(tester.hasRunningAnimations, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('keeps moving when the phone turns animations off (FR-28-35)',
      (tester) async {
    await tester.pumpWidget(_app(BackgroundEffect.snowfall, still: true));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('effect-snowfall')), findsWidgets);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('only the inner of two backdrops moves (FR-28-37)',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(
          PaletteId.mint,
          Brightness.dark,
          backdrop: true,
          effect: BackgroundEffect.snowfall,
        ),
        home: const Backdrop(child: Backdrop(child: SizedBox.expand())),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final layers = tester
        .widgetList<BackgroundEffectLayer>(find.byType(BackgroundEffectLayer))
        .toList();
    expect(layers.where((l) => l.motion), hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('none adds no layer (FR-28-33)', (tester) async {
    await tester.pumpWidget(_app(BackgroundEffect.none));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('effect-none')), findsNothing);
  });

  test('unknown stored name means none (FR-28-33)', () {
    expect(BackgroundEffect.parse('lava'), BackgroundEffect.none);
  });
}
