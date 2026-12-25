// FR-38-16: waiting messages are read again after an update.
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/unrecognised_messages/data/unrecognised_repository_impl.dart';
import 'package:hisaab/features/unrecognised_messages/domain/unrecognised_message.dart';
import 'package:hisaab/features/unrecognised_messages/domain/usecases/reread_unrecognised.dart';

import '../../support/test_env.dart';

void main() {
  late TestEnv env;
  setUp(() => env = TestEnv());
  tearDown(() => env.close());

  test('understood messages leave the list, others stay (FR-38-16)', () async {
    final repo = UnrecognisedRepositoryImpl(env.db);
    for (final body in ['known', 'unknown']) {
      await repo.offer(
        NewUnrecognised(
          source: UnrecognisedSource.sms,
          sender: 'VM-TESTXX',
          sourceMessageId: 'sms:$body',
          body: body,
          receivedAt: 1000,
        ),
      );
    }
    final done =
        await RereadUnrecognised(repo, (m) async => m.body == 'known')();
    expect(done, 1);
    final left = await repo.watchFresh().first;
    expect(left.single.body, 'unknown');
  });
}
