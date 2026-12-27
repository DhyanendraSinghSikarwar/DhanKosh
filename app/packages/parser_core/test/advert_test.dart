// FR-38-17: adverts are not payments.
import 'package:parser_core/parser_core.dart';
import 'package:test/test.dart';

void main() {
  const ads = [
    'Turn pocket change into SIP \u{1F4B0}\nInvest ₹10 Daily in Mutual Funds '
        'and begin your wealth journey!',
    'Turn ₹50/day into ₹18,806*! \u{1F4B0}\nSet up Daily Deposit to maximize '
        'your savings with assured 6% returns. Start saving now. *T&C Apply',
    'Get up to Rs 500 cashback on your next recharge. Recharge now!',
    'Flat ₹100 off on orders above ₹499. Order now',
  ];
  const real = [
    'Paid ₹50 to Swiggy. You won a scratch card, claim your reward',
    'Rs.500 debited from A/c XX1234 for UPI. T&C apply',
    'You received ₹250 from A Kumar',
    '₹120 to Metro Card',
    'Alert: debit of Rs 1200.00 from A/c XX1234. Avl Bal Rs 5000. T&C apply',
    'Txn of Rs.850.00 done on Bank Card XX4321 at SHOP. Earn reward points',
    'Rs.500.00 used on your Card ending 1234 at SHOP. Get cashback offers',
    'Payment of Rs 120 to A Kumar via UPI. You have won a scratch card reward',
  ];

  test('adverts are dropped (FR-38-17)', () {
    for (final b in ads) {
      expect(GenericExtractor.isAdvert('PhonePe', b), isTrue, reason: b);
      expect(GenericExtractor.readLoose('PhonePe', b), isNull, reason: b);
    }
    expect(GenericExtractor.isAdvert('VM-SHOPXX-P', real[3]), isTrue);
  });

  test('payments stay, even with an offer under them (FR-38-17)', () {
    for (final b in real) {
      expect(GenericExtractor.isAdvert('PhonePe', b), isFalse, reason: b);
    }
  });
}
