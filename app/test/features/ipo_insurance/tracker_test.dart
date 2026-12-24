import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/ipo_insurance/data/tracker_repository_impl.dart';
import 'package:parser_core/parser_core.dart';

import '../../support/test_env.dart';

void main() {
  late TestEnv env;
  late TrackerRepositoryImpl repo;
  setUp(() {
    env = TestEnv();
    repo = TrackerRepositoryImpl(env.settings);
  });
  tearDown(() => env.close());

  test('an application follows block, release and allotment (FR-42-03)',
      () async {
    await repo.capture(
      'Rs.14,985.00 blocked in your A/c XX1234 for Demo Tech IPO.',
      'VM-HDFCBK',
      1,
    );
    await repo.capture(
      'ASBA: INR 14985 unblocked in A/c XX1234.',
      'VM-HDFCBK',
      2,
    );
    await repo.capture(
      'You have been allotted 15 shares of Demo Tech Limited in the IPO.',
      'VM-LINKIN',
      3,
    );
    final app = (await repo.watchIpos().first).single;
    expect(app.stage, IpoStage.allotted);
    expect(app.amountMinor, 1498500);
    expect(app.shares, 15);
    await repo.removeIpo(app);
    expect(await repo.watchIpos().first, isEmpty);
  });

  test('policy messages merge and repeat safely (FR-42-04)', () async {
    const first = 'Your health policy no. P/161/1234567 sum insured '
        'Rs.5,00,000.';
    const second = 'Premium of Rs.12,500 for policy no. P/161/1234567 is due '
        'on 15/03/2027.';
    expect(await repo.capture(first, 'VM-STARHL', 1), isTrue);
    expect(await repo.capture(second, 'VM-STARHL', 2), isTrue);
    expect(await repo.capture(second, 'VM-STARHL', 2), isFalse);
    final p = (await repo.watchPolicies().first).single;
    expect(p.sumInsuredMinor, 50000000);
    expect(p.premiumMinor, 1250000);
    expect(p.dueEpochDay, isNotNull);
  });
}
