import 'package:parser_core/parser_core.dart';
import 'package:test/test.dart';

void main() {
  group('IPO (FR-42-01)', () {
    IpoEvent? ipo(String body) => IpoParser.parse(body, 0);

    test('block, release and allotment', () {
      final blocked = ipo(
        'Rs.14,985.00 blocked in your A/c XX1234 for Demo Tech IPO.',
      )!;
      expect(blocked.stage, IpoStage.applied);
      expect(blocked.amountMinor, 1498500);
      expect(blocked.company, 'Demo Tech');

      final released = ipo('ASBA: INR 14985 unblocked in A/c XX1234.')!;
      expect(released.stage, IpoStage.released);
      expect(released.company, isNull);

      final got = ipo(
        'Congratulations! You have been allotted 15 shares of Demo Tech '
        'Limited in the IPO.',
      )!;
      expect(got.stage, IpoStage.allotted);
      expect(got.shares, 15);

      expect(
        ipo('You have not been allotted shares in the IPO of Demo Tech.')!
            .stage,
        IpoStage.notAllotted,
      );
    });

    test('adverts and future promises are ignored', () {
      expect(ipo('Apply for the Demo Tech IPO today!'), isNull);
      expect(ipo('Demo Tech IPO: shares will be allotted on Monday.'), isNull);
      expect(ipo('Rs.500 blocked on your card.'), isNull);
    });
  });

  group('Insurance (FR-42-02)', () {
    test('premium reminder with cover and due date', () {
      final n = InsuranceParser.parse(
        'Premium of Rs.12,500 for your health policy no. P/161/1234567 is due '
            'on 15-Mar-2027. Sum insured Rs.5,00,000.',
        'VM-STARHL',
        0,
      )!;
      expect(n.insurer, 'Star Health');
      expect(n.policyLast4, '4567');
      expect(n.kind, PolicyKind.health);
      expect(n.premiumMinor, 1250000);
      expect(n.sumInsuredMinor, 50000000);
      expect(n.dueDate, const CivilDate(2027, 3, 15));
    });

    test('needs an insurer and a policy number', () {
      expect(
        InsuranceParser.parse(
          'Buy a health cover of Rs.5,00,000',
          'VM-STARHL',
          0,
        ),
        isNull,
      );
      expect(
        InsuranceParser.parse(
          'Policy no 99887766: premium Rs.100',
          'VM-SHOPXY',
          0,
        ),
        isNull,
      );
    });
  });
}
