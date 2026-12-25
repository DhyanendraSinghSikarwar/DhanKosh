import 'package:hisaab/features/search_filters/domain/ledger_view_state.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_filter.dart';
import 'package:parser_core/parser_core.dart' show Category;

/// What a sentence such as "food last month over 500" asks for (FR-20-28).
class SmartQuery {
  const SmartQuery({
    required this.text,
    this.period,
    this.kind,
    this.category,
    this.minMinor,
    this.maxMinor,
  });

  /// Words left for the ordinary text search.
  final String text;
  final PeriodKind? period;
  final TxKind? kind;
  final Category? category;
  final int? minMinor;
  final int? maxMinor;

  static const Map<String, PeriodKind> _periods = {
    'last month': PeriodKind.lastMonth,
    'this month': PeriodKind.thisMonth,
    'this week': PeriodKind.thisWeek,
    'this year': PeriodKind.thisFy,
    'this fy': PeriodKind.thisFy,
    'last year': PeriodKind.lastFy,
    'last fy': PeriodKind.lastFy,
    'all time': PeriodKind.all,
  };
  static const _amount = r'(?:rs\.?\s*|₹\s*)?(\d[\d,]*(?:\.\d{1,2})?)(k)?';
  static final _between = RegExp('\\bbetween $_amount and $_amount\\b');
  static final _over = RegExp('\\b(?:over|above|more than) $_amount\\b');
  static final _under = RegExp('\\b(?:under|below|less than) $_amount\\b');
  static const _spendWords = {'spent', 'spend', 'spends', 'expense', 'paid'};
  static const _incomeWords = {'income', 'received'};
  static const _filler = {'on', 'in', 'at', 'to', 'from', 'for', 'of', 'i'};

  static int? _minor(String? digits, String? k) {
    final v = digits == null ? null : rupeesToMinor(digits);
    return v == null || k == null ? v : v * 1000;
  }

  /// The category a single word names: its enum name or the first word of its
  /// label.
  static Category? _category(String word) {
    for (final c in Category.values) {
      if (c == Category.other) continue;
      if (c.name.toLowerCase() == word ||
          c.label.split(' ').first.toLowerCase() == word) {
        return c;
      }
    }
    return null;
  }

  /// Null unless [query] names a period or an amount, so a plain search for a
  /// merchant behaves as before.
  static SmartQuery? parse(String query) {
    var rest = ' ${query.toLowerCase()} ';
    PeriodKind? period;
    for (final e in _periods.entries) {
      if (rest.contains(' ${e.key} ')) {
        period = e.value;
        rest = rest.replaceFirst(' ${e.key} ', ' ');
        break;
      }
    }
    int? min;
    int? max;
    final between = _between.firstMatch(rest);
    if (between != null) {
      min = _minor(between[1], between[2]);
      max = _minor(between[3], between[4]);
      rest = rest.replaceRange(between.start, between.end, '');
    }
    final over = _over.firstMatch(rest);
    if (over != null) {
      min = _minor(over[1], over[2]);
      rest = rest.replaceRange(over.start, over.end, '');
    }
    final under = _under.firstMatch(rest);
    if (under != null) {
      max = _minor(under[1], under[2]);
      rest = rest.replaceRange(under.start, under.end, '');
    }
    if (period == null && min == null && max == null) return null;

    TxKind? kind;
    Category? category;
    final words = <String>[];
    for (final word in rest.split(RegExp(r'\s+'))) {
      if (word.isEmpty || _filler.contains(word)) continue;
      if (_spendWords.contains(word)) {
        kind = TxKind.spends;
      } else if (_incomeWords.contains(word)) {
        kind = TxKind.income;
      } else if (category == null && _category(word) != null) {
        category = _category(word);
      } else {
        words.add(word);
      }
    }
    return SmartQuery(
      text: words.join(' '),
      period: period,
      kind: kind,
      category: category,
      minMinor: min,
      maxMinor: max,
    );
  }
}
