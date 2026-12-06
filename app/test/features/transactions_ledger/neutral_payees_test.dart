// FR-08-32: payees that are neither spend nor income.
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/transactions_ledger/domain/neutral_payees.dart';
import 'package:parser_core/parser_core.dart';

import '../../support/parsed.dart';
import '../../support/test_env.dart';

void main() {
  group('matching', () {
    test('a name of two words matches in any case, with a title', () {
      final e = {NeutralPayees.keyOf('Priya Sharma')};
      expect(NeutralPayees.matches(e, 'PRIYA SHARMA', null), isTrue);
      expect(NeutralPayees.matches(e, 'Mrs. Priya Sharma', null), isTrue);
      expect(NeutralPayees.matches(e, 'Priya Mart', null), isFalse);
      expect(NeutralPayees.matches(e, 'Sharma Priya Devi', null), isTrue);
    });

    test('one word matches only a payee named exactly that', () {
      final e = {NeutralPayees.keyOf('Priya')};
      expect(NeutralPayees.matches(e, 'Priya', null), isTrue);
      expect(NeutralPayees.matches(e, 'Priya Stores', null), isFalse);
    });

    test('a UPI id matches the payee id', () {
      final e = {NeutralPayees.keyOf('priya@okaxis')};
      expect(NeutralPayees.matches(e, 'Someone', 'priya@okaxis'), isTrue);
      expect(NeutralPayees.matches(e, 'Someone', 'other@okaxis'), isFalse);
    });
  });

  group('ledger', () {
    late TestEnv env;
    setUp(() => env = TestEnv());
    tearDown(() => env.close());

    Future<Map<String, Object?>> row(String ref) async => (await env.db
            .customSelect(
              'SELECT type, category, note, transfer_dir d FROM transactions '
              "WHERE reference_number = '$ref'",
            )
            .get())
        .single
        .data;

    test('money sent to and back from a listed payee is not spend or income',
        () async {
      await env.txs.markPayeeNeutral('Priya Sharma');
      await env.ingest(
        parsed(
          merchant: 'PRIYA SHARMA',
          amountMinor: 500000,
          ref: 'OUT00000001',
          category: Category.other,
        ),
      );
      await env.ingest(
        parsed(
          merchant: 'Priya Sharma',
          type: TransactionType.credit,
          amountMinor: 500000,
          ref: 'IN000000001',
          time: t0 + hour,
          category: Category.other,
        ),
      );
      final out = await row('OUT00000001');
      final back = await row('IN000000001');
      expect(out['type'], 'TRANSFER');
      expect(out['d'], -1);
      expect(back['type'], 'TRANSFER');
      expect(back['d'], 1);
      expect(out['note'], neutralPayeeNote);
      final t = await env.txs
          .watchTotals(fromMs: t0 - 24 * hour, toMs: t0 + 24 * hour)
          .first;
      expect(t.spentMinor, 0);
    });

    test('adding a payee updates earlier payments; removing restores them',
        () async {
      await env.ingest(
        parsed(
          merchant: 'Rahul Verma',
          amountMinor: 120000,
          ref: 'EARLIER0001',
          category: Category.other,
        ),
      );
      expect(await env.txs.markPayeeNeutral('Rahul Verma'), 1);
      expect((await row('EARLIER0001'))['type'], 'TRANSFER');
      expect(await env.txs.unmarkPayeeNeutral('Rahul Verma'), 1);
      final back = await row('EARLIER0001');
      expect(back['type'], 'DEBIT');
      expect(back['note'], isNull);
    });

    test('the balance still moves for a listed payee', () async {
      await env.txs.markPayeeNeutral('Priya Sharma');
      await env.ingest(
        parsed(
          merchant: 'Priya Sharma',
          amountMinor: 100,
          ref: 'SEED0000001',
          balance: 1000000,
          time: t0 - 2 * hour,
        ),
      );
      await env.ingest(
        parsed(
          merchant: 'Priya Sharma',
          amountMinor: 300000,
          ref: 'OUT00000002',
        ),
      );
      final all = await env.accounts
          .watchWithActivity(monthStartMs: 0, monthEndMs: t0 + 400 * hour)
          .first;
      expect(all.single.currentBalanceMinor, 700000);
    });

    test('an unrelated payee is still spend', () async {
      await env.txs.markPayeeNeutral('Priya Sharma');
      await env.ingest(
        parsed(ref: 'SW000000001'),
      );
      expect((await row('SW000000001'))['type'], 'DEBIT');
    });
  });
}
