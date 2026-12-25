import 'package:hisaab/features/credit_cards/domain/card_day.dart';
import 'package:hisaab/features/credit_cards/domain/card_models.dart';
import 'package:parser_core/parser_core.dart' show TransactionType;

/// Tuning constants of the card position (memory 14 section 10).
abstract final class CardDueRules {
  /// A bill whose due date is older than this is stale.
  static const staleDays = 35;

  /// Flow window length.
  static const windowDays = 60;

  /// Typical statement to due gap.
  static const dueGapDays = 19;

  /// A bank debit this close (paise) to the bill or minimum pays it.
  static const debitTolerance = 100;

  /// Bank debits count up to this many days after the due date.
  static const debitGraceDays = 3;
}

int _sum(Iterable<int> xs) => xs.fold(0, (a, b) => a + b);
int _floor0(int v) => v < 0 ? 0 : v;

// Net card spend in [fromMs, toMs): DEBIT adds, CREDIT subtracts, floored.
int _net(List<CardFlow> flow, int fromMs, [int? toMs]) => _floor0(
      _sum(
        flow
            .where(
              (f) =>
                  f.timestampMs >= fromMs &&
                  (toMs == null || f.timestampMs < toMs),
            )
            .map(
              (f) => switch (f.type) {
                TransactionType.debit => f.inrMinor,
                TransactionType.credit => -f.inrMinor,
                _ => 0,
              },
            ),
      ),
    );

int _transfers(List<CardFlow> flow, int fromMs) => _sum(
      flow
          .where(
            (f) =>
                f.type == TransactionType.transfer && f.timestampMs >= fromMs,
          )
          .map((f) => f.inrMinor),
    );

int _stmtDay(CardRow r) =>
    r.statementEpochDay ??
    (r.dueEpochDay != null
        ? r.dueEpochDay! - CardDueRules.dueGapDays
        : CardDay.ofMs(r.arrivalMs));

int _cmp(CardRow a, CardRow b) {
  final c = _stmtDay(a).compareTo(_stmtDay(b));
  if (c != 0) return c;
  final d = a.arrivalMs.compareTo(b.arrivalMs);
  return d != 0 ? d : a.processedAt.compareTo(b.processedAt);
}

CardRow? _newest(Iterable<CardRow> rows) =>
    rows.isEmpty ? null : rows.reduce((a, b) => _cmp(a, b) >= 0 ? a : b);

/// Gives bill rows without a statement date the card's usual statement day,
/// taken from the newest row that states one (FR-14-33). Without any, the
/// due date minus the typical gap is used later.
List<CardRow> withStatementDays(List<CardRow> rows) {
  final dated = _newest(
    rows.where((r) => !r.isPayment && r.statementEpochDay != null),
  );
  if (dated == null) return rows;
  final dom = CardDay.dayOfMonth(dated.statementEpochDay!);
  return [
    for (final r in rows)
      if (r.isPayment || r.statementEpochDay != null || r.dueEpochDay == null)
        r
      else
        r.onStatementDay(CardDay.latestWithDom(dom, r.dueEpochDay! - 10)),
  ];
}

// What a bank account paid towards a bill: a debit of the full or minimum
// due between the statement and a few days after the due date.
int _bankPaid(
  List<BankDebit> debits, {
  required int fromMs,
  required int toMs,
  required int total,
  int? min,
}) {
  var paid = 0;
  for (final d in debits) {
    if (d.timestampMs < fromMs || d.timestampMs >= toMs) continue;
    for (final want in [total, if (min != null && min > 0) min]) {
      if ((d.inrMinor - want).abs() <= CardDueRules.debitTolerance &&
          want > paid) {
        paid = want;
      }
    }
  }
  return paid;
}

