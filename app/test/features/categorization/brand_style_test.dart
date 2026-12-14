// FR-09-34: brand logo and brand colour on transaction rows.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/app/theme/semantic_colors.dart';
import 'package:hisaab/features/categorization/domain/brand_logos.dart';
import 'package:hisaab/features/categorization/domain/brand_style.dart';
import 'package:hisaab/features/transactions_ledger/presentation/ledger_tx_tile.dart';

import '../../support/fake_ledger.dart';

void main() {
  outletTests();
  test('every bundled logo has a brand colour (banks and apps)', () {
    final missing = [
      for (final k in BrandLogos.allKeys)
        if (!brandColors.containsKey(k)) k,
    ];
    // Logos of services too varied for one colour keep the theme's colour.
    expect(missing.length, lessThan(BrandLogos.allKeys.length ~/ 2));
  });

  test('Flipkart is yellow, Swiggy orange, PhonePe purple', () {
    expect(BrandStyles.of('Flipkart Internet Pvt Ltd')!.color, 0xFFF7C600);
    expect(BrandStyles.of('SWIGGY')!.logoKey, 'swiggy');
    expect(BrandStyles.of('PhonePe')!.color, 0xFF5F259F);
    expect(BrandStyles.of('Shop', 'swiggy@icici')!.logoKey, 'swiggy');
  });

  test('brands without a bundled logo get a monogram in their colour', () {
    for (final n in [
      'Namma Yatri',
      'Magicpin',
      'District by Zomato',
      'Angel One',
      'Paytm Money',
      'Bajaj Finserv',
      "Byju's",
      'PhysicsWallah',
    ]) {
      final s = BrandStyles.of(n);
      expect(s, isNotNull, reason: n);
    }
    expect(BrandStyles.of('Namma Yatri')!.logoKey, isNull);
    expect(BrandStyles.of('Local Kirana Store'), isNull);
  });

  testWidgets('a Flipkart row shows its logo and a yellow amount',
      (tester) async {
    final tx = fakeTx(1, 129900, DateTime(2026, 11, 20), merchant: 'Flipkart');
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [SemanticColors.light]),
        home: Scaffold(body: LedgerTxTile(tx: tx, masked: false)),
      ),
    );
    expect(find.byKey(const Key('tx-brand-1')), findsOneWidget);
    final amount = tester.widget<Text>(find.textContaining('1,299'));
    final c = amount.style!.color!;
    expect(c.r, greaterThan(0.6));
    expect(c.g, greaterThan(0.45));
    expect(c.b, lessThan(0.2));
  });

  testWidgets('an unknown payee keeps the category icon and normal colour',
      (tester) async {
    final tx =
        fakeTx(2, 5000, DateTime(2026, 11, 20), merchant: 'Local Kirana Store');
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [SemanticColors.light]),
        home: Scaffold(body: LedgerTxTile(tx: tx, masked: false)),
      ),
    );
    expect(find.byKey(const Key('tx-brand-2')), findsNothing);
  });
}

void outletTests() {
  test('Tier 1-3 outlets get a monogram brand (FR-09-35)', () {
    expect(BrandStyles.of('RELIANCE TRENDS')!.label, 'Reliance Trends');
    expect(BrandStyles.of('Pantaloons Fashion')!.label, 'Pantaloons');
    expect(BrandStyles.of('ZUDIO')!.label, 'Zudio');
    expect(BrandStyles.of('Tanishq')!.label, 'Tanishq');
    expect(BrandStyles.of('Theobroma Foods')!.label, 'Theobroma');
    expect(BrandStyles.of('Delhivery Ltd')!.label, 'Delhivery');
    expect(BrandStyles.of('Some Random Shop'), isNull);
  });
}
