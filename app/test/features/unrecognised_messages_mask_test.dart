import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/unrecognised_messages/domain/mask_message.dart';

void main() {
  test('masks names, ids, links and digits (FR-38-15)', () {
    expect(
      maskMessage(
        'Dear Asha Rao, Rs.450.00 paid to asha.rao@okbank from A/c XX1234. '
        'Ref 526812345678 https://bank.example/x?id=77',
      ),
      'Dear <name>, Rs.999.99 paid to name@okbank from A/c XX9999. '
      'Ref 999999999999 <link>',
    );
  });

  test('keeps a generic greeting (FR-38-15)', () {
    expect(
      maskMessage('Dear Customer, INR 5 debited'),
      'Dear Customer, INR 9 debited',
    );
  });
}
