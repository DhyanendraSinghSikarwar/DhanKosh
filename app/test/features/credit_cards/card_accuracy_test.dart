import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/credit_cards/domain/card_day.dart';
import 'package:hisaab/features/credit_cards/domain/card_models.dart';
import 'package:hisaab/features/credit_cards/domain/card_position.dart';
import 'package:parser_core/parser_core.dart' show TransactionType;

final int _stmt = CardDay.fromYmd(2026, 11, 5);
final int _due = CardDay.fromYmd(2026, 11, 24);
final int _today = CardDay.fromYmd(2026, 11, 12);
int _at(int day) => CardDay.startMs(day) + 3600000;

CardRow _bill({int? statementDay, int? dueDay, int total = 1234500}) => CardRow(
      source: CardDueSource.sms,
      receivedAt: _at(statementDay ?? _stmt),
      processedAt: _at(statementDay ?? _stmt),
      totalDueMinor: total,
      minDueMinor: 62000,
      dueEpochDay: dueDay ?? _due,
      statementEpochDay: statementDay,
      creditLimitMinor: 10000000,
    );

CardPosition _position({
  List<CardRow>? rows,
  List<CardFlow> flow = const [],
  List<BankDebit> debits = const [],
}) =>
    cardPosition(
      rows: rows ?? [_bill(statementDay: _stmt)],
      override: null,
      available: null,
      flow: flow,
      today: _today,
      debits: debits,
    );

CardLimit _card(CardPosition p, {bool paid = false}) => CardLimit(
      id: 1,
      name: 'Demo',
      bankName: 'Demo Bank',
      last4: '0000',
      position: p,
      paid: paid,
    );

void main() {
  test(
      'spends after the statement are unbilled and use the limit '
      '(FR-14-35, FR-14-36)', () {
    final c = _card(
      _position(
        flow: [CardFlow(_at(_stmt + 2), TransactionType.debit, 300000)],
      ),
    );
    expect(c.billedMinor, 1234500);
    expect(c.unbilledMinor, 300000);
    expect(c.totalOwedMinor, 1534500);
    expect(c.limitLeftMinor, 10000000 - 1534500);
  });

  test('a matching bank debit pays the bill (FR-14-34)', () {
    final full = _position(
      debits: [BankDebit(_at(_stmt + 3), 1234500, 9)],
    );
    expect(full.billedMinor, 0);
    final min = _position(debits: [BankDebit(_at(_stmt + 3), 62000, 9)]);
    expect(min.billedMinor, 1234500 - 62000);
    final other = _position(debits: [BankDebit(_at(_stmt + 3), 50000, 9)]);
    expect(other.billedMinor, 1234500);
  });

  test('marked paid leaves only unbilled owed (FR-14-35)', () {
    final c = _card(
      _position(
        flow: [CardFlow(_at(_stmt + 2), TransactionType.debit, 300000)],
      ),
      paid: true,
    );
    expect(c.owedMinor, 0);
    expect(c.totalOwedMinor, 300000);
  });

  test('an undated notice uses the usual statement day (FR-14-33)', () {
    final prev = CardDay.fromYmd(2026, 10, 3);
    final rows = withStatementDays([
      _bill(statementDay: prev, dueDay: prev + 19),
      _bill(dueDay: CardDay.fromYmd(2026, 11, 24)),
    ]);
    expect(rows.last.statementEpochDay, CardDay.fromYmd(2026, 11, 3));
  });

  test('next statement date follows the usual day (FR-14-38)', () {
    expect(CardDay.nextWithDom(5, _today), CardDay.fromYmd(2026, 12, 5));
    expect(CardDay.nextWithDom(20, _today), CardDay.fromYmd(2026, 11, 20));
  });
}
