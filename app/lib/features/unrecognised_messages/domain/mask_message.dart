final _upi = RegExp('[A-Za-z0-9._-]+@([A-Za-z][A-Za-z0-9.-]*)');
final _link = RegExp(r'(?:https?://|www\.)\S+', caseSensitive: false);
final _greeting = RegExp(
  r'\b(dear|hi|hello)\s+(?!(?:customer|user|sir|madam|member)\b)'
  r'[A-Za-z][A-Za-z .]{0,40}?(?=[,!:]|\s+your\b|$)',
  caseSensitive: false,
  multiLine: true,
);
final _digit = RegExp(r'\d');

/// A copy of [body] safe to paste into a bug report (FR-38-15): links, UPI
/// ids, emails and greeting names are replaced and every digit becomes 9, so
/// the format stays readable to a parser. Names elsewhere cannot be detected.
String maskMessage(String body) => body
    .replaceAll(_link, '<link>')
    .replaceAllMapped(_upi, (m) => 'name@${m[1]}')
    .replaceAllMapped(_greeting, (m) => '${m[1]} <name>')
    .replaceAll(_digit, '9');
