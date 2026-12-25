import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/alerts_reminders/domain/alert_models.dart';
import 'package:hisaab/features/alerts_reminders/domain/spending_warnings.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:parser_core/parser_core.dart';

LedgerTx _tx(
  int id,
  DateTime at, {
  int minor = 49900,
  String ref = 'r',
  Category category = Category.food,
}) =>
    LedgerTx(
      id: id,
      amountMinor: minor,
      currency: 'INR',
      type: TransactionType.debit,
      bankName: 'Demo Bank',
      accountKind: AccountKind.account,
      channel: Channel.upi,
      merchant: 'Demo Cafe',
      referenceNumber: '$ref$id',
      timestamp: at.millisecondsSinceEpoch,
      hasExplicitTime: true,
      category: category,
      transactionHash: '$id',
      confidence: 1,
      needsReview: false,
      createdAt: at.millisecondsSinceEpoch,
    );

void main() {
  const settings = AlertSettings();
  final at = DateTime.utc(2026, 11, 20, 8);

  test('same payee and amount minutes apart warns once (FR-21-37)', () {
    final rows = [_tx(1, at), _tx(2, at.add(const Duration(minutes: 3)))];
    List<AlertDecision> run(Set<String> alerted) =>
        SpendingWarnings.doubleCharges(
          txs: rows,
          nowMs: at.millisecondsSinceEpoch + 3600000,
          settings: settings,
          alerted: alerted,
        );
    expect(run({}).single.key, 'double:2');
    expect(run({'double:2'}), isEmpty);
  });

  test('an hour apart is not a double charge (FR-21-37)', () {
    final out = SpendingWarnings.doubleCharges(
      txs: [_tx(1, at), _tx(2, at.add(const Duration(hours: 1)))],
      nowMs: at.millisecondsSinceEpoch + 3600000,
      settings: settings,
      alerted: {},
    );
    expect(out, isEmpty);
  });

  test('a category well above its usual month warns (FR-21-38)', () {
    List<AlertDecision> run(int now) => SpendingWarnings.spikes(
          txs: [
            _tx(1, DateTime.utc(2026, 8, 5), minor: 300000),
            _tx(2, DateTime.utc(2026, 9, 5), minor: 300000),
            _tx(3, DateTime.utc(2026, 10, 5), minor: 300000),
            _tx(4, DateTime.utc(2026, 11, 5), minor: now),
          ],
          today: DateTime.utc(2026, 11, 20),
          settings: settings,
          alerted: {},
        );
    expect(run(600000).single.key, 'spike:2026-11:food');
    expect(run(400000), isEmpty);
  });
}
