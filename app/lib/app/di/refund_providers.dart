import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/core/utils/combine_latest.dart';
import 'package:hisaab/features/settings_data_sources/domain/setting_key.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_filter.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:hisaab/features/transactions_ledger/domain/refund_match.dart';

/// Pairs the user said do not match (FR-08-34).
const refundRejectedKey =
    SettingKey<Set<String>>('refund_rejected', <String>{});

/// Refunds waiting for the user's yes or no (FR-08-33).
final refundPairsProvider = StreamProvider<List<RefundPair>>((ref) {
  final from =
      DateTime.now().millisecondsSinceEpoch - RefundMatcher.windowMs * 2;
  return combineLatest(
    [
      ref
          .watch(transactionRepositoryProvider)
          .watch(LedgerFilter(fromMs: from)),
      ref.watch(settingsRepositoryProvider).watch(refundRejectedKey),
    ],
    (v) => RefundMatcher.find(
      v[0]! as List<LedgerTx>,
      rejected: v[1]! as Set<String>,
    ),
  );
});

/// Saves the answer: yes leaves both rows out of every total, no remembers
/// the pair (FR-08-34).
final refundAnswerProvider =
    Provider<Future<void> Function(RefundPair, {required bool match})>(
  (ref) => (pair, {required match}) async {
    if (match) {
      await ref
          .read(transactionRepositoryProvider)
          .setExcluded([pair.spend.id, pair.refund.id], excluded: true);
      return;
    }
    final settings = ref.read(settingsRepositoryProvider);
    final old = await settings.read(refundRejectedKey);
    await settings.write(refundRejectedKey, {...old, refundPairKey(pair)});
  },
);
