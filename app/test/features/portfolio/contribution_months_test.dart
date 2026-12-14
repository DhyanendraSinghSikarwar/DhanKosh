// FR-16-45: contributions listed month by month in the holding sheet.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/app/di/phase3_providers.dart';
import 'package:hisaab/features/portfolio/data/holding_repository_impl.dart';
import 'package:hisaab/features/portfolio/domain/holding_repository.dart';
import 'package:hisaab/features/portfolio/presentation/contribution_months.dart';

import '../../support/test_env.dart';

void main() {
  test('label turns 2026-09 into Sep 2026', () {
    expect(ContributionMonths.label('2026-09'), 'Sep 2026');
    expect(ContributionMonths.label('bad'), 'bad');
  });

  testWidgets('months and their total are shown', (t) async {
    final env = TestEnv();
    addTearDown(env.close);
    final repo = HoldingRepositoryImpl(env.db);
    await t.runAsync(() async {
      for (final (i, m) in ['2026-08', '2026-09', '2026-09'].indexed) {
        await repo.recordNpsContribution(
          NpsContributionEntry(
            identifier: 'NPS:1156',
            name: 'NPS ••1156',
            amountMinor: 100000,
            at: 1000 + i,
            key: 'k$i',
            month: m,
          ),
        );
      }
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [holdingRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: ContributionMonths(identifier: 'NPS:1156')),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Sep 2026'), findsOneWidget);
    expect(find.text('Aug 2026'), findsOneWidget);
    expect(find.text('₹2,000'), findsOneWidget);
    expect(find.text('₹3,000'), findsOneWidget);
  });
}
