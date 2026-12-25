import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/app/di/refund_providers.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:hisaab/features/transactions_ledger/domain/refund_match.dart';
import 'package:hisaab/features/transactions_ledger/presentation/refund_review_screen.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:parser_core/parser_core.dart';

LedgerTx _tx(int id, TransactionType type) => LedgerTx(
      id: id,
      amountMinor: 129900,
      currency: 'INR',
      type: type,
      bankName: 'Demo Bank',
      accountKind: AccountKind.account,
      channel: Channel.upi,
      merchant: 'Demo Store',
      timestamp: 0,
      hasExplicitTime: true,
      category: Category.shopping,
      transactionHash: '$id',
      confidence: 1,
      needsReview: false,
      createdAt: 0,
    );

void main() {
  testWidgets('nothing is removed until the user says yes (FR-08-34)',
      (tester) async {
    final pair = (
      spend: _tx(1, TransactionType.debit),
      refund: _tx(2, TransactionType.credit),
    );
    final answers = <bool>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          refundPairsProvider.overrideWith((ref) => Stream.value([pair])),
          hideAmountsProvider.overrideWith((ref) => Stream.value(false)),
          refundAnswerProvider.overrideWithValue(
            (p, {required match}) async => answers.add(match),
          ),
        ],
        child: const MaterialApp(home: RefundReviewScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Demo Store'), findsNWidgets(2));
    expect(answers, isEmpty);
    await tester.tap(find.byKey(const Key('refund_yes')));
    await tester.tap(find.byKey(const Key('refund_no')));
    expect(answers, [true, false]);
  });
}
