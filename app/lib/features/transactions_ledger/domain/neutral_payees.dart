import 'package:hisaab/features/settings_data_sources/domain/setting_key.dart';

/// Payees the user does not want counted as spend or income (FR-08-32): a
/// wife or husband, the user's own account at another bank, anyone money is
/// sent to and sent back from. Names or UPI ids, lower case.
const neutralPayeesKey = SettingKey<Set<String>>('neutral_payees', <String>{});

/// Note on a row turned into a transfer by this list.
const neutralPayeeNote = 'Not counted: excluded payee';

/// Matching of a payee against the list (FR-08-32). Pure.
abstract final class NeutralPayees {
  static final RegExp _title =
      RegExp(r'\b(?:mr|mrs|ms|miss|dr|shri|smt|sri|shree)\b\.?');

  /// Words of [name]: lower case, titles and punctuation dropped.
  static List<String> words(String name) => name
      .toLowerCase()
      .replaceAll(_title, ' ')
      .split(RegExp('[^a-z0-9@._-]+'))
      .where((w) => w.isNotEmpty)
      .toList();

  /// The stored form of [name].
  static String keyOf(String name) => words(name).join(' ');

  /// Whether [merchant] or [upiId] is one of [entries]. A UPI id entry equals
  /// the payee's id. A name of two or more words matches when every word is in
  /// the payee's name; a single word only matches the payee named exactly that.
  static bool matches(
    Iterable<String> entries,
    String? merchant,
    String? upiId,
  ) {
    final m = merchant == null ? const <String>[] : words(merchant);
    final id = upiId?.toLowerCase().trim();
    for (final e in entries) {
      if (e.contains('@')) {
        if (id == e || (m.length == 1 && m.first == e)) return true;
        continue;
      }
      final ew = e.split(' ').where((w) => w.isNotEmpty).toList();
      if (ew.isEmpty || m.isEmpty) continue;
      if (ew.length == 1) {
        if (m.length == 1 && m.first == ew.first) return true;
      } else if (ew.every(m.contains)) {
        return true;
      }
    }
    return false;
  }
}