/// The card position without any override (`CardDues.basePosition`,
/// FR-14-02..05). [rows] are the usable records of this card (locked and
/// unreadable statements already left out); [available] is the current
/// available limit; [flow] the card movements; [today] an epoch day.
/// [trust] forces a present bill to count even if an expected statement is
/// missing (a bill that arrived after a manual edit).
CardPosition basePosition({
  required List<CardRow> rows,
  required int? available,
  required List<CardFlow> flow,
  required int today,
  bool trust = false,
  List<BankDebit> debits = const [],
}) {
  final dated = withStatementDays(rows);
  final payments = dated.where((r) => r.isPayment).toList();
  final bills = dated.where((r) => !r.isPayment).toList();

  int paidSince(int? day) {
    final start = day == null ? 0 : CardDay.startMs(day);
    final fromFlow = _transfers(flow, start);
    final fromRows = _sum(
      payments
          .where(
            (p) =>
                day == null ||
                (p.statementEpochDay ?? CardDay.ofMs(p.arrivalMs)) >= day,
          )
          .map((p) => p.paymentMinor ?? 0),
    );
    return fromFlow > fromRows ? fromFlow : fromRows;
  }

  final bill = _newest(bills.where((r) => r.totalDueMinor != null));
  final limit =
      _newest(bills.where((r) => r.creditLimitMinor != null))?.creditLimitMinor;
  final dueDay = bill?.dueEpochDay;
  final billStmt = bill == null ? null : _stmtDay(bill);
  final gap = (dueDay != null && billStmt != null)
      ? (dueDay - billStmt).clamp(10, 30)
      : CardDueRules.dueGapDays;
  final stale = dueDay != null && dueDay < today - CardDueRules.staleDays;

  final ref = _newest(
    bills.where((r) => r.statementEpochDay != null || r.dueEpochDay != null),
  );
  final refStmt = ref == null
      ? null
      : (ref.statementEpochDay ??
          (ref.dueEpochDay != null ? ref.dueEpochDay! - gap : null));
  final expected = refStmt == null
      ? null
      : CardDay.latestWithDom(CardDay.dayOfMonth(refStmt), today);

  final covered = bill != null &&
      !stale &&
      (trust || expected == null || billStmt == null || billStmt >= expected);

  if (covered) {
    // FR-14-34: a matching bank debit pays the bill even when the card
    // never acknowledged it.
    final card = paidSince(billStmt);
    final bank = billStmt == null
        ? 0
        : _bankPaid(
            debits,
            fromMs: CardDay.startMs(billStmt + 1),
            toMs: CardDay.startMs(
              (dueDay ?? billStmt + gap) + CardDueRules.debitGraceDays + 1,
            ),
            total: bill.totalDueMinor!,
            min: bill.minDueMinor,
          );
    final billed = _floor0(bill.totalDueMinor! - (bank > card ? bank : card));
    return CardPosition(
      billedMinor: billed,
      minDueMinor: billed > 0 ? bill.minDueMinor : null,
      dueDay: dueDay,
      statementDay: billStmt,
      limitMinor: limit,
      unbilledMinor: _net(flow, CardDay.startMs(billStmt! + 1)),
      source: bill.source,
      sourceAtMs: bill.arrivalMs,
    );
  }

  if (expected != null && refStmt != null) {
    final prev = CardDay.sameDomPrevMonth(expected);
    final carried =
        bill != null && !stale && billStmt != null && billStmt >= prev - 3;
    final base = carried ? billStmt : prev;
    final gross = (carried ? bill.totalDueMinor! : 0) +
        _net(flow, CardDay.startMs(base + 1), CardDay.startMs(expected + 1)) -
        paidSince(base);
    if (gross > 0 || carried) {
      return CardPosition(
        billedMinor: _floor0(gross),
        dueDay: expected + gap,
        statementDay: expected,
        limitMinor: limit,
        unbilledMinor: _net(flow, CardDay.startMs(expected + 1)),
        estimated: true,
        source: carried ? bill.source : null,
        sourceAtMs: carried ? bill.arrivalMs : null,
      );
    }
  }

  int? outstanding;
  if (limit != null && available != null && limit >= available) {
    outstanding = limit - available;
  } else if (flow.any((f) => f.type == TransactionType.debit)) {
    final lastTransfer = flow
        .where((f) => f.type == TransactionType.transfer)
        .map((f) => f.timestampMs)
        .fold<int?>(null, (a, b) => a == null || b > a ? b : a);
    outstanding = _net(flow, lastTransfer ?? 0);
  }
  return CardPosition(limitMinor: limit, outstandingMinor: outstanding);
}

/// The position shown to the user: [basePosition] with the manual [override]
/// applied unless a newer bill or payments make it stale (FR-14-07, FR-14-08).
CardPosition cardPosition({
  required List<CardRow> rows,
  required CardOverride? override,
  required int? available,
  required List<CardFlow> flow,
  required int today,
  List<BankDebit> debits = const [],
}) {
  final o = (override == null || override.isEmpty) ? null : override;
  if (o == null) {
    return basePosition(
      rows: rows,
      available: available,
      flow: flow,
      today: today,
      debits: debits,
    );
  }
  final arrivedAfter = rows.any((r) => r.carriesBill && r.arrivalMs > o.setAt);
  if (arrivedAfter) {
    return basePosition(
      rows: rows,
      available: available,
      flow: flow,
      today: today,
      trust: true,
      debits: debits,
    );
  }
  final base = basePosition(
    rows: rows,
    available: available,
    flow: flow,
    today: today,
    debits: debits,
  );
  final setDay = CardDay.ofMs(o.setAt);
  final fromRows = _sum(
    rows
        .where(
          (r) =>
              r.isPayment &&
              (r.statementEpochDay ?? CardDay.ofMs(r.arrivalMs)) >= setDay,
        )
        .map((r) => r.paymentMinor ?? 0),
  );
  final fromFlow = _transfers(flow, o.setAt);
  var paid = fromFlow > fromRows ? fromFlow : fromRows;
  if (o.billedMinor != null) {
    final bank = _bankPaid(
      debits,
      fromMs: o.setAt,
      toMs: CardDay.startMs(today + 1),
      total: o.billedMinor!,
    );
    if (bank > paid) paid = bank;
  }
  final spent = _net(flow, o.setAt);
  final billed = o.billedMinor == null ? null : o.billedMinor! - paid;
  final outstanding =
      o.outstandingMinor == null ? null : o.outstandingMinor! - paid + spent;
  if ((billed != null && billed <= 0) ||
      (outstanding != null && outstanding <= 0)) {
    return base;
  }
  return CardPosition(
    billedMinor: billed ?? base.billedMinor,
    minDueMinor: o.billedMinor != null
        ? o.minDueMinor
        : (o.minDueMinor ?? base.minDueMinor),
    dueDay: o.dueEpochDay ?? base.dueDay,
    statementDay: base.statementDay,
    limitMinor: base.limitMinor,
    unbilledMinor:
        o.unbilledMinor == null ? base.unbilledMinor : o.unbilledMinor! + spent,
    outstandingMinor: outstanding ?? base.outstandingMinor,
    billedEdited: o.billedMinor != null,
    minDueEdited: o.minDueMinor != null,
    dueEdited: o.dueEpochDay != null,
    unbilledEdited: o.unbilledMinor != null,
    outstandingEdited: o.outstandingMinor != null,
    calculated: base,
    source: CardDueSource.manual,
    sourceAtMs: o.setAt,
  );
}
