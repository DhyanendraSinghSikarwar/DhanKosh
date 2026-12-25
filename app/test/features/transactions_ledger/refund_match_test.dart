import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/analytics/domain/ledger_math.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:hisaab/features/transactions_ledger/domain/refund_match.dart';
import 'package:parser_core/parser_core.dart';

LedgerTx _tx(
  int id,
  int day,
  TransactionType type, {
  int minor = 129900,
  String? merchant = 'Demo Store',
  Category category = Category.shopping,
  bool excluded = false,
}) =>
    LedgerTx(
      id: id,
      amountMinor: minor,
      currency: 'INR',
      type: type,
      bankName: 'Demo Bank',
      accountKind: AccountKind.account,
      channel: Channel.upi,
      merchant: merchant,
      timestamp: DateTime.utc(2026, 11, day).millisecondsSinceEpoch,
      hasExplicitTime: true,
      category: category,
      transactionHash: '$id',
      confidence: 1,
      needsReview: false,
      createdAt: 0,
      excluded: excluded,
    );

void main() {
  const debit = TransactionType.debit;
  const credit = TransactionType.credit;

  test('a refund is paired with the spend of the same payee (FR-08-33)', () {
    final rows = [
      _tx(1, 2, debit),
      _tx(2, 3, debit, merchant: 'Other Shop'),
      _tx(3, 9, credit, category: Category.refund),
    ];
    final pair = RefundMatcher.find(rows).single;
    expect((pair.spend.id, pair.refund.id), (1, 3));
    // Saying no offers the next spend of that amount.
    final next = RefundMatcher.find(rows, rejected: {'1:3'}).single;
    expect(next.spend.id, 2);
    expect(RefundMatcher.find(rows, rejected: {'1:3', '2:3'}), isEmpty);
  });

  test('part refunds and unrelated credits are not offered (FR-08-33)', () {
    expect(
      RefundMatcher.find([
        _tx(1, 2, debit),
        _tx(2, 9, credit, minor: 50000, category: Category.refund),
        _tx(3, 9, credit, merchant: 'Employer', category: Category.income),
        _tx(4, 1, credit, category: Category.refund),
      ]),
      isEmpty,
    );
  });

  test('left-out rows count in no analysis figure (FR-08-34)', () {
    final rows = [
      _tx(1, 2, debit, excluded: true),
      _tx(2, 3, credit, category: Category.refund, excluded: true),
    ];
    expect(LedgerMath.byCategory(rows), isEmpty);
    expect(LedgerMath.income(rows), 0);
    expect(LedgerMath.spent(rows), 0);
  });
}
