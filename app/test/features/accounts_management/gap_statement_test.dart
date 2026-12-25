// FR-13-30: a statement settles the gaps up to its last day.
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/accounts_management/domain/account.dart';
import 'package:hisaab/features/accounts_management/domain/account_admin_repository.dart';
import 'package:hisaab/features/accounts_management/domain/untracked_gap_service.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:mocktail/mocktail.dart';
import 'package:parser_core/parser_core.dart';

import '../../support/fake_ledger.dart';
import '../../support/test_env.dart';

class _Accounts extends Mock implements AccountAdminRepository {}

const int _day = 86400000;
const _now = 1790310600000;

LedgerTx _tx(int id, int at, int balance) => LedgerTx(
      id: id,
      amountMinor: 10000,
      currency: 'INR',
      type: TransactionType.debit,
      bankName: 'HDFC Bank',
      accountKind: AccountKind.account,
      channel: Channel.upi,
      timestamp: at,
      hasExplicitTime: true,
      category: Category.other,
      transactionHash: 'h$id',
      confidence: 1,
      needsReview: false,
      createdAt: at,
      accountId: 1,
      balanceMinor: balance,
      inrMinor: 10000,
    );

void main() {
  test('gaps up to the statement are silent, later ones stay (FR-13-30)',
      () async {
    final env = TestEnv();
    addTearDown(env.close);
    final accounts = _Accounts();
    when(accounts.all).thenAnswer(
      (_) async => const [
        Account(
          id: 1,
          bankName: 'HDFC Bank',
          last4: '1234',
          kind: AccountKind.account,
          createdAt: 0,
        ),
      ],
    );
    // Two gaps: one 9 days ago, one 1 day ago.
    final ledger = FakeTxRepo([
      _tx(1, _now - 10 * _day, 1000000),
      _tx(2, _now - 9 * _day, 500000),
      _tx(3, _now - _day, 100000),
    ]);
    final service = UntrackedGapService(
      accounts: accounts,
      transactions: ledger,
      settings: env.settings,
      now: () => _now,
    );
    expect(await service.openGaps(), hasLength(2));
    ledger.coveredUntil['1234'] = _now - 5 * _day;
    final left = await service.openGaps();
    expect(left.single.toTime, _now - _day);
  });
}
