import 'package:hisaab/app/di/phase3_providers.dart';
import 'package:hisaab/app/di/phase4_providers.dart';
import 'package:hisaab/app/di/providers.dart';
import 'package:hisaab/app/di/scope_providers.dart';
import 'package:hisaab/features/accounts_management/domain/account.dart';
import 'package:hisaab/features/analytics/domain/analytics_math.dart';
import 'package:hisaab/features/analytics/domain/analytics_models.dart';
import 'package:hisaab/features/analytics/domain/analytics_view.dart';
import 'package:hisaab/features/analytics/domain/civil_date.dart';
import 'package:hisaab/features/analytics/domain/insight_extras.dart';
import 'package:hisaab/features/analytics/domain/ledger_math.dart';
import 'package:hisaab/features/analytics/domain/monthly_review.dart';
import 'package:hisaab/features/search_filters/domain/ledger_view_state.dart';
import 'package:hisaab/features/tax_centre/domain/tax_deductions.dart';
import 'package:hisaab/features/tax_centre/domain/tax_income.dart';
import 'package:hisaab/features/tax_centre/domain/tax_plan.dart';
import 'package:hisaab/features/tax_centre/domain/tax_rules.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_filter.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'analytics_providers.g.dart';

// Analytics (F-18) and Tax Centre (F-19) UI wiring.

/// Selected Analysis period (FR-18-12).
@riverpod
class AnalyticsPeriodChoice extends _$AnalyticsPeriodChoice {
  @override
  AnalyticsPeriod build() => AnalyticsPeriod.thisMonth;

  /// Selects [p].
  // ignore: use_setters_to_change_properties
  void select(AnalyticsPeriod p) => state = p;
}

/// Visible accounts and cards for the filter bar.
@riverpod
Stream<List<Account>> analyticsAccounts(Ref ref) =>
    ref.watch(accountRepositoryProvider).watchVisible();

DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime _todayIst() => dayOf(DateTime.now().millisecondsSinceEpoch);

/// Used limit: limit minus limit left when known, else billed plus unbilled
/// (FR-18-26).
int _used(int limit, int? left, int? total) {
  final v = left != null ? limit - left : (total ?? 0);
  return v < 0 ? 0 : v;
}

/// Analysis data for the chosen period (FR-18-01..17).
@riverpod
Stream<AnalyticsView> analyticsView(Ref ref) async* {
  final period = ref.watch(analyticsPeriodChoiceProvider);
  final budgets = ref.watch(budgetsProvider).value ?? const [];
  final today = _todayIst();
  final scopeAccount = ref.watch(accountScopeProvider);
  final usage = bookUsage(ref.watch(bookProvider));
  final picked = ref.watch(periodProvider);
  final range = period == AnalyticsPeriod.custom && picked.customStart != null
      ? (
          from: _utcDay(picked.customStart!),
          to: _utcDay(picked.customEnd ?? picked.customStart!),
        )
      : null;
  final cur = DateTime.utc(today.year, today.month);
  final month = range != null
      ? DateTime.utc(range.to.year, range.to.month)
      : period == AnalyticsPeriod.lastMonth
          ? addMonths(cur, -1)
          : cur;
  final months = [for (var i = 11; i >= 0; i--) addMonths(month, -i)];
  final prev = addMonths(month, -1);
  final to = range?.to ?? DateTime.utc(month.year, month.month + 1, 0);
  final from = range?.from ?? month;
  final days = to.difference(from).inDays + 1;
  final prevTo = range != null ? from.subtract(const Duration(days: 1)) : null;
  final prevFrom = prevTo?.subtract(Duration(days: days - 1));
  final winEnd = epochMsOf(addMonths(month, 1));
  final winStart = epochMsOf(months.first);
  final repo = ref.watch(transactionRepositoryProvider);
  final cardList = ref.watch(cardLimitsProvider).value ?? const [];
  final cards = [
    for (final c in cardList)
      if ((c.limitMinor ?? 0) > 0)
        CardUtil(
          name: c.name,
          limitMinor: c.limitMinor!,
          usedMinor:
              _used(c.limitMinor!, c.limitLeftMinor, c.position.totalMinor),
        ),
  ];
  await for (final raw in repo
      .watch(LedgerFilter(fromMs: winStart, toMs: winEnd, usage: usage))) {
    final all = [
      for (final t in raw)
        if (scopeAccount == null || t.accountId == scopeAccount) t,
    ];
    List<LedgerTx> within(DateTime a, DateTime b) => all.where((t) {
          final d = dayOf(t.timestamp);
          return !d.isBefore(a) && !d.isAfter(b);
        }).toList();
    final txs = within(from, to);
    final slice = AnalyticsSlice(
      txs: txs,
      previous: range != null
          ? within(prevFrom!, prevTo!)
          : within(prev, DateTime.utc(prev.year, prev.month + 1, 0)),
      year: all,
      months: months,
      from: from,
      to: to,
      kind: switch (period) {
        AnalyticsPeriod.thisMonth => AnalyticsPeriodKind.month,
        AnalyticsPeriod.lastMonth => AnalyticsPeriodKind.lastMonth,
        AnalyticsPeriod.custom => AnalyticsPeriodKind.custom,
      },
      month: range != null ? null : month,
      previousFrom: range != null ? prevFrom : prev,
      previousTo:
          range != null ? prevTo : DateTime.utc(prev.year, prev.month + 1, 0),
    );
    final data = AnalyticsMath.build(
      slice: slice,
      plan: const PlanSnapshot(),
      budgets: budgets,
      alertPercent: 90,
      today: today,
    );
    yield AnalyticsView(
      data: data,
      txs: txs,
      insights: AnalyticsMath.insights(txs, const [], today),
      heat: LedgerMath.heat(txs),
      merchants: LedgerMath.topMerchants(txs),
      incomeSources: InsightExtras.incomeBySource(txs),
      subscriptions: InsightExtras.subscriptions(all, today),
      cards: cards,
      year: all,
      from: from,
      to: to,
    );
  }
}

