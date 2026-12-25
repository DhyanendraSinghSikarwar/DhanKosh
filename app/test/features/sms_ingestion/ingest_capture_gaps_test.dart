// FR-16-19..21 MF orders and NPS contributions, FR-13 deposit and FR-15-13
// loan status messages recorded by the ingest pipeline.
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/portfolio/data/holding_repository_impl.dart';
import 'package:hisaab/features/portfolio/domain/asset_class.dart';
import 'package:hisaab/features/portfolio/domain/holding.dart';
import 'package:hisaab/features/portfolio/domain/holding_repository.dart';
import 'package:hisaab/features/sms_ingestion/domain/entities/inbox_sms.dart';
import 'package:hisaab/features/sms_ingestion/domain/usecases/ingest_message.dart';
import 'package:hisaab/features/statement_import/data/statement_account_store_impl.dart';
import 'package:hisaab/features/statement_import/domain/usecases/apply_statement_accounts.dart';
import 'package:parser_core/parser_core.dart' show AccountKind, Source;

import '../../support/test_env.dart';

void main() {
  late TestEnv env;
  late IngestMessage ingest;
  late HoldingRepositoryImpl holdings;
  final t0 = DateTime(2026, 10, 20, 11, 15).millisecondsSinceEpoch;
  final day = DateTime(2026, 10, 20).millisecondsSinceEpoch;

  setUp(() {
    env = TestEnv();
    holdings = HoldingRepositoryImpl(env.db);
    ingest = IngestMessage(
      ledger: env.txs,
      holdings: holdings,
      accounts: ApplyStatementAccounts(StatementAccountStoreImpl(env.db)),
    );
  });
  tearDown(() => env.close());

  InboxSms sms(String body, String sender) => InboxSms(
        sender: sender,
        body: body,
        receivedAt: t0,
        sentAt: t0,
      );

  MfOrderEntry order({int at = 0, double? units = 10, double? nav = 100}) =>
      MfOrderEntry(
        schemeName: 'Parag Parikh Flexi Cap Fund',
        identifier: 'MF:PARAG PARIKH FLEXI CAP',
        at: at == 0 ? day : at,
        amountMinor: 100000,
        units: units,
        nav: nav,
      );

  group('recordMfOrder (FR-16-19)', () {
    test('new fund inserts units, invested and value', () async {
      expect(await holdings.recordMfOrder(order(), claimKey: 'a'), isTrue);
      final h = (await holdings.list()).single;
      expect(h.units, 10);
      expect(h.investedMinor, 100000);
      expect(h.valueMinor, 100000);
    });

    test('same claim key or same order is applied once', () async {
      await holdings.recordMfOrder(order(), claimKey: 'a');
      expect(await holdings.recordMfOrder(order(), claimKey: 'a'), isFalse);
      expect(await holdings.recordMfOrder(order(), claimKey: 'b'), isFalse);
      expect((await holdings.list()).single.units, 10);
    });

    test('existing fund adds units and invested, value = units x NAV',
        () async {
      await holdings.recordMfOrder(order(), claimKey: 'a');
      await holdings.recordMfOrder(
        order(at: day + 86400000 * 30, nav: 110),
        claimKey: 'b',
      );
      final h = (await holdings.list()).single;
      expect(h.units, 20);
      expect(h.investedMinor, 200000);
      expect(h.valueMinor, 220000);
    });

    test('statement dated on or after the order already counts it', () async {
      await holdings.record(
        [
          HoldingSnapshot(
            kind: HoldingKind.mutualFund,
            name: 'Parag Parikh Flexi Cap Fund',
            identifier: 'MF:PARAG PARIKH FLEXI CAP',
            asOf: day + 1000,
            units: 50,
            valueMinor: 500000,
          ),
        ],
        HoldingSource.statement,
      );
      expect(await holdings.recordMfOrder(order(), claimKey: 'a'), isFalse);
      final h = (await holdings.list()).single;
      expect(h.units, 50);
      expect(h.investedMinor, isNull);
    });
  });

  group('recordNpsContribution (FR-16-20, FR-16-21)', () {
    NpsContributionEntry c(int at, {String key = 'k1'}) => NpsContributionEntry(
          identifier: 'NPS:1234',
          name: 'NPS ••1234',
          amountMinor: 500000,
          at: at,
          key: key,
        );

    test('existing holding adds to invested and value; once per key', () async {
      await holdings.recordNpsContribution(c(day));
      expect(await holdings.recordNpsContribution(c(day)), isFalse);
      await holdings.recordNpsContribution(c(day + 1000, key: 'k2'));
      final h = (await holdings.list()).single;
      expect(h.investedMinor, 1000000);
      expect(h.valueMinor, 1000000);
    });

    test('statement dated on or after the contribution wins', () async {
      await holdings.record(
        [
          HoldingSnapshot(
            kind: HoldingKind.nps,
            name: 'NPS ••1234',
            identifier: 'NPS:1234',
            asOf: day + 5000,
            valueMinor: 9000000,
            investedMinor: 8000000,
          ),
        ],
        HoldingSource.statement,
      );
      expect(await holdings.recordNpsContribution(c(day)), isFalse);
      expect((await holdings.list()).single.investedMinor, 8000000);
    });

    test('claim set is capped at 500 keys', () async {
      for (var i = 0; i < 501; i++) {
        await holdings.recordNpsContribution(c(day, key: 'k$i'));
      }
      // k0 was trimmed, so it can be claimed again; k500 cannot.
      expect(
        await holdings.recordNpsContribution(c(day, key: 'k500')),
        isFalse,
      );
      expect(await holdings.recordNpsContribution(c(day, key: 'k0')), isTrue);
    });
  });

  group('pipeline', () {
    const nps = 'Dear Subscriber, Contribution of Rs.5000.00 for PRAN '
        'XXXXXXXX1234 has been credited to your Tier I account on 20-10-2026 '
        'and units allotted. -NPSCRA';

    test('a Protean unit credit passes the sender filter and is recorded',
        () async {
      const body = 'PRAN XX9999: Units for (SEP-2026) contribution of '
          'Rs.9999.99 credited with NAV of 99/99/99 -Protean';
      for (final sender in ['VM-PROTEN', 'AD-PRTEAN-S', 'VM-NSDLPR']) {
        expect(ingest.accepts(sender), isTrue, reason: sender);
      }
      await ingest.detail(sms(body, 'VM-PROTEN'));
      expect(await env.count('transactions'), 1);
    });

    test(
        'receipts and the bank alert make one payment, in any order '
        '(FR-07-29)', () async {
      const receipt = 'Payment of Rs. 706.82 has been received on 15-Aug-26 '
          'Jio Number : 9000000000 Payment Mode : UPI Payments';
      const bank = 'Rs.706.82 debited from A/c XX1234 on 15-08-26 to '
          'jio@upi. UPI Ref 529912340111 -HDFC Bank';
      await ingest.detail(sms(receipt, 'JM-JioPay-S'));
      await ingest.detail(sms(bank, 'VM-HDFCBK-S'));
      await ingest.detail(sms(receipt, 'JX-JioPay-S'));
      expect(await env.count('transactions'), 1);
    });

    test('NPS contribution with a bank debit nearby adds no transaction',
        () async {
      await ingest.detail(
        sms(
          'Rs.5000.00 debited from HDFC Bank A/c XX2779 on 19-10-26 towards '
              'NPS. UPI Ref 529912340111',
          'VM-HDFCBK',
        ),
      );
      expect(await env.count('transactions'), 1);
      await ingest.detail(sms(nps, 'AX-NPSCRA'));
      expect(await env.count('transactions'), 1);
      expect((await holdings.list()).single.investedMinor, 500000);
    });

    test('NPS contribution via email is claimed once with the SMS', () async {
      await ingest.detail(sms(nps, 'AX-NPSCRA'));
      await ingest.detail(
        sms(nps, 'noreply@npscra.in'),
        source: Source.email,
      );
      expect((await holdings.list()).single.investedMinor, 500000);
    });

    test('lender disbursal then outstanding updates one loan account',
        () async {
      await ingest.detail(
        sms(
          'Congratulations! Loan of Rs 2,00,000 has been disbursed to your '
              'account. Loan A/c XXXX5678. - Propelld',
          'VM-PROPLD',
        ),
      );
      final rows = await env.db
          .customSelect(
            'SELECT account_type, loan_principal_minor, latest_balance_minor '
            "FROM accounts WHERE last4 = '5678'",
          )
          .get();
      expect(rows, hasLength(1));
      expect(rows.single.data['account_type'], anyOf('LOAN', 'loan'));
      expect(rows.single.data['loan_principal_minor'], 20000000);
      expect(rows.single.data['latest_balance_minor'], 20000000);
      expect(await env.count('transactions'), 0);
    });

    test('without the accounts use case a status SMS is ignored', () async {
      final plain = IngestMessage(ledger: env.txs, holdings: holdings);
      final d = await plain.detail(
        sms(
          'Congratulations! Loan of Rs 2,00,000 has been disbursed to your '
              'account. Loan A/c XXXX5678. - Propelld',
          'VM-PROPLD',
        ),
      );
      expect(d.outcome.name, 'rejected');
      expect(await env.count('accounts'), 0);
    });
  });

  group('balance-only message (FR-06-27)', () {
    const body = 'Your available balance in account ending XX5152 is '
        'Rs. 1,155.70 as on 20-OCT-26';

    Future<Object?> stored() async => (await env.db
            .customSelect(
              "SELECT latest_balance_minor b FROM accounts WHERE last4='5152'",
            )
            .get())
        .map((r) => r.data['b'])
        .singleOrNull;

    test('never creates an account', () async {
      final d = await ingest.detail(sms(body, 'VM-HDFCBK-S'));
      expect(d.outcome.name, 'rejected');
      expect(await env.count('accounts'), 0);
    });

    test('updates the balance of a known account', () async {
      await StatementAccountStoreImpl(env.db)
          .insert('HDFC Bank', '5152', kind: AccountKind.account);
      final d = await ingest.detail(sms(body, 'VM-HDFCBK-S'));
      expect(d.outcome.name, 'inserted');
      expect(await stored(), 115570);
    });
  });

  // FR-16-45: pension contributions added up by month.
  group('contributions by month', () {
    const protean = 'PRAN XX1156: Units for (SEP-2026) contribution of '
        'Rs.9409.00 credited with NAV of 12/10/26 -Protean';

    InboxSms at(
      String body,
      DateTime when, {
      String sender = 'VM-PROTEN-S',
    }) =>
        InboxSms(
          sender: sender,
          body: body,
          receivedAt: when.millisecondsSinceEpoch,
          sentAt: when.millisecondsSinceEpoch,
        );

    test('the Protean message adds to the NPS holding under its month',
        () async {
      await ingest.detail(at(protean, DateTime(2026, 10, 13, 9)));
      await ingest.detail(
        at(
          'PRAN XX1156: Units for (OCT-2026) contribution of Rs.9409.00 '
          'credited with NAV of 12/11/26 -Protean',
          DateTime(2026, 11, 13, 9),
        ),
      );
      final h = (await holdings.list()).single;
      expect(h.identifier, 'NPS:1156');
      expect(h.investedMinor, 1881800);
      final m = await holdings.contributionMonths('NPS:1156');
      expect(m.map((e) => (e.month, e.totalMinor)), [
        ('2026-10', 940900),
        ('2026-09', 940900),
      ]);
    });

    test('the same message again, or by mail, counts once', () async {
      await ingest.detail(at(protean, DateTime(2026, 10, 13, 9)));
      await ingest.detail(at(protean, DateTime(2026, 10, 13, 9)));
      await ingest.detail(
        at(protean, DateTime(2026, 10, 13, 10)),
        source: Source.email,
      );
      expect((await holdings.contributionMonths('NPS:1156')).single.count, 1);
      expect((await holdings.list()).single.investedMinor, 940900);
    });

    test(
        'a total typed in by hand takes later messages on top, not older '
        'ones again', () async {
      await ingest.detail(at(protean, DateTime(2026, 10, 13, 9)));
      final h = (await holdings.list()).single;
      // Typed on 20 Oct: the real balance is 3,00,000.
      await holdings.edit(
        h.id,
        kind: h.kind,
        name: h.name,
        valueMinor: 30000000,
        at: DateTime(2026, 10, 20).millisecondsSinceEpoch,
        investedMinor: 25000000,
      );
      // An older message found on a rescan is already inside the total.
      await ingest.detail(
        at(
          'PRAN XX1156: Units for (AUG-2026) contribution of Rs.9409.00 '
          'credited with NAV of 12/09/26 -Protean',
          DateTime(2026, 9, 13, 9),
        ),
      );
      expect((await holdings.list()).single.valueMinor, 30000000);
      // A message after the edit is added on top, though its NAV date is
      // earlier than the edit.
      await ingest.detail(
        at(
          'PRAN XX1156: Units for (OCT-2026) contribution of Rs.9409.00 '
          'credited with NAV of 19/10/26 -Protean',
          DateTime(2026, 10, 21, 9),
        ),
      );
      expect((await holdings.list()).single.valueMinor, 30940900);
    });

    test('an EPF passbook message lists its month without adding twice',
        () async {
      await ingest.detail(
        at(
          'Dear Member, your passbook balance against PBKDN00000000012345 is '
          'Rs.1,52,300/-. Contribution of Rs.3,600/- for due month 09/2026 '
          'has been received. -EPFO',
          DateTime(2026, 10, 13, 9),
          sender: 'VM-EPFOHO',
        ),
      );
      final h = (await holdings.list()).single;
      expect(h.valueMinor, 15230000);
      final m = await holdings.contributionMonths(h.identifier);
      expect(m.single.month, '2026-09');
      expect(m.single.totalMinor, 360000);
    });

    test('a Sukanya Samriddhi deposit is its own holding', () async {
      await ingest.detail(
        at(
          'Deposit of Rs.5000.00 credited to your Sukanya Samriddhi A/c '
          'XXXX4321 on 05-10-26.',
          DateTime(2026, 10, 6, 9),
        ),
      );
      final h = (await holdings.list()).single;
      expect(h.identifier, 'SSY:4321');
      expect(h.name, 'Sukanya Samriddhi ••4321');
    });
  });
}
