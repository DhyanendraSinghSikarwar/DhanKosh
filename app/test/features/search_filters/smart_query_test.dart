import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/search_filters/domain/ledger_view_state.dart';
import 'package:hisaab/features/search_filters/domain/smart_query.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_filter.dart';
import 'package:parser_core/parser_core.dart';

void main() {
  test('a sentence becomes filters (FR-20-28)', () {
    final q = SmartQuery.parse('Food last month over 1,500')!;
    expect(q.period, PeriodKind.lastMonth);
    expect(q.category, Category.food);
    expect(q.minMinor, 150000);
    expect(q.text, '');

    final r = SmartQuery.parse('spent on swiggy this year under 2k')!;
    expect(r.kind, TxKind.spends);
    expect(r.period, PeriodKind.thisFy);
    expect(r.maxMinor, 200000);
    expect(r.text, 'swiggy');

    final b = SmartQuery.parse('between 100 and 500')!;
    expect((b.minMinor, b.maxMinor), (10000, 50000));
  });

  test('a plain search is left alone (FR-20-28)', () {
    expect(SmartQuery.parse('amazon'), isNull);
    expect(SmartQuery.parse('food'), isNull);
    final f = const LedgerViewState(query: 'amazon')
        .toFilter(DateTime.utc(2026, 11, 20));
    expect(f.query, 'amazon');
  });
}
