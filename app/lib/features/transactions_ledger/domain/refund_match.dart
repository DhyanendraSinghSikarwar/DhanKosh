import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:parser_core/parser_core.dart';

/// A refund and the spend it seems to give back (FR-08-33).
typedef RefundPair = ({LedgerTx spend, LedgerTx refund});

/// Setting key of pairs the user said do not match (FR-08-34).
String refundPairKey(RefundPair p) => '${p.spend.id}:${p.refund.id}';

/// Finds the spend behind each refund. Pure; nothing changes until the user
/// confirms a pair.
abstract final class RefundMatcher {
  /// How long after a spend its refund is looked for.
  static const int windowMs = 90 * 24 * 60 * 60 * 1000;

  /// A refund is a credit in the Refund category, or one from the payee of the
  /// spend or with its bank reference. The amount must be the same, so part
  /// refunds are not offered. Each spend is offered once; [rejected] pairs
  /// give way to the next best spend.
  static List<RefundPair> find(
    List<LedgerTx> txs, {
    Set<String> rejected = const {},
  }) {
    final live = txs
        .where(
          (t) => !t.excluded && !t.needsReview && t.duplicateOfId == null,
        )
        .toList();
    final spends = live
        .where(
          (t) =>
              t.type == TransactionType.debit &&
              t.category != Category.transfer,
        )
        .toList();
    final refunds = live
        .where(
          (t) =>
              t.type == TransactionType.credit &&
              t.category != Category.transfer &&
              t.category != Category.salary,
        )
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final used = <int>{};
    final out = <RefundPair>[];
    for (final r in refunds) {
      LedgerTx? best;
      var bestScore = 0;
      for (final s in spends) {
        final age = r.timestamp - s.timestamp;
        if (used.contains(s.id) ||
            rejected.contains('${s.id}:${r.id}') ||
            age < 0 ||
            age > windowMs ||
            s.amountMinor != r.amountMinor ||
            s.currency != r.currency) {
          continue;
        }
        final sameRef =
            r.referenceNumber != null && r.referenceNumber == s.referenceNumber;
        final samePayee = r.merchant != null &&
            r.merchant!.toLowerCase() == s.merchant?.toLowerCase();
        if (r.category != Category.refund && !sameRef && !samePayee) continue;
        final score = 1 +
            (sameRef ? 8 : 0) +
            (samePayee ? 4 : 0) +
            (s.accountId != null && s.accountId == r.accountId ? 2 : 0);
        if (best == null ||
            score > bestScore ||
            (score == bestScore && s.timestamp > best.timestamp)) {
          best = s;
          bestScore = score;
        }
      }
      if (best != null) {
        used.add(best.id);
        out.add((spend: best, refund: r));
      }
    }
    return out.reversed.toList();
  }
}
