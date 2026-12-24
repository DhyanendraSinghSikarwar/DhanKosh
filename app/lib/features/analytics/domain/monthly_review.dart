import 'package:hisaab/features/analytics/domain/civil_date.dart';
import 'package:hisaab/features/analytics/domain/ledger_math.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:parser_core/parser_core.dart' show Category;

/// One month in short (FR-18-31). Money in paise.
class MonthlyReview {
  const MonthlyReview({
    required this.month,
    required this.spent,
    required this.previousSpent,
    required this.income,
    required this.invested,
    required this.categories,
    required this.biggest,
    required this.fees,
  });

  /// Review of [month] (its first day, UTC) from [txs], which also hold the
  /// month before.
  factory MonthlyReview.of(List<LedgerTx> txs, DateTime month) {
    List<LedgerTx> of(DateTime m) => [
          for (final t in txs)
            if (dayOf(t.timestamp).year == m.year &&
                dayOf(t.timestamp).month == m.month)
              t,
        ];
    final now = of(month);
    final biggest = now.where(LedgerMath.isSpend).toList()
      ..sort((a, b) => LedgerMath.rupees(b).compareTo(LedgerMath.rupees(a)));
    return MonthlyReview(
      month: month,
      spent: LedgerMath.spent(now),
      previousSpent: LedgerMath.spent(of(addMonths(month, -1))),
      income: LedgerMath.income(now),
      invested: LedgerMath.invested(now),
      categories: LedgerMath.byCategory(now).take(3).toList(),
      biggest: biggest.take(3).toList(),
      fees: [
        for (final t in biggest)
          if (t.category == Category.fees) t,
      ],
    );
  }

  final DateTime month;
  final int spent;
  final int previousSpent;
  final int income;
  final int invested;

  /// Three largest categories.
  final List<(Category, int)> categories;

  /// Three largest payments.
  final List<LedgerTx> biggest;

  /// Bank fees, penalties and interest, largest first.
  final List<LedgerTx> fees;

  int get feesTotal => fees.fold(0, (a, t) => a + LedgerMath.rupees(t));

  /// Income not spent; negative when more went out than came in.
  int get kept => income - spent;

  bool get isEmpty => spent == 0 && income == 0 && invested == 0;
}
