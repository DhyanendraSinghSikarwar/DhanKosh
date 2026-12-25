import 'package:hisaab/features/alerts_reminders/domain/alert_models.dart';
import 'package:hisaab/features/alerts_reminders/domain/alert_text.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:parser_core/parser_core.dart';

/// Warnings about money already spent (FR-21-37, FR-21-38). Pure.
abstract final class SpendingWarnings {
  static const int _doubleWindowMs = 10 * 60 * 1000;
  static const int _recentMs = 24 * 60 * 60 * 1000;
  static const int _spikeFloorMinor = 200000;
  static const int _istMs = 19800000;

  static bool _debit(LedgerTx t) =>
      t.type == TransactionType.debit &&
      t.category != Category.transfer &&
      !t.excluded &&
      !t.needsReview &&
      t.duplicateOfId == null;

  /// Two bank references, one merchant, one amount, within ten minutes, the
  /// later one saved in the last day.
  static List<AlertDecision> doubleCharges({
    required List<LedgerTx> txs,
    required int nowMs,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.spendingWarnings) return const [];
    final rows = txs
        .where(
          (t) =>
              _debit(t) &&
              t.hasExplicitTime &&
              t.merchant != null &&
              t.referenceNumber != null,
        )
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final out = <AlertDecision>[];
    for (var i = 1; i < rows.length; i++) {
      final later = rows[i];
      final key = 'double:${later.id}';
      if (nowMs - later.createdAt > _recentMs || alerted.contains(key)) {
        continue;
      }
      final twin = rows.take(i).any(
            (e) =>
                later.timestamp - e.timestamp <= _doubleWindowMs &&
                e.amountMinor == later.amountMinor &&
                e.currency == later.currency &&
                e.merchant == later.merchant &&
                e.accountId == later.accountId &&
                e.referenceNumber != later.referenceNumber,
          );
      if (!twin) continue;
      final amount =
          AlertText.money(later.amountMinor, currency: later.currency);
      out.add(
        AlertDecision(
          kind: AlertKind.doubleCharge,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: 'Charged twice? $amount',
          body: 'Two payments to ${later.title} within 10 minutes.',
          link: 'hisaab://transaction/${later.id}',
        ),
      );
    }
    return out;
  }

  /// A category at 150% or more of its average over the three months before,
  /// and at least Rs 2,000 above it. Needs spend in two of those months.
  /// [today] is the IST day; once per category and month.
  static List<AlertDecision> spikes({
    required List<LedgerTx> txs,
    required DateTime today,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.spendingWarnings) return const [];
    final current = today.year * 12 + today.month;
    final byMonth = <Category, Map<int, int>>{};
    for (final t in txs.where(_debit)) {
      final d = DateTime.fromMillisecondsSinceEpoch(
        t.timestamp + _istMs,
        isUtc: true,
      );
      final ago = current - (d.year * 12 + d.month);
      if (ago < 0 || ago > 3) continue;
      final v = t.inrMinor ?? (t.currency == 'INR' ? t.amountMinor : 0);
      (byMonth[t.category] ??= {}).update(ago, (a) => a + v, ifAbsent: () => v);
    }
    final out = <AlertDecision>[];
    for (final e in byMonth.entries) {
      final now = e.value[0] ?? 0;
      final past = [
        for (var i = 1; i <= 3; i++)
          if (e.value[i] != null) e.value[i]!,
      ];
      if (past.length < 2) continue;
      final usual = past.fold(0, (a, v) => a + v) ~/ 3;
      if (now * 2 < usual * 3 || now - usual < _spikeFloorMinor) continue;
      final key = 'spike:${today.year}-${today.month}:${e.key.name}';
      if (alerted.contains(key)) continue;
      out.add(
        AlertDecision(
          kind: AlertKind.spendingSpike,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: '${e.key.label} is higher than usual',
          body: '${AlertText.money(now)} this month, usually about '
              '${AlertText.money(usual)}.',
          link: 'hisaab://analysis',
        ),
      );
    }
    return out;
  }
}
