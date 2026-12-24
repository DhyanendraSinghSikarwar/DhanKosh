import 'package:parser_core/src/registry/sender_keys.dart';
import 'package:parser_core/src/text/rx.dart';
import 'package:parser_core/src/util/civil.dart';

/// Where an IPO application stands, weakest first.
enum IpoStage {
  /// Money blocked (ASBA / UPI mandate) or application received.
  applied,

  /// Block released or refunded.
  released,

  /// No shares allotted.
  notAllotted,

  /// Shares allotted.
  allotted,
}

/// What one message says about an IPO application.
class IpoEvent {
  /// Creates an event.
  const IpoEvent({
    required this.stage,
    required this.receivedAt,
    this.company,
    this.amountMinor,
    this.shares,
  });

  /// Stage the message reports.
  final IpoStage stage;

  /// Message time, epoch ms.
  final int receivedAt;

  /// Company name, when the message names it.
  final String? company;

  /// Amount blocked or released, paise.
  final int? amountMinor;

  /// Shares allotted.
  final int? shares;
}

/// Kind of insurance cover.
enum PolicyKind {
  /// Health or mediclaim.
  health,

  /// Life, term or endowment.
  life,

  /// Car or two-wheeler.
  motor,

  /// Anything else.
  other,
}

/// What one insurer message says about a policy.
class InsuranceNotice {
  /// Creates a notice.
  const InsuranceNotice({
    required this.insurer,
    required this.policyLast4,
    required this.kind,
    required this.receivedAt,
    this.sumInsuredMinor,
    this.premiumMinor,
    this.dueDate,
  });

  /// Insurer's name.
  final String insurer;

  /// Last four characters of the policy number.
  final String policyLast4;

  /// Cover type.
  final PolicyKind kind;

  /// Message time, epoch ms.
  final int receivedAt;

  /// Sum insured or assured, paise.
  final int? sumInsuredMinor;

  /// Premium, paise.
  final int? premiumMinor;

  /// Next premium, renewal or expiry date.
  final CivilDate? dueDate;
}

const _amount = r'(?:₹|\bINR\b|\bRs\.?)\s*([\d,]+(?:\.\d{1,2})?)';

int? _minor(String text) {
  final parts = text.replaceAll(',', '').split('.');
  final rupees = int.tryParse(parts.first);
  if (rupees == null) return null;
  final paise =
      parts.length > 1 ? int.tryParse(parts[1].padRight(2, '0')) ?? 0 : 0;
  return rupees * 100 + paise;
}

int? _first(RegExp re, String text) {
  final m = re.firstMatch(text);
  return m == null ? null : _minor(m.group(1)!);
}

/// Reads IPO messages (ASBA block, release, allotment).
abstract final class IpoParser {
  static final RegExp _context = rx(r'\bIPO\b|\bASBA\b|public\s+issue');
  static final RegExp _future = rx(
    r'\b(?:will|shall|would|may|to)\s+be\s+(?:\w+\s+)?(?:allot+ed|blocked|unblocked|released|refunded)',
  );
  static final RegExp _none = rx(
    r'\bnot\s+(?:been\s+)?allot+ed|\bno\s+(?:shares?\s+(?:have\s+been\s+)?)?allot(?:ment|ted)|\bnot\s+received\s+(?:any\s+)?allotment',
  );
  static final RegExp _allotted =
      rx(r'\ballot+ed\b|allotment\s+of\s+\d+\s+(?:equity\s+)?shares');
  static final RegExp _released =
      rx(r'\bunblocked\b|\breleased\b|\brefund(?:ed)?\b|\brevoked\b');
  static final RegExp _applied = rx(
    r'\bblocked\b|\bblock(?:\s+mandate)?\s+(?:is\s+)?(?:successful|created)|application\s+(?:\S+\s+){0,4}(?:received|submitted)',
  );
  static final RegExp _money = rx(_amount);
  static final RegExp _shares = rx(r'(\d{1,7})\s+(?:equity\s+)?shares?\b');
  static const _name =
      r"([A-Z][A-Za-z0-9&.'-]*(?:\s+[A-Z0-9][A-Za-z0-9&.'-]*){0,5})";
  static final List<RegExp> _companies = [
    RegExp('(?:IPO|[Pp]ublic [Ii]ssue) of $_name'),
    RegExp('(?:shares? of|in the IPO of) $_name'),
    RegExp('(?:for|towards|in) (?:the )?$_name (?:IPO|[Pp]ublic [Ii]ssue)'),
    RegExp('$_name IPO\\b'),
  ];
  static final RegExp _notName =
      rx(r'^(?:the|your|an?|this|upi|asba|rs|inr|dear|applied|ipo)$');

  static String? _company(String body) {
    for (final re in _companies) {
      final m = re.firstMatch(body);
      if (m == null) continue;
      final words = m.group(1)!.split(RegExp(r'\s+'))
        ..removeWhere(_notName.hasMatch);
      final name = words.join(' ').replaceAll(RegExp(r'[.\-]+$'), '');
      if (name.isNotEmpty) return name;
    }
    return null;
  }

