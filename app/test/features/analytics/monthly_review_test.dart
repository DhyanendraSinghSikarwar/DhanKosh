import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/analytics/domain/civil_date.dart';
import 'package:hisaab/features/analytics/domain/monthly_review.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:parser_core/parser_core.dart';

LedgerTx _tx(int id, DateTime day, int minor, Category c) => LedgerTx(
      id: id,
      amountMinor: minor,
      currency: 'INR',
      type: TransactionType.debit,
      bankName: 'Demo Bank',
      accountKind: AccountKind.account,
      channel: Channel.upi,
      timestamp: epochMsOf(day) + 3600000,
      hasExplicitTime: true,
      category: c,
      transactionHash: '$id',
      confidence: 1,
      needsReview: false,
      createdAt: 0,
    );

void main() {
  test('one month with fees and the month before (FR-18-31)', () {
    final r = MonthlyReview.of(
      [
        _tx(1, DateTime.utc(2026, 11, 2), 50000, Category.food),
        _tx(2, DateTime.utc(2026, 11, 30), 11800, Category.fees),
        _tx(3, DateTime.utc(2026, 11, 5), 90000, Category.shopping),
        _tx(4, DateTime.utc(2026, 11, 6), 100, Category.transfer),
        _tx(5, DateTime.utc(2026, 10, 9), 70000, Category.food),
        _tx(6, DateTime.utc(2026, 12, 2), 99999, Category.food),
      ],
      DateTime.utc(2026, 11),
    );
    expect(r.spent, 151800);
    expect(r.previousSpent, 70000);
    expect(r.feesTotal, 11800);
    expect(r.biggest.map((t) => t.id), [3, 1, 2]);
    expect(r.categories.first.$1, Category.shopping);
    expect(r.kept, -151800);
    expect(r.isEmpty, isFalse);
  });
}
