// FR-28-32: coloured or simple category icons.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/transactions_ledger/presentation/ledger_category_style.dart';
import 'package:parser_core/parser_core.dart' show Category;

void main() {
  Future<({IconData icon, Color color})> styleIn(
    WidgetTester tester, {
    required bool colored,
  }) async {
    late ({IconData icon, Color color}) got;
    await tester.pumpWidget(
      MaterialApp(
        home: CategoryIconStyleScope(
          colored: colored,
          child: Builder(
            builder: (c) {
              got = categoryStyleOf(c, Category.food);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return got;
  }

  testWidgets('coloured keeps the tint, simple uses one neutral tone',
      (tester) async {
    final coloured = await styleIn(tester, colored: true);
    final simple = await styleIn(tester, colored: false);
    expect(simple.icon, coloured.icon);
    expect(simple.color, isNot(coloured.color));
  });
}