/// Review of the month [monthsBack] before the current one (FR-18-31).
@riverpod
Stream<MonthlyReview> monthlyReview(Ref ref, int monthsBack) async* {
  final today = _todayIst();
  final month = addMonths(DateTime.utc(today.year, today.month), -monthsBack);
  final repo = ref.watch(transactionRepositoryProvider);
  // FR-18-32: the review follows the chosen book.
  final usage = bookUsage(ref.watch(bookProvider));
  await for (final txs in repo.watch(
    LedgerFilter(
      fromMs: epochMsOf(addMonths(month, -1)),
      toMs: epochMsOf(addMonths(month, 1)),
      usage: usage,
    ),
  )) {
    yield MonthlyReview.of(txs, month);
  }
}

/// Selected Tax Centre period (FR-19-01).
@riverpod
class TaxPeriodChoice extends _$TaxPeriodChoice {
  @override
  TaxPeriod build() => TaxPeriod.thisFy;

  /// Selects [p].
  // ignore: use_setters_to_change_properties
  void select(TaxPeriod p) => state = p;
}

/// In-memory what-if values; never stored (FR-19-07).
@riverpod
class TaxWhatIfState extends _$TaxWhatIfState {
  @override
  TaxWhatIf build() => const TaxWhatIf();

  /// Replaces the what-if values.
  // ignore: use_setters_to_change_properties
  void set(TaxWhatIf w) => state = w;
}

/// Detected income and deductions of the chosen period (FR-19-02, 05, 06).
@riverpod
Stream<TaxBaseline> taxBaseline(Ref ref) async* {
  final period = ref.watch(taxPeriodChoiceProvider);
  final today = _todayIst();
  final b = FinancialYear.bounds(period, today);
  final fromMs = epochMsOf(b.from);
  final toMs = epochMsOf(b.to.add(const Duration(days: 1)));
  final repo = ref.watch(transactionRepositoryProvider);
  await for (final all in repo.watch(LedgerFilter(toMs: toMs))) {
    yield TaxBaseline(
      period: period,
      fyStartYear: b.fyStartYear,
      est: TaxIncome.estimate(all, b.from, b.to, today),
      deductions: TaxDeductionDetector.detect(all, fromMs, toMs),
    );
  }
}
