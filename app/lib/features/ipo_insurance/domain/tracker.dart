import 'package:parser_core/parser_core.dart';

/// One IPO application, built from its messages (FR-42-03).
class IpoApplication {
  /// Creates an application.
  const IpoApplication({
    required this.company,
    required this.stage,
    required this.updatedAt,
    this.amountMinor,
    this.shares,
  });

  /// Reads [toJson].
  factory IpoApplication.fromJson(Map<String, Object?> j) => IpoApplication(
        company: j['company']! as String,
        stage: IpoStage.values.byName(j['stage']! as String),
        updatedAt: j['updatedAt']! as int,
        amountMinor: j['amountMinor'] as int?,
        shares: j['shares'] as int?,
      );

  /// Company, or empty when no message named it.
  final String company;

  /// Furthest stage reported.
  final IpoStage stage;

  /// Latest message time, epoch ms.
  final int updatedAt;

  /// Amount applied for, paise.
  final int? amountMinor;

  /// Shares allotted.
  final int? shares;

  /// Storage form.
  Map<String, Object?> toJson() => {
        'company': company,
        'stage': stage.name,
        'updatedAt': updatedAt,
        'amountMinor': amountMinor,
        'shares': shares,
      };
}

/// One insurance policy, built from its messages (FR-42-04).
class InsurancePolicy {
  /// Creates a policy.
  const InsurancePolicy({
    required this.insurer,
    required this.policyLast4,
    required this.kind,
    required this.updatedAt,
    this.sumInsuredMinor,
    this.premiumMinor,
    this.dueEpochDay,
  });

  /// Reads [toJson].
  factory InsurancePolicy.fromJson(Map<String, Object?> j) => InsurancePolicy(
        insurer: j['insurer']! as String,
        policyLast4: j['policyLast4']! as String,
        kind: PolicyKind.values.byName(j['kind']! as String),
        updatedAt: j['updatedAt']! as int,
        sumInsuredMinor: j['sumInsuredMinor'] as int?,
        premiumMinor: j['premiumMinor'] as int?,
        dueEpochDay: j['dueEpochDay'] as int?,
      );

  /// Insurer's name.
  final String insurer;

  /// Last four characters of the policy number.
  final String policyLast4;

  /// Cover type.
  final PolicyKind kind;

  /// Latest message time, epoch ms.
  final int updatedAt;

  /// Sum insured, paise.
  final int? sumInsuredMinor;

  /// Premium, paise.
  final int? premiumMinor;

  /// Next premium or renewal date, days since 1970.
  final int? dueEpochDay;

  /// Storage form.
  Map<String, Object?> toJson() => {
        'insurer': insurer,
        'policyLast4': policyLast4,
        'kind': kind.name,
        'updatedAt': updatedAt,
        'sumInsuredMinor': sumInsuredMinor,
        'premiumMinor': premiumMinor,
        'dueEpochDay': dueEpochDay,
      };
}

String _companyKey(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'\b(limited|ltd|ipo)\b'), '')
    .replaceAll(RegExp('[^a-z0-9]'), '');

/// [apps] with [e] applied; unchanged when [e] cannot be placed (FR-42-03).
/// A message without a company joins the application of the same amount.
List<IpoApplication> applyIpo(List<IpoApplication> apps, IpoEvent e) {
  final name = e.company ?? '';
  var at = name.isEmpty
      ? -1
      : apps.indexWhere((a) => _companyKey(a.company) == _companyKey(name));
  if (at < 0 && e.amountMinor != null) {
    at = apps.indexWhere(
      (a) =>
          a.amountMinor == e.amountMinor && (name.isEmpty || a.company.isEmpty),
    );
  }
  if (at < 0) {
    // A release alone does not say what was applied for.
    if (name.isEmpty && e.stage != IpoStage.applied) return apps;
    return [
      ...apps,
      IpoApplication(
        company: name,
        stage: e.stage,
        updatedAt: e.receivedAt,
        amountMinor: e.amountMinor,
        shares: e.shares,
      ),
    ];
  }
  final old = apps[at];
  final next = IpoApplication(
    company: old.company.isEmpty ? name : old.company,
    stage: e.stage.index > old.stage.index ? e.stage : old.stage,
    updatedAt: e.receivedAt > old.updatedAt ? e.receivedAt : old.updatedAt,
    // The first block is what was applied for; later sums may be partial.
    amountMinor: old.amountMinor ?? e.amountMinor,
    shares: e.shares ?? old.shares,
  );
  return [...apps]..[at] = next;
}

/// [policies] with [n] applied; newer messages win field by field (FR-42-04).
List<InsurancePolicy> applyPolicy(
  List<InsurancePolicy> policies,
  InsuranceNotice n,
) {
  final d = n.dueDate;
  final due = d == null
      ? null
      : DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
  final at = policies.indexWhere(
    (p) => p.insurer == n.insurer && p.policyLast4 == n.policyLast4,
  );
  final old = at < 0 ? null : policies[at];
  final newer = old == null || n.receivedAt >= old.updatedAt;
  T? pick<T>(T? fresh, T? kept) => newer ? (fresh ?? kept) : (kept ?? fresh);
  final next = InsurancePolicy(
    insurer: n.insurer,
    policyLast4: n.policyLast4,
    kind: old == null || old.kind == PolicyKind.other ? n.kind : old.kind,
    updatedAt: newer ? n.receivedAt : old.updatedAt,
    sumInsuredMinor: pick(n.sumInsuredMinor, old?.sumInsuredMinor),
    premiumMinor: pick(n.premiumMinor, old?.premiumMinor),
    dueEpochDay: pick(due, old?.dueEpochDay),
  );
  return old == null ? [...policies, next] : ([...policies]..[at] = next);
}

/// Store of IPO applications and policies (FR-42-05).
abstract interface class TrackerRepository {
  /// Applications, newest first.
  Stream<List<IpoApplication>> watchIpos();

  /// Policies, soonest due first.
  Stream<List<InsurancePolicy>> watchPolicies();

  /// Reads [body] from [sender] for an IPO or policy update. True when
  /// something changed.
  Future<bool> capture(String body, String sender, int receivedAt);

  /// Deletes an application.
  Future<void> removeIpo(IpoApplication app);

  /// Deletes a policy.
  Future<void> removePolicy(InsurancePolicy policy);
}