  /// The IPO event in [body], or null.
  static IpoEvent? parse(String body, int receivedAt) {
    if (!_context.hasMatch(body) || _future.hasMatch(body)) return null;
    final IpoStage stage;
    if (_none.hasMatch(body)) {
      stage = IpoStage.notAllotted;
    } else if (_allotted.hasMatch(body)) {
      stage = IpoStage.allotted;
    } else if (_released.hasMatch(body)) {
      stage = IpoStage.released;
    } else if (_applied.hasMatch(body)) {
      stage = IpoStage.applied;
    } else {
      return null;
    }
    final amount = _first(_money, body);
    final shares = int.tryParse(_shares.firstMatch(body)?.group(1) ?? '');
    final company = _company(body);
    if (amount == null && company == null) return null;
    return IpoEvent(
      stage: stage,
      receivedAt: receivedAt,
      company: company,
      amountMinor: amount,
      shares: stage == IpoStage.allotted ? shares : null,
    );
  }
}

/// Reads insurer messages that name a policy.
abstract final class InsuranceParser {
  /// Insurer name by a pattern found in the sender or the text.
  static final Map<String, RegExp> _insurers = {
    'LIC': rx(r'\bLIC\b|licind|licindia|life\s+insurance\s+corporation'),
    'HDFC Life': rx(r'hdfc\s*life|hdfcli'),
    'ICICI Prudential': rx(r'icici\s*pru|icicip'),
    'SBI Life': rx(r'sbi\s*life|sbilif'),
    'Max Life': rx(r'max\s*life|maxlif|axismaxlife'),
    'Tata AIA': rx(r'tata\s*aia|tataai'),
    'Bajaj Allianz': rx(r'bajaj\s*allianz|bajajallianz'),
    'ICICI Lombard': rx(r'icici\s*lombard|icicilombard|icicil'),
    'HDFC ERGO': rx(r'hdfc\s*ergo|hdfceg'),
    'Star Health': rx(r'star\s*health|starhl'),
    'Niva Bupa': rx(r'niva\s*bupa|nivabu'),
    'Care Health': rx(r'care\s*(?:health\s*)?insurance|careinsurance|carehl'),
    'Acko': rx(r'\backo\b'),
    'Go Digit': rx(r'go\s*digit|godigit'),
  };

  static final RegExp _policy = rx(
    r'policy\s*(?:number|no\.?|#)\s*(?:is\s*)?[:\-]?\s*([A-Z0-9][A-Z0-9/\-]{3,30}\d)',
  );
  static final RegExp _sum = rx(
    '(?:sum\\s+(?:insured|assured)|cover(?:age)?(?:\\s+amount)?)\\s*(?:of|is|:|-)?\\s*$_amount',
  );
  static final RegExp _premium = rx(
    '(?:premium(?:\\s+amount)?(?:\\s+(?:of|is|due))?\\s*[:\\-]?\\s*$_amount)',
  );
  static final RegExp _premiumAfter =
      rx('$_amount\\s+(?:as\\s+|towards\\s+)?(?:\\w+\\s+)?premium');
  static final RegExp _date = rx(
    r'(?:due|renewal|renew\s+by|expir\w*|valid\s+(?:till|upto|up\s+to|until))\s*(?:date)?\s*(?:is|on|by|:|-)?\s*(\d{1,2})[\s\-/]([A-Za-z]{3,9}|\d{1,2})[\s\-/,]+(\d{4}|\d{2})\b',
  );
  static const _months = [
    'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
    'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
  ];

  static CivilDate? _dueDate(String body) {
    final m = _date.firstMatch(body);
    if (m == null) return null;
    final month = int.tryParse(m.group(2)!) ??
        _months.indexOf(m.group(2)!.substring(0, 3).toLowerCase()) + 1;
    var year = int.parse(m.group(3)!);
    if (year < 100) year += 2000;
    return CivilDate.tryCreate(year, month, int.parse(m.group(1)!));
  }

  static PolicyKind _kind(String insurer, String body) {
    final t = '$insurer $body'.toLowerCase();
    if (RegExp('health|mediclaim|medical').hasMatch(t)) {
      return PolicyKind.health;
    }
    if (RegExp(r'motor|vehicle|\bcar\b|two.?wheeler|bike').hasMatch(t)) {
      return PolicyKind.motor;
    }
    if (RegExp(r'\blife\b|\bterm\b|sum\s+assured|\blic\b|\baia\b|prudential')
        .hasMatch(t)) {
      return PolicyKind.life;
    }
    return PolicyKind.other;
  }

  /// The policy notice in [body] from [sender], or null. It needs a known
  /// insurer, a policy number and a premium, cover or date.
  static InsuranceNotice? parse(String body, String sender, int receivedAt) {
    final policy = _policy.firstMatch(body)?.group(1);
    if (policy == null) return null;
    final from = sender.contains('@')
        ? SenderKeys.candidates(sender).join(' ')
        : SenderKeys.smsHeader(sender);
    String? insurer;
    for (final e in _insurers.entries) {
      if (e.value.hasMatch(from)) {
        insurer = e.key;
        break;
      }
    }
    if (insurer == null) {
      for (final e in _insurers.entries) {
        if (e.value.hasMatch(body)) {
          insurer = e.key;
          break;
        }
      }
    }
    if (insurer == null) return null;
    final sum = _first(_sum, body);
    final premium = _first(_premium, body) ?? _first(_premiumAfter, body);
    final due = _dueDate(body);
    if (sum == null && premium == null && due == null) return null;
    return InsuranceNotice(
      insurer: insurer,
      policyLast4: policy.substring(policy.length - 4),
      kind: _kind(insurer, body),
      receivedAt: receivedAt,
      sumInsuredMinor: sum,
      premiumMinor: premium,
      dueDate: due,
    );
  }
}
