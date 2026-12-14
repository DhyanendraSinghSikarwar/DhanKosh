import 'package:parser_core/parser_core.dart';

/// One message to put in the ledger (FR-07-07).
class IngestItem {
  const IngestItem({
    required this.parsed,
    required this.sourceMessageId,
    this.rawText,
    this.subject,
    this.accountId,
    this.note,
    this.excluded = false,
    this.tags = const [],
    this.phoneLast4s = const {},
    this.transferDir,
  });

  final ParsedTransaction parsed;

  /// Id of the message in its source (SMS id, mail uid, `manual:<uuid>`...).
  final String sourceMessageId;
  final String? rawText;
  final String? subject;

  /// Forces the account (manual entries); skips `ensureAccount`.
  final int? accountId;
  final String? note;

  /// Restored as left out of totals (FR-10-24).
  final bool excluded;

  /// Restored tags (FR-08-29).
  final List<String> tags;
  final Set<String> phoneLast4s;

  /// Restored direction of a transfer row, +1 in or -1 out (FR-13-28).
  final int? transferDir;
}

enum IngestOutcome { inserted, merged, flagged, skipped }

class IngestResult {
  const IngestResult(this.outcome, {this.transactionId, this.reason});
  final IngestOutcome outcome;

  /// Row inserted, merged into, or flagged; null when skipped.
  final int? transactionId;

  /// Review reason or skip reason (`already_processed`, `deleted`).
  final String? reason;
}

/// Counts for "a new, b merged, c to review" (FR-07-16).
class IngestReport {
  const IngestReport(this.results);
  final List<IngestResult> results;

  int _n(IngestOutcome o) => results.where((r) => r.outcome == o).length;
  int get inserted => _n(IngestOutcome.inserted);
  int get merged => _n(IngestOutcome.merged);
  int get flagged => _n(IngestOutcome.flagged);
  int get skipped => _n(IngestOutcome.skipped);
}

/// What ingesting one item would do right now (FR-05-34).
enum PlanKind { added, merged, review, skipped }

/// A dry-run verdict: no row is written.
class IngestPlan {
  const IngestPlan(this.kind, {this.existingId, this.reason});

  final PlanKind kind;

  /// The row it merges into or is compared with.
  final int? existingId;

  /// Review reason or skip reason.
  final String? reason;
}
