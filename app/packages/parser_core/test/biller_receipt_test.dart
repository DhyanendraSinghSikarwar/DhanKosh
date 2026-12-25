import 'package:parser_core/parser_core.dart';
import 'package:test/test.dart';

final int _at = DateTime.utc(2026, 8, 16, 2).millisecondsSinceEpoch;
const _premium = 'Dear Mr. Test User, we have received the premium of '
    'Rs. 1,408.44 for your Axis Max Life policy 100000001. Please click '
    'http://example.invalid/x to view the receipt';
const _debit = 'Test User payment of Rs.1407.88 for your Axis Max Life '
    'policy no. 100000001 has been successfully debited on Aug 16, 2026. '
    'Team Policybazaar';
const _jio = 'Payment of Rs. 706.82 has been received on 15-Aug-26\n'
    'Jio Number : 9000000000\nPayment Mode : UPI Payments';

void main() {
  test('receipts from billers are payments (FR-06-38)', () {
    for (final (sender, body, minor, payee) in [
      ('VA-AXMAXT-S', _premium, 140844, 'Axis Max Life'),
      ('JX-POLBAZ-S', _debit, 140788, 'Axis Max Life'),
      ('JM-JioPay-S', _jio, 70682, 'Jio'),
    ]) {
      final t = parse(Source.sms, sender, body, _at).transaction!;
      expect(
        (t.type, t.amountMinor, t.merchant),
        (TransactionType.debit, minor, payee),
      );
    }
  });

  test('a SIP purchase naming its folio is read (FR-05-24)', () {
    final o = parseMfOrder(
      'Dear Investor, Your SIP Purchase of Rs.499.98 in Folio 10000000 in RF '
          'Hybrid Aggressive Plan DP Growth for 16.393 units has been processed '
          'for NAV of Rs.30.5 on 12-Aug-26',
      null,
      'AD-IPRUMF-S',
      _at,
    )!;
    expect(o.amountMinor, 49998);
    expect(o.units, 16.393);
    expect(o.schemeName, 'RF Hybrid Aggressive Plan DP Growth');
  });
}
