// FR-08-35: cash quick entry.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/features/transactions_ledger/presentation/cash_quick_screen.dart';

import '../../support/test_env.dart';
import '../../support/ui_harness.dart';

void main() {
  late TestEnv env;
  setUp(() => env = TestEnv());
  tearDown(() => env.close());

  testWidgets('amount and one tap saves a cash spend (FR-08-35)', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          transactionRepositoryProvider.overrideWithValue(env.txs),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, __) => const CashQuickScreen()),
              GoRoute(
                path: '/transactions',
                builder: (_, __) => const SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('cash_food')));
    await settle(t);
    expect(await env.count('transactions'), 0);
    await t.enterText(find.byKey(const Key('cash_amount')), '120');
    await t.tap(find.byKey(const Key('cash_food')));
    await settle(t);
    expect(await env.count('transactions'), 1);
    await teardownApp(t);
  });
}
