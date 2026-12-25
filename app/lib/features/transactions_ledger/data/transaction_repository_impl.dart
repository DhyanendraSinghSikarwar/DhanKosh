import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:hisaab/core/db/app_database.dart';
import 'package:hisaab/core/db/enum_codec.dart';
import 'package:hisaab/core/db/tables/transactions.dart';
import 'package:hisaab/features/accounts_management/domain/account.dart';
import 'package:hisaab/features/accounts_management/domain/account_repository.dart';
import 'package:hisaab/features/categorization/domain/category_repository.dart';
import 'package:hisaab/features/categorization/domain/merchant_rule.dart';
import 'package:hisaab/features/dedup_review/domain/dedup_policy.dart';
import 'package:hisaab/features/dedup_review/domain/merge_rules.dart';
import 'package:hisaab/features/expense_tracking/domain/spend_calc.dart';
import 'package:hisaab/features/transactions_ledger/data/transaction_mappers.dart';
import 'package:hisaab/features/transactions_ledger/domain/ingest.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_filter.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:hisaab/features/transactions_ledger/domain/neutral_payees.dart';
import 'package:hisaab/features/transactions_ledger/domain/transaction_repository.dart';
import 'package:hisaab/features/transactions_ledger/domain/transfer_pairing.dart';
import 'package:hisaab/features/transactions_ledger/domain/tx_part.dart';
import 'package:parser_core/parser_core.dart';

/// The single ledger write path (FR-08-17, FR-07-07).
class TransactionRepositoryImpl implements TransactionRepository {
  TransactionRepositoryImpl(
    this._db, {
    required AccountRepository accounts,
    required CategoryRepository categories,
    DedupPolicy policy = const DedupPolicy(),
    int Function()? now,
  })  : _accounts = accounts,
        _categories = categories,
        _policy = policy,
        _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const rawTextCap = 20000;
  static const tombstoneChunk = 900;

  final AppDatabase _db;
  final AccountRepository _accounts;
  final CategoryRepository _categories;
  final DedupPolicy _policy;
  final int Function() _now;

  // ---------------------------------------------------------------- ingest

  @override
  Future<IngestResult> ingest(IngestItem item) async =>
      (await ingestBatch([item])).results.single;

  // FR-07-07, FR-08-17: one DB transaction per batch; throws roll back all.
  @override
  Future<IngestReport> ingestBatch(List<IngestItem> items) =>
      _db.transaction(() async {
        final rules = await _categories.loadRuleSet();
        final results = <IngestResult>[];
        for (final item in items) {
          results.add(await _ingestOne(item, rules));
        }
        return IngestReport(results);
      });

  /// Why [item] is not ingested at all: `already_processed`, `deleted` or
  /// `ignored_account`; null when it is.
  Future<String?> _skipReason(IngestItem item) async {
    final src = enumToDb(item.parsed.source);

    // FR-07-07 step 3 / FR-08-22: processed ids and tombstones.
    final processed = await (_db.select(_db.transactionSources)
          ..where(
            (s) =>
                s.source.equals(src) &
                s.sourceMessageId.equals(item.sourceMessageId),
          ))
        .getSingleOrNull();
    if (processed != null) return 'already_processed';
    final tomb = await (_db.select(_db.deletedMessages)
          ..where(
            (d) =>
                d.source.equals(src) & d.messageId.equals(item.sourceMessageId),
          ))
        .getSingleOrNull();
    if (tomb != null) return 'deleted';

    // FR-13-22: a message for an ignored account is dropped, unless the user
    // chose the account for it.
    final ignoredLast4 = item.parsed.accountLast4;
    if (item.accountId == null && ignoredLast4 != null) {
      final ignored = await (_db.select(_db.ignoredAccounts)
            ..where(
              (t) =>
                  t.bankName.equals(item.parsed.bankName) &
                  t.last4.equals(ignoredLast4),
            ))
          .getSingleOrNull();
      if (ignored != null) return 'ignored_account';
    }
    return null;
  }

  // FR-05-34
  @override
  Future<List<IngestPlan>> planBatch(List<IngestItem> items) async {
    final out = <IngestPlan>[];
    for (final item in items) {
      final skip = await _skipReason(item);
      if (skip != null) {
        out.add(IngestPlan(PlanKind.skipped, reason: skip));
        continue;
      }
      var p = item.parsed;
      if (await _isOwnCounterparty(p, item.phoneLast4s)) {
        p = p.copyWith(
          type: TransactionType.transfer,
          category: Category.transfer,
        );
      }
      final decision = await _policy.decide(p, await _candidates(p));
      out.add(
        switch (decision) {
          DedupNew() => const IngestPlan(PlanKind.added),
          DedupDuplicate(:final existingId) =>
            IngestPlan(PlanKind.merged, existingId: existingId),
          DedupPossible(:final existingId, :final reasonText) => IngestPlan(
              PlanKind.review,
              existingId: existingId,
              reason: reasonText,
            ),
        },
      );
    }
    return out;
  }

  Future<IngestResult> _ingestOne(IngestItem input, RuleSet rules) async {
    var item = input;
    final src = enumToDb(item.parsed.source);
    final skip = await _skipReason(item);
    if (skip != null) {
      return IngestResult(IngestOutcome.skipped, reason: skip);
    }

    // FR-13-25: money sent to or received from another of the user's own
    // accounts is an internal transfer, not spend or income.
    var p = item.parsed;
    int? ownDir;
    if (await _isOwnCounterparty(p, item.phoneLast4s)) {
      ownDir = p.type == TransactionType.credit ? 1 : -1;
      p = p.copyWith(
        type: TransactionType.transfer,
        category: Category.transfer,
      );
      item = IngestItem(
        parsed: p,
        sourceMessageId: item.sourceMessageId,
        rawText: item.rawText,
        subject: item.subject,
        accountId: item.accountId,
        note: item.note ?? TransferPairing.selfNote,
        excluded: item.excluded,
        tags: item.tags,
        phoneLast4s: item.phoneLast4s,
      );
    }

    // FR-08-32: a payee the user keeps out of spend and income.
    if (ownDir == null &&
        (p.type == TransactionType.debit || p.type == TransactionType.credit) &&
        NeutralPayees.matches(await _neutralEntries(), p.merchant, p.upiId)) {
      ownDir = p.type == TransactionType.credit ? 1 : -1;
      p = p.copyWith(
        type: TransactionType.transfer,
        category: Category.transfer,
      );
      item = IngestItem(
        parsed: p,
        sourceMessageId: item.sourceMessageId,
        rawText: item.rawText,
        subject: item.subject,
        accountId: item.accountId,
        note: item.note ?? neutralPayeeNote,
        excluded: item.excluded,
        tags: item.tags,
        phoneLast4s: item.phoneLast4s,
      );
    }

    // FR-09-10: merchant rule (never for transfers).
    final rule = rules.ruleFor(
      merchant: p.merchant,
      upiId: p.upiId,
      type: p.type,
    );
    if (rule != null) {
      p = withCategory(
        p,
        rule.customCategoryId != null ? Category.other : rule.category,
      );
    }

    final candidates = await _candidates(p);
    var decision = await _policy.decide(p, candidates);
    // FR-05-36: a statement already covers this account for that day, so a
    // text or mail entry it did not match is not added.
    if (decision is! DedupDuplicate &&
        (p.source == Source.sms || p.source == Source.email) &&
        await _coveredByStatement(p)) {
      return const IngestResult(
        IngestOutcome.skipped,
        reason: 'covered_by_statement',
      );
    }
    final accountId = item.accountId ??
        await _payeeAccount(p.merchant, p.upiId) ??
        await _accounts.ensureAccount(p, phoneLast4s: item.phoneLast4s);

    // FR-08-13: a bank message for a hand-entered transfer folds into its leg.
    if (decision is DedupNew) {
      final leg = await _manualLegFor(p, accountId);
      if (leg != null) decision = DedupDuplicate(leg, DuplicateReason.fuzzy);
    }

    // The matcher has judged this message a new transaction. When its hash is
    // already taken (two ₹20 teas on one card in a day, two payments through an
    // app), it is stored under a hash of its own and not absorbed into the
    // other row (FR-04-23, FR-07-18, FR-07-21).
    var newHash = p.transactionHash;
    if (decision is DedupNew) {
      final taken =
          candidates.any((c) => c.transactionHash == p.transactionHash);
      if (taken) newHash = '${p.transactionHash}#$src:${item.sourceMessageId}';
    }

    int txId;
    IngestOutcome outcome;
    String? reason;
    switch (decision) {
      case DedupDuplicate(:final existingId):
        txId = existingId;
        outcome = IngestOutcome.merged;
        final known = candidates.where((c) => c.id == existingId);
        await _merge(
          known.isNotEmpty ? known.first : await _loadCandidate(existingId),
          p,
          accountId,
          rule,
        );
      case DedupPossible(:final existingId, :final reasonText):
        outcome = IngestOutcome.flagged;
        reason = reasonText;
        txId = await _insert(
          p,
          item,
          accountId,
          hash: '${p.transactionHash}#$src:${item.sourceMessageId}',
          flagged: (existingId, reasonText),
          rule: rule,
          transferDir: ownDir ?? item.transferDir,
        );
      case DedupNew():
        outcome = IngestOutcome.inserted;
        txId = await _insert(
          p,
          item,
          accountId,
          hash: newHash,
          rule: rule,
          transferDir: ownDir ?? item.transferDir,
        );
    }

    if (outcome == IngestOutcome.inserted && item.tags.isNotEmpty) {
      await setTags(txId, item.tags);
    }

    final accountForPair = outcome == IngestOutcome.inserted
        ? (await (_db.select(_db.transactions)..where((t) => t.id.equals(txId)))
                .getSingle())
            .accountId
        : null;
    if (accountForPair != null) await _pairTransfers(txId);

    // FR-07-07 step 8: always record the source so a rescan is idempotent.
    final raw = item.rawText;
    await _db.into(_db.transactionSources).insert(
          TransactionSourcesCompanion.insert(
            transactionId: txId,
            source: src,
            sourceMessageId: item.sourceMessageId,
            sender: p.sender,
            parsedHash: p.transactionHash,
            rawText: Value(
              raw != null && raw.length > rawTextCap
                  ? raw.substring(0, rawTextCap)
                  : raw,
            ),
            receivedAt: p.messageTimestamp,
            subject: Value(item.subject),
          ),
        );

    // Step 9: flagged rows stay out of balances.
    if (outcome != IngestOutcome.flagged) {
      final row = await (_db.select(_db.transactions)
            ..where((t) => t.id.equals(txId)))
          .getSingle();
      await _applyBalance(p, row.accountId ?? accountId);
    }
    return IngestResult(outcome, transactionId: txId, reason: reason);
  }

  /// Debit-card messages state the linked bank account's balance; credit
  /// cards state a limit, never a balance (memory 13 3.5).
  Future<void> _applyBalance(ParsedTransaction p, int? accountId) async {
    if (accountId == null) return;
    var target = accountId;
    if (p.isDebitCard) {
      final linked = (await _accounts.byId(accountId))?.linkedAccountId;
      if (linked != null) target = linked;
    }
    final isCredit = p.accountKind == AccountKind.card && !p.isDebitCard;
    await _accounts.updateBalance(
      target,
      balanceMinor: isCredit ? null : p.balanceMinor,
      limitMinor: p.availableLimitMinor,
      at: p.transactionTime,
    );
  }

  // FR-08-13: same amount, direction and account within 36 h of a leg
  // that has an `xfer-out:` / `xfer-in:` source.
  static const int manualLegWindowMs = 36 * 60 * 60 * 1000;

  Future<int?> _manualLegFor(ParsedTransaction p, int? accountId) async {
    if (accountId == null ||
        (p.type != TransactionType.debit && p.type != TransactionType.credit)) {
      return null;
    }
    final prefix = p.type == TransactionType.debit ? 'xfer-out:' : 'xfer-in:';
    final rows = await _db.customSelect(
      'SELECT t.id AS id, t.timestamp AS ts FROM transactions t '
      "WHERE t.type = 'TRANSFER' AND t.account_id = ? AND t.amount_minor = ? "
      'AND t.timestamp BETWEEN ? AND ? AND t.id IN '
      '(SELECT transaction_id FROM transaction_sources '
      "WHERE source_message_id LIKE ? || '%')",
      variables: [
        Variable<int>(accountId),
        Variable<int>(p.amountMinor),
        Variable<int>(p.transactionTime - manualLegWindowMs),
        Variable<int>(p.transactionTime + manualLegWindowMs),
        Variable<String>(prefix),
      ],
      readsFrom: {_db.transactions, _db.transactionSources},
    ).get();
    if (rows.isEmpty) return null;
    rows.sort(
      (a, b) => (a.read<int>('ts') - p.transactionTime)
          .abs()
          .compareTo((b.read<int>('ts') - p.transactionTime).abs()),
    );
    return rows.first.read<int>('id');
  }

  Future<DedupCandidate> _loadCandidate(int id) async {
    final r = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    final srcs = await (_db.select(_db.transactionSources)
          ..where((s) => s.transactionId.equals(id)))
        .get();
    return toCandidate(r, srcs);
  }

  Future<void> _pairTransfers(int id) async {
    final row = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final cands = await (_db.select(_db.transactions)
          ..where(
            (t) =>
                t.amountMinor.equals(row.amountMinor) &
                t.id.equals(id).not() &
                t.needsReview.equals(false) &
                t.timestamp.isBetweenValues(
                  row.timestamp - TransferPairing.fetchWindowMs,
                  row.timestamp + TransferPairing.fetchWindowMs,
                ),
          ))
        .get();
    if (cands.isEmpty) return;
    final loans = await (_db.select(_db.accounts)
          ..where((a) => a.accountType.equals('LOAN')))
        .get();
    final marks = TransferPairing.pair(
      tx: toLedgerTx(row),
      candidates: cands.map(toLedgerTx),
      loanAccountIds: {for (final a in loans) a.id},
    );
    for (final m in marks) {
      final r = m.id == id ? row : cands.firstWhere((c) => c.id == m.id);
      await _patch(
        m.id,
        TransactionsCompanion(
          type: Value(enumToDb(TransactionType.transfer)),
          category: Value(enumToDb(Category.transfer)),
          note: Value(r.note ?? m.note),
          // FR-13-28: remember which way the money moved before the row
          // stopped being a credit or a debit.
          transferDir: Value(
            r.transferDir ??
                (r.type == enumToDb(TransactionType.credit)
                    ? 1
                    : r.type == enumToDb(TransactionType.debit)
                        ? -1
                        : null),
          ),
        ),
      );
    }
  }

  @override
  Future<List<int>> addOwnTransfer({
    required int? fromAccountId,
    required int? toAccountId,
    required int amountMinor,
    required int timestamp,
    String? note,
  }) =>
      _db.transaction(() async {
        if (amountMinor <= 0 ||
            (fromAccountId == null && toAccountId == null)) {
          throw ArgumentError('amount > 0 and at least one account');
        }
        final from =
            fromAccountId == null ? null : await _accounts.byId(fromAccountId);
        final to =
            toAccountId == null ? null : await _accounts.byId(toAccountId);
        final pair = '${_now()}-${Random().nextInt(1 << 31).toRadixString(36)}';
        final ids = <int>[];
        Future<void> leg(Account a, Account? other, {required bool out}) async {
          final hash = 'manual-xfer:$pair:${out ? 'out' : 'in'}';
          final id = await _db.into(_db.transactions).insert(
                TransactionsCompanion.insert(
                  amountMinor: amountMinor,
                  currency: 'INR',
                  type: enumToDb(TransactionType.transfer),
                  bankName: a.bankName,
                  accountLast4: Value(a.last4),
                  accountKind: enumToDb(a.kind),
                  accountId: Value(a.id),
                  merchant: Value(
                    other == null
                        ? null
                        : '${out ? 'To' : 'From'} ${other.label}',
                  ),
                  channel: enumToDb(Channel.other),
                  timestamp: timestamp,
                  hasExplicitTime: true,
                  category: enumToDb(Category.transfer),
                  transactionHash: hash,
                  confidence: 1,
                  // FR-10-19: a payment to a card is a bill payment, so the
                  // bank leg counts once as cash spend.
                  note: Value(
                    out && other?.kind == AccountKind.card
                        ? (note == null || note.isEmpty
                            ? TransferPairing.cardBillNote
                            : '${TransferPairing.cardBillNote}: $note')
                        : note,
                  ),
                  createdAt: _now(),
                  inrMinor: Value(amountMinor),
                ),
              );
          await _db.into(_db.transactionSources).insert(
                TransactionSourcesCompanion.insert(
                  transactionId: id,
                  source: enumToDb(Source.manual),
                  sourceMessageId: '${out ? 'xfer-out:' : 'xfer-in:'}$pair',
                  sender: 'Manual',
                  parsedHash: hash,
                  receivedAt: _now(),
                ),
              );
          ids.add(id);
        }

        if (from != null) await leg(from, to, out: true);
        if (to != null) await leg(to, from, out: false);
        return ids;
      });

  Future<List<DedupCandidate>> _candidates(ParsedTransaction p) async {
    const span = DedupPolicy.statementWindowMillis;
    final ref = p.referenceNumber;
    final conds = <Expression<bool>>[
      _db.transactions.transactionHash.equals(p.transactionHash),
      _db.transactions.id.isInQuery(
        _db.selectOnly(_db.transactionSources)
          ..addColumns([_db.transactionSources.transactionId])
          ..where(_db.transactionSources.parsedHash.equals(p.transactionHash)),
      ),
      _db.transactions.timestamp.isBetweenValues(
            p.transactionTime - span,
            p.transactionTime + span,
          ) &
          _db.transactions.amountMinor.isBetweenValues(
            max(0, p.amountMinor - 99),
            p.amountMinor + 99,
          ),
      if (ref != null && ref.isNotEmpty)
        _db.transactions.referenceNumber.equals(ref),
      // The same reference written another way: extra leading zeros, a short
      // prefix such as "UPI" (FR-07-19).
      if (DuplicateMatcher.normalizeReference(ref) case final n?)
        _db.transactions.referenceNumber.like('%$n'),
    ];
    final rows = await (_db.select(_db.transactions)
          ..where(
            (t) => t.needsReview.equals(false) & conds.reduce((a, b) => a | b),
          ))
        .get();
    if (rows.isEmpty) return const [];
    final srcs = await (_db.select(_db.transactionSources)
          ..where((s) => s.transactionId.isIn(rows.map((r) => r.id))))
        .get();
    return [
      for (final r in rows)
        toCandidate(r, srcs.where((s) => s.transactionId == r.id).toList()),
    ];
  }

  Future<int> _insert(
    ParsedTransaction p,
    IngestItem item,
    int? accountId, {
    required String hash,
    required MerchantRule? rule,
    (int, String)? flagged,
    int? transferDir,
  }) {
    return _db.into(_db.transactions).insert(
          TransactionsCompanion.insert(
            transferDir: Value(transferDir),
            amountMinor: p.amountMinor,
            currency: p.currency,
            type: enumToDb(p.type),
            bankName: p.bankName,
            accountLast4: Value(p.accountLast4),
            accountKind: enumToDb(p.accountKind),
            accountId: Value(accountId),
            merchant: Value(p.merchant),
            upiId: Value(p.upiId),
            referenceNumber: Value(p.referenceNumber),
            channel: enumToDb(p.channel),
            balanceMinor: Value(p.balanceMinor),
            availableLimitMinor: Value(p.availableLimitMinor),
            timestamp: p.transactionTime,
            hasExplicitTime: p.hasExplicitTime,
            category: enumToDb(p.category),
            transactionHash: hash,
            confidence: p.confidence,
            needsReview: Value(flagged != null),
            excluded: Value(item.excluded),
            duplicateOfId: Value(flagged?.$1),
            reviewReason: Value(flagged?.$2),
            note: Value(
              item.note ??
                  (p.type == TransactionType.transfer &&
                          p.accountKind == AccountKind.account
                      ? TransferPairing.cardBillNote
                      : null),
            ),
            createdAt: _now(),
            subcategory: Value(rule?.subcategory),
            customCategoryId: Value(rule?.customCategoryId),
            // Forex conversion is not wired yet: INR rows only (FR-08-18).
            inrMinor: Value(p.currency == 'INR' ? p.amountMinor : null),
          ),
        );
  }

  // FR-07-09: keep stored values, fill gaps from the message.
  Future<void> _merge(
    DedupCandidate c,
    ParsedTransaction p,
    int? accountId,
    MerchantRule? rule,
  ) async {
    final m = mergeInto(c, p);
    final row = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(c.id)))
        .getSingle();
    // FR-07-24: a bank message's account beats the one a statement's header
    // gave the row.
    final statementOnly =
        c.sources.isNotEmpty && c.sources.every((s) => s == Source.statement);
    final bankSays = p.source == Source.sms || p.source == Source.email;
    final adopt = p.source != Source.app &&
        accountId != null &&
        (row.accountId == null ||
            (statementOnly && bankSays && row.accountId != accountId));
    final account =
        adopt && row.accountId != null ? await _accounts.byId(accountId) : null;
    final keepsOwn = row.subcategory == null &&
        row.customCategoryId == null &&
        rule != null &&
        m.category == rule.category;
    await (_db.update(_db.transactions)..where((t) => t.id.equals(c.id))).write(
      TransactionsCompanion(
        amountMinor: Value(m.amountMinor),
        merchant: Value(m.merchant),
        upiId: Value(m.upiId),
        referenceNumber: Value(m.referenceNumber),
        balanceMinor: Value(m.balanceMinor),
        availableLimitMinor: Value(m.availableLimitMinor),
        accountLast4:
            account == null ? Value(m.accountLast4) : Value(account.last4),
        bankName:
            account == null ? const Value.absent() : Value(account.bankName),
        type: Value(enumToDb(m.type)),
        category: Value(enumToDb(m.category)),
        timestamp: Value(m.timestamp),
        hasExplicitTime: Value(m.hasExplicitTime),
        confidence: Value(m.confidence),
        inrMinor: Value(
          row.currency == 'INR' ? m.amountMinor : row.inrMinor,
        ),
        accountId: adopt ? Value(accountId) : const Value.absent(),
        subcategory: keepsOwn ? Value(rule.subcategory) : const Value.absent(),
        customCategoryId:
            keepsOwn ? Value(rule.customCategoryId) : const Value.absent(),
      ),
    );
  }

  @override
  Future<IngestResult> addManual({
    required int amountMinor,
    required TransactionType type,
    required int timestamp,
    int? accountId,
    String? merchant,
    Category category = Category.other,
    String? reference,
    String? note,
    String? sourceMessageId,
  }) async {
    final account = accountId == null ? null : await _accounts.byId(accountId);
    final id = sourceMessageId ??
        'manual:$timestamp-${Random().nextInt(1 << 31).toRadixString(36)}';
    final bank = account?.bankName ?? 'Cash / other';
    return await ingest(
      IngestItem(
        parsed: ParsedTransaction(
          amountMinor: amountMinor,
          currency: 'INR',
          type: type,
          bankName: bank,
          accountLast4: account?.last4,
          accountKind: account?.kind ?? AccountKind.account,
          merchant: merchant,
          upiId: null,
          referenceNumber: reference,
          channel: Channel.other,
          balanceMinor: null,
          availableLimitMinor: null,
          transactionTime: timestamp,
          hasExplicitTime: true,
          category: category,
          source: Source.manual,
          sender: bank,
          messageTimestamp: _now(),
          confidence: 1,
          transactionHash: id,
        ),
        sourceMessageId: id,
        accountId: accountId,
        note: note,
      ),
    );
  }

  // FR-38-11
  @override
  Future<IngestResult> addFromMessage({
    required Source source,
    required String sourceMessageId,
    required String sender,
    required String rawText,
    required int amountMinor,
    required TransactionType type,
    required int timestamp,
    String currency = 'INR',
    int? accountId,
    String? merchant,
    String? upiId,
    Category category = Category.other,
    String? reference,
    String? note,
    Channel channel = Channel.other,
  }) async {
    final account = accountId == null ? null : await _accounts.byId(accountId);
    return await ingest(
      IngestItem(
        parsed: ParsedTransaction(
          amountMinor: amountMinor,
          currency: currency,
          type: type,
          bankName: account?.bankName ?? sender,
          accountLast4: account?.last4,
          accountKind: account?.kind ?? AccountKind.account,
          merchant: merchant,
          upiId: upiId,
          referenceNumber: reference,
          channel: channel,
          balanceMinor: null,
          availableLimitMinor: null,
          transactionTime: timestamp,
          hasExplicitTime: false,
          category: category,
          source: source,
          sender: sender,
          messageTimestamp: timestamp,
          confidence: 1,
          transactionHash: TransactionHasher.hash(
            amountMinor,
            type,
            account?.last4,
            civilDateOf(timestamp, const Duration(hours: 5, minutes: 30)),
            reference,
          ),
        ),
        sourceMessageId: sourceMessageId,
        rawText: rawText,
        accountId: accountId,
        note: note,
      ),
    );
  }

  // --------------------------------------------------------------- edits

  Future<void> _patch(int id, TransactionsCompanion c) =>
      (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(c);

  // FR-09-05/06/07
  @override
  Future<void> setCategory(
    List<int> ids,
    Category category, {
    int? customCategoryId,
    String? subcategory,
  }) =>
      _db.transaction(() async {
        final stored = customCategoryId != null ? Category.other : category;
        final keys = <String>{};
        for (final id in ids) {
          final row = await (_db.select(_db.transactions)
                ..where((t) => t.id.equals(id)))
              .getSingleOrNull();
          if (row == null) continue;
          await _patch(
            id,
            TransactionsCompanion(
              category: Value(enumToDb(stored)),
              subcategory: Value(subcategory),
              customCategoryId: Value(customCategoryId),
            ),
          );
          if (row.type != 'TRANSFER' && customCategoryId == null) {
            final k = MerchantRule.keyOf(row.merchant, row.upiId);
            if (k != null) keys.add(k);
          }
        }
        for (final k in keys) {
          if (await _categories.learn(k, category, at: _now())) {
            await _db.customUpdate(
              'UPDATE transactions SET category = ? '
              "WHERE category = 'OTHER' AND type IN ('DEBIT','CREDIT','INVESTMENT') "
              'AND (LOWER(TRIM(merchant)) = ? '
              'OR (merchant IS NULL AND LOWER(TRIM(upi_id)) = ?))',
              variables: [
                Variable<String>(enumToDb(category)),
                Variable<String>(k),
                Variable<String>(k),
              ],
              updates: {_db.transactions},
            );
          }
        }
      });

  @override
  Future<void> setSubcategory(int id, String? subcategory) =>
      _patch(id, TransactionsCompanion(subcategory: Value(subcategory)));

  // FR-09-20
  @override
  Future<void> setMerchantAlias(int id, String? alias) async {
    final r = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final key = r == null ? null : MerchantRule.keyOf(r.merchant, r.upiId);
    if (key == null) return;
    final a = alias?.trim();
    if (a == null || a.isEmpty) {
      await (_db.delete(_db.merchantAliases)
            ..where((t) => t.merchantKey.equals(key)))
          .go();
    } else {
      await _db.into(_db.merchantAliases).insertOnConflictUpdate(
            MerchantAliasesCompanion.insert(
              merchantKey: key,
              alias: a,
              updatedAt: _now(),
            ),
          );
    }
    // Lists listen to `transactions`; tell them the names changed.
    _db.markTablesUpdated({_db.transactions});
  }

  @override
  Future<Map<String, String>> merchantAliasMap() => _aliases();

  @override
  Future<void> restoreMerchantAlias(String key, String alias) async {
    final have = await (_db.select(_db.merchantAliases)
          ..where((t) => t.merchantKey.equals(key)))
        .getSingleOrNull();
    if (have != null || key.isEmpty || alias.trim().isEmpty) return;
    await _db.into(_db.merchantAliases).insert(
          MerchantAliasesCompanion.insert(
            merchantKey: key,
            alias: alias.trim(),
            updatedAt: _now(),
          ),
        );
    _db.markTablesUpdated({_db.transactions});
  }

  @override
  Future<Set<String>> neutralPayeeEntries() => _neutralEntries();

  Future<Map<String, String>> _aliases() async => {
        for (final a in await _db.select(_db.merchantAliases).get())
          a.merchantKey: a.alias,
      };

  // FR-08-29
  static List<String> cleanTags(List<String> raw) {
    final seen = <String>{};
    final out = <String>[];
    for (final r in raw) {
      var t = r.trim().replaceAll(RegExp('^#+'), '').trim();
      if (t.length > 30) t = t.substring(0, 30);
      if (t.isEmpty || !seen.add(t.toLowerCase())) continue;
      out.add(t);
      if (out.length == 10) break;
    }
    return out;
  }

  @override
  Future<void> setTags(int id, List<String> tags) async {
    await _db.transaction(() async {
      await (_db.delete(_db.transactionTags)
            ..where((t) => t.transactionId.equals(id)))
          .go();
      for (final name in cleanTags(tags)) {
        await _db.into(_db.tags).insert(
              TagsCompanion.insert(name: name),
              mode: InsertMode.insertOrIgnore,
            );
        final tag = await (_db.select(_db.tags)
              ..where((t) => t.name.equals(name)))
            .getSingle();
        await _db.into(_db.transactionTags).insert(
              TransactionTagsCompanion.insert(
                transactionId: id,
                tagId: tag.id,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      await _db.customStatement(
        'DELETE FROM tags WHERE id NOT IN '
        '(SELECT tag_id FROM transaction_tags)',
      );
    });
    _db.markTablesUpdated({_db.transactions});
  }

  @override
  Future<void> setReceipt(int id, String? fileName) =>
      _patch(id, TransactionsCompanion(receipt: Value(fileName)));

  // FR-41-02
  @override
  Future<void> setParts(int id, List<TxPart> parts) async {
    final r = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (r == null) return;
    if (parts.isNotEmpty) {
      if (r.currency != 'INR') throw ArgumentError('Only rupee payments');
      final err = TxPart.validate(r.amountMinor, parts);
      if (err != null) throw ArgumentError(err);
    }
    await _db.transaction(() async {
      await (_db.delete(_db.txParts)..where((t) => t.transactionId.equals(id)))
          .go();
      for (final p in parts) {
        await _db.into(_db.txParts).insert(
              TxPartsCompanion.insert(
                transactionId: id,
                category: enumToDb(p.category),
                amountMinor: p.amountMinor,
              ),
            );
      }
    });
    _db.markTablesUpdated({_db.transactions});
  }

  Future<Map<int, List<TxPart>>> _partMap() async {
    final out = <int, List<TxPart>>{};
    for (final r in await _db.select(_db.txParts).get()) {
      out.putIfAbsent(r.transactionId, () => []).add(
            TxPart(
              enumFromDb(Category.values, r.category, Category.other),
              r.amountMinor,
            ),
          );
    }
    return out;
  }

  @override
  Future<List<String>> allTags() async => [
        for (final r in await _db.customSelect(
          'SELECT g.name AS name FROM tags g '
          'JOIN transaction_tags x ON x.tag_id = g.id '
          'GROUP BY g.id ORDER BY COUNT(*) DESC, g.name',
          readsFrom: {_db.tags, _db.transactionTags},
        ).get())
          r.read<String>('name'),
      ];

  Future<Map<int, List<String>>> _tagMap() async {
    final out = <int, List<String>>{};
    final rows = await _db.customSelect(
      'SELECT x.transaction_id AS id, g.name AS name FROM transaction_tags x '
      'JOIN tags g ON g.id = x.tag_id ORDER BY g.name',
      readsFrom: {_db.tags, _db.transactionTags},
    ).get();
    for (final r in rows) {
      out.putIfAbsent(r.read<int>('id'), () => []).add(r.read<String>('name'));
    }
    return out;
  }

  @override
  Future<void> setExcluded(List<int> ids, {required bool excluded}) async {
    for (final id in ids) {
      await _patch(id, TransactionsCompanion(excluded: Value(excluded)));
    }
  }

  @override
  Future<void> setNote(int id, String? note) {
    final n = note?.trim();
    return _patch(
      id,
      TransactionsCompanion(note: Value(n == null || n.isEmpty ? null : n)),
    );
  }

  // FR-08-24: payee -> account map, in the settings table (no schema change).
  static const _payeePrefix = 'payee_account:';

  /// Whether the other party of [p] is one of the user's accounts: its stated
  /// digits match exactly one own account of a different number, or the payee
  /// UPI number ends in the user's own phone digits.
  Future<bool> _isOwnCounterparty(
    ParsedTransaction p,
    Set<String> ownTails,
  ) async {
    if (p.type != TransactionType.debit && p.type != TransactionType.credit) {
      return false;
    }
    if (p.accountKind != AccountKind.account) return false;
    final upi = p.upiId;
    if (upi != null && ownTails.isNotEmpty) {
      final local = upi.split('@').first;
      if (RegExp(r'^\d{10}$').hasMatch(local) &&
          ownTails.contains(local.substring(6))) {
        return true;
      }
    }
    final other = p.counterpartyLast4;
    if (other == null || other == p.accountLast4) return false;
    final own = await (_db.select(_db.accounts)
          ..where(
            (t) =>
                t.last4.equals(other) &
                t.kind.equals(enumToDb(AccountKind.account)) &
                t.mergedIntoId.isNull(),
          ))
        .get();
    return own.length == 1;
  }

  Future<int?> _payeeAccount(String? merchant, String? upiId) async {
    final key = MerchantRule.keyOf(merchant, upiId);
    if (key == null || key.isEmpty) return null;
    final row = await (_db.select(_db.settings)
          ..where((t) => t.key.equals('$_payeePrefix$key')))
        .getSingleOrNull();
    final id = int.tryParse(row?.value ?? '');
    if (id == null) return null;
    final a = await _accounts.byId(id);
    return a == null || a.mergedIntoId != null ? null : id;
  }

  @override
  Future<void> setAccount(
    int id,
    int? accountId, {
    bool rememberPayee = false,
  }) async {
    if (rememberPayee && accountId != null) {
      final row = await byId(id);
      final key =
          row == null ? null : MerchantRule.keyOf(row.merchant, row.upiId);
      if (key != null && key.isNotEmpty) {
        await _db.into(_db.settings).insertOnConflictUpdate(
              SettingsCompanion.insert(
                key: '$_payeePrefix$key',
                value: '$accountId',
              ),
            );
      }
    }
    final a = accountId == null ? null : await _accounts.byId(accountId);
    await _patch(
      id,
      TransactionsCompanion(
        accountId: Value(accountId),
        accountLast4: a == null ? const Value.absent() : Value(a.last4),
      ),
    );
  }

  Future<Set<String>> _neutralEntries() async {
    final row = await (_db.select(_db.settings)
          ..where((t) => t.key.equals(neutralPayeesKey.name)))
        .getSingleOrNull();
    if (row == null) return const {};
    try {
      return (jsonDecode(row.value) as List).cast<String>().toSet();
    } on Object {
      return const {};
    }
  }

  Future<void> _writeNeutral(Set<String> entries) =>
      _db.into(_db.settings).insertOnConflictUpdate(
            SettingsCompanion.insert(
              key: neutralPayeesKey.name,
              value: jsonEncode(entries.toList()..sort()),
            ),
          );

  // FR-08-32
  @override
  Future<int> markPayeeNeutral(String name) => _db.transaction(() async {
        final key = NeutralPayees.keyOf(name);
        if (key.isEmpty) return 0;
        final entries = {...await _neutralEntries(), key};
        await _writeNeutral(entries);
        final rows = await (_db.select(_db.transactions)
              ..where(
                (t) =>
                    t.type.isIn([
                      enumToDb(TransactionType.debit),
                      enumToDb(TransactionType.credit),
                    ]) &
                    t.needsReview.equals(false),
              ))
            .get();
        var n = 0;
        for (final r in rows) {
          if (!NeutralPayees.matches({key}, r.merchant, r.upiId)) continue;
          await (_db.update(_db.transactions)..where((t) => t.id.equals(r.id)))
              .write(
            TransactionsCompanion(
              type: Value(enumToDb(TransactionType.transfer)),
              category: Value(enumToDb(Category.transfer)),
              note: Value(r.note ?? neutralPayeeNote),
              transferDir: Value(
                r.type == enumToDb(TransactionType.credit) ? 1 : -1,
              ),
            ),
          );
          n++;
        }
        return n;
      });

  @override
  Future<int> unmarkPayeeNeutral(String name) => _db.transaction(() async {
        final key = NeutralPayees.keyOf(name);
        final entries = {...await _neutralEntries()}..remove(key);
        await _writeNeutral(entries);
        final rows = await (_db.select(_db.transactions)
              ..where((t) => t.note.equals(neutralPayeeNote)))
            .get();
        var n = 0;
        for (final r in rows) {
          if (!NeutralPayees.matches({key}, r.merchant, r.upiId)) continue;
          if (NeutralPayees.matches(entries, r.merchant, r.upiId)) continue;
          await (_db.update(_db.transactions)..where((t) => t.id.equals(r.id)))
              .write(
            TransactionsCompanion(
              type: Value(
                enumToDb(
                  r.transferDir == 1
                      ? TransactionType.credit
                      : TransactionType.debit,
                ),
              ),
              category: Value(enumToDb(Category.other)),
              note: const Value(null),
              transferDir: const Value(null),
            ),
          );
          n++;
        }
        return n;
      });

  static const _coverPrefix = 'stmt_cover:';

  static String _bankKey(String bank) =>
      bank.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  static bool _sameBank(String a, String b) {
    final x = _bankKey(a);
    final y = _bankKey(b);
    return x.isNotEmpty && y.isNotEmpty && (x.startsWith(y) || y.startsWith(x));
  }

  Future<List<List<int>>> _coverage(String bank, String last4) async {
    final rows = await (_db.select(_db.settings)
          ..where((t) => t.key.like('$_coverPrefix%|$last4')))
        .get();
    final out = <List<int>>[];
    for (final r in rows) {
      final b =
          r.key.substring(_coverPrefix.length, r.key.length - last4.length - 1);
      if (!_sameBank(b, bank)) continue;
      try {
        for (final e in (jsonDecode(r.value) as List)) {
          final l = (e as List).cast<int>();
          out.add([l[0], l[1]]);
        }
      } on Object {
        // Unreadable value: ignored.
      }
    }
    return out;
  }

  Future<bool> _coveredByStatement(ParsedTransaction p) async {
    final last4 = p.accountLast4;
    if (last4 == null || last4.isEmpty) return false;
    for (final r in await _coverage(p.bankName, last4)) {
      if (p.transactionTime >= r[0] && p.transactionTime <= r[1]) return true;
    }
    return false;
  }

  // FR-05-36
  @override
  Future<int> applyStatementCoverage({
    required String bankName,
    required String last4,
    required int fromMs,
    required int toMs,
  }) =>
      _db.transaction(() async {
        // Remember the period (merged with earlier ones).
        final key = '$_coverPrefix$bankName|$last4';
        final existing = await (_db.select(_db.settings)
              ..where((t) => t.key.equals(key)))
            .getSingleOrNull();
        final ranges = <List<int>>[];
        if (existing != null) {
          try {
            for (final e in (jsonDecode(existing.value) as List)) {
              final l = (e as List).cast<int>();
              ranges.add([l[0], l[1]]);
            }
          } on Object {
            ranges.clear();
          }
        }
        ranges
          ..add([fromMs, toMs])
          ..sort((a, b) => a[0].compareTo(b[0]));
        final merged = <List<int>>[];
        for (final r in ranges) {
          if (merged.isNotEmpty && r[0] <= merged.last[1] + 1) {
            if (r[1] > merged.last[1]) merged.last[1] = r[1];
          } else {
            merged.add([r[0], r[1]]);
          }
        }
        await _db.into(_db.settings).insertOnConflictUpdate(
              SettingsCompanion.insert(key: key, value: jsonEncode(merged)),
            );
        // Remove what the statement replaces.
        final rows = await (_db.select(_db.transactions)
              ..where(
                (t) =>
                    t.accountLast4.equals(last4) &
                    t.timestamp.isBetweenValues(fromMs, toMs) &
                    t.note.isNull() &
                    t.receipt.isNull(),
              ))
            .get();
        final drop = <int>[];
        for (final r in rows) {
          if (!_sameBank(r.bankName, bankName)) continue;
          final srcs = await (_db.select(_db.transactionSources)
                ..where((s) => s.transactionId.equals(r.id)))
              .get();
          if (srcs.isEmpty) continue;
          if (await _hasUserData(r)) continue;
          final onlyMessages = srcs.every(
            (s) =>
                s.source == enumToDb(Source.sms) ||
                s.source == enumToDb(Source.email),
          );
          if (onlyMessages) drop.add(r.id);
        }
        if (drop.isEmpty) return 0;
        return await deleteTransactions(drop);
      });

  @override
  Future<int?> statementCoveredUntil({
    required String bankName,
    required String last4,
  }) async {
    int? until;
    for (final r in await _coverage(bankName, last4)) {
      if (until == null || r[1] > until) until = r[1];
    }
    return until;
  }

  // FR-08-09 / FR-08-22: tombstones for every source, chunks of 900.
  @override
  Future<int> deleteTransactions(List<int> ids) => _db.transaction(() async {
        var deleted = 0;
        for (var i = 0; i < ids.length; i += tombstoneChunk) {
          final chunk = ids.sublist(i, min(i + tombstoneChunk, ids.length));
          final srcs = await (_db.select(_db.transactionSources)
                ..where((s) => s.transactionId.isIn(chunk)))
              .get();
          final at = _now();
          await _db.batch((b) {
            b.insertAll(
              _db.deletedMessages,
              [
                for (final s in srcs)
                  DeletedMessagesCompanion.insert(
                    source: s.source,
                    messageId: s.sourceMessageId,
                    deletedAt: at,
                  ),
              ],
              mode: InsertMode.insertOrIgnore,
            );
          });
          deleted += await (_db.delete(_db.transactions)
                ..where((t) => t.id.isIn(chunk)))
              .go();
        }
        return deleted;
      });

  // FR-07-12
  @override
  Future<void> mergeFlagged(int id) => _db.transaction(() async {
        final f = await (_db.select(_db.transactions)
              ..where((t) => t.id.equals(id)))
            .getSingleOrNull();
        if (f == null) return;
        final target = f.duplicateOfId == null
            ? null
            : await (_db.select(_db.transactions)
                  ..where((t) => t.id.equals(f.duplicateOfId!)))
                .getSingleOrNull();
        if (target == null) {
          await keepSeparate(id);
          return;
        }
        await _foldInto(target, f);
      });

  /// Whether the user added something to [r] that a statement row would not
  /// carry (FR-05-37).
  Future<bool> _hasUserData(TransactionRow r) async {
    if (r.excluded || r.customCategoryId != null) return true;
    final links = [
      _db.select(_db.transactionTags)
        ..where((t) => t.transactionId.equals(r.id)),
      _db.select(_db.txGroupMembers)
        ..where((t) => t.transactionId.equals(r.id)),
      _db.select(_db.personEntries)..where((t) => t.transactionId.equals(r.id)),
      _db.select(_db.txParts)..where((t) => t.transactionId.equals(r.id)),
    ];
    for (final q in links) {
      if ((await q.get()).isNotEmpty) return true;
    }
    return false;
  }

  /// Moves tags, groups, shares and the category split of [f] to [target]
  /// before [f] is deleted (FR-07-25).
  Future<void> _moveUserData(TransactionRow f, TransactionRow target) async {
    final tags = await (_db.select(_db.transactionTags)
          ..where((t) => t.transactionId.equals(f.id)))
        .get();
    for (final t in tags) {
      await _db.into(_db.transactionTags).insert(
            t.copyWith(transactionId: target.id),
            mode: InsertMode.insertOrIgnore,
          );
    }
    final groups = await (_db.select(_db.txGroupMembers)
          ..where((t) => t.transactionId.equals(f.id)))
        .get();
    for (final g in groups) {
      await _db.into(_db.txGroupMembers).insert(
            g.copyWith(transactionId: target.id),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await (_db.update(_db.personEntries)
          ..where((t) => t.transactionId.equals(f.id)))
        .write(PersonEntriesCompanion(transactionId: Value(target.id)));
    // A split adds up to its payment's amount, so it moves only whole.
    final kept = await (_db.select(_db.txParts)
          ..where((t) => t.transactionId.equals(target.id)))
        .get();
    if (kept.isEmpty && f.amountMinor == target.amountMinor) {
      await (_db.update(_db.txParts)
            ..where((t) => t.transactionId.equals(f.id)))
          .write(TxPartsCompanion(transactionId: Value(target.id)));
    }
    if (target.customCategoryId == null && f.customCategoryId != null) {
      await _patch(
        target.id,
        TransactionsCompanion(
          category: Value(f.category),
          subcategory: Value(f.subcategory),
          customCategoryId: Value(f.customCategoryId),
        ),
      );
    }
  }

  /// Folds [f] into [target]: fills gaps, moves sources, deletes [f].
  Future<void> _foldInto(TransactionRow target, TransactionRow f) async {
    final tLast4 = target.accountLast4;
    await _patch(
      target.id,
      TransactionsCompanion(
        merchant: Value(
          isWeakMerchant(target.merchant) && !isWeakMerchant(f.merchant)
              ? f.merchant
              : (target.merchant ?? f.merchant),
        ),
        upiId: Value(target.upiId ?? f.upiId),
        referenceNumber: Value(target.referenceNumber ?? f.referenceNumber),
        balanceMinor: Value(target.balanceMinor ?? f.balanceMinor),
        availableLimitMinor:
            Value(target.availableLimitMinor ?? f.availableLimitMinor),
        accountId: Value(target.accountId ?? f.accountId),
        accountLast4: Value(
          tLast4 == null || ((f.accountLast4?.length ?? 0) > tLast4.length)
              ? (f.accountLast4 ?? tLast4)
              : tLast4,
        ),
        note: Value(target.note ?? f.note),
        receipt: Value(target.receipt ?? f.receipt),
        excluded: Value(target.excluded || f.excluded),
        confidence: Value(max(target.confidence, f.confidence)),
      ),
    );
    await _moveUserData(f, target);
    await (_db.update(_db.transactionSources)
          ..where((s) => s.transactionId.equals(f.id)))
        .write(
      TransactionSourcesCompanion(transactionId: Value(target.id)),
    );
    await (_db.delete(_db.transactions)..where((t) => t.id.equals(f.id))).go();
  }

  // FR-08-08: manual merge of selected rows into the oldest one.
  @override
  Future<int?> mergeRows(List<int> ids) => _db.transaction(() async {
        if (ids.length < 2) return null;
        final rows = await (_db.select(_db.transactions)
              ..where((t) => t.id.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();
        if (rows.length < 2) return null;
        final target = rows.first;
        for (final f in rows.skip(1)) {
          await _foldInto(target, f);
        }
        return target.id;
      });

  // FR-07-13: parse the source again into a row of its own.
  @override
  Future<int?> splitSource(int transactionId, int sourceId) =>
      _db.transaction(() async {
        final srcs = await (_db.select(_db.transactionSources)
              ..where((s) => s.transactionId.equals(transactionId)))
            .get();
        if (srcs.length < 2) return null;
        final src = srcs.where((s) => s.id == sourceId).firstOrNull;
        final raw = src?.rawText;
        if (src == null || raw == null) return null;
        final source = enumFromDbOrNull(Source.values, src.source);
        if (source == null) return null;
        final res = parse(source, src.sender, raw, src.receivedAt);
        if (res is! Parsed) return null;
        final p = res.transaction;
        final accountId = await _accounts.ensureAccount(p);
        final id = await _insert(
          p,
          IngestItem(parsed: p, sourceMessageId: src.sourceMessageId),
          accountId,
          hash: '${p.transactionHash}#split:${src.id}',
          rule: null,
        );
        await (_db.update(_db.transactionSources)
              ..where((s) => s.id.equals(src.id)))
            .write(TransactionSourcesCompanion(transactionId: Value(id)));
        // The parent keeps only what its remaining messages state.
        final rest = srcs.where((s) => s.id != src.id);
        int? bal;
        int? lim;
        var read = false;
        for (final s in rest) {
          final t = s.rawText;
          final k = enumFromDbOrNull(Source.values, s.source);
          if (t == null || k == null) continue;
          final r = parse(k, s.sender, t, s.receivedAt);
          if (r is! Parsed) continue;
          read = true;
          bal ??= r.transaction.balanceMinor;
          lim ??= r.transaction.availableLimitMinor;
        }
        if (read) {
          await _patch(
            transactionId,
            TransactionsCompanion(
              balanceMinor: Value(bal),
              availableLimitMinor: Value(lim),
            ),
          );
        }
        return id;
      });

  @override
  Future<void> keepSeparate(int id) => _patch(
        id,
        const TransactionsCompanion(
          needsReview: Value(false),
          duplicateOfId: Value(null),
          reviewReason: Value(null),
        ),
      );

  // ------------------------------------------------------- rule application

  /// WHERE clause + variables for a rule over past non-transfer rows.
  (String, List<Variable<Object>>) _ruleWhere(MerchantRule r) {
    if (r.matchType == RuleMatch.exact) {
      return (
        "type != 'TRANSFER' AND (LOWER(TRIM(merchant)) = ? OR LOWER(TRIM(upi_id)) = ?)",
        [Variable<String>(r.merchantKey), Variable<String>(r.merchantKey)],
      );
    }
    final esc = r.merchantKey
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return (
      "type != 'TRANSFER' AND LOWER(COALESCE(merchant,'') || ' ' || "
          r"COALESCE(upi_id,'')) LIKE ? ESCAPE '\'",
      [Variable<String>('%$esc%')],
    );
  }

  @override
  Future<int> applyRuleToPast(MerchantRule r) {
    final (where, vars) = _ruleWhere(r);
    final category = r.customCategoryId != null ? Category.other : r.category;
    return _db.customUpdate(
      'UPDATE transactions SET category = ?, subcategory = ?, '
      'custom_category_id = ? WHERE $where',
      variables: [
        Variable<String>(enumToDb(category)),
        Variable<String>(r.subcategory),
        Variable<int>(r.customCategoryId),
        ...vars,
      ],
      updates: {_db.transactions},
    );
  }

  @override
  Future<int> countRuleMatches(MerchantRule r) async {
    final (where, vars) = _ruleWhere(r);
    final row = await _db.customSelect(
      'SELECT COUNT(*) AS c FROM transactions WHERE $where',
      variables: vars,
      readsFrom: {_db.transactions},
    ).getSingle();
    return row.read<int>('c');
  }

  // ------------------------------------------------------------------ reads

  @override
  Future<LedgerTx?> byId(int id) async {
    final r = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (r == null) return null;
    final key = MerchantRule.keyOf(r.merchant, r.upiId);
    final alias = key == null ? null : (await _aliases())[key];
    return toLedgerTx(
      r,
      alias: alias,
      tags: (await _tagMap())[r.id] ?? const [],
      parts: (await _partMap())[r.id] ?? const [],
    );
  }

  @override
  Future<List<TxSourceRow>> sourcesOf(int id) async =>
      (await (_db.select(_db.transactionSources)
                ..where((s) => s.transactionId.equals(id))
                ..orderBy([(s) => OrderingTerm.asc(s.receivedAt)]))
              .get())
          .map(toSourceRow)
          .toList();

  /// Book scope; rows without an account are personal.
  static String _usageSql(String usage) =>
      'COALESCE((SELECT usage FROM accounts a WHERE a.id = '
      "transactions.account_id), 'PERSONAL') = '$usage'";

  static String _accountScope(int id) =>
      'SELECT id FROM accounts WHERE id = $id OR merged_into_id = $id';

  @override
  Future<List<int>> idsForAccount(int accountId) async {
    final rows = await _db.customSelect(
      'SELECT id FROM transactions WHERE account_id IN (${_accountScope(accountId)})',
      readsFrom: {_db.transactions, _db.accounts},
    ).get();
    return [for (final r in rows) r.read<int>('id')];
  }

  Expression<bool> _where(Transactions t, LedgerFilter f) {
    final c = <Expression<bool>>[
      t.needsReview.equals(f.kind == TxKind.review),
      switch (f.kind) {
        TxKind.income => t.type.equals('CREDIT'),
        TxKind.spends => t.type.equals('DEBIT'),
        TxKind.investments => t.type.equals('INVESTMENT'),
        TxKind.transfers => t.type.equals('TRANSFER'),
        _ => const Constant(true),
      },
      if (f.fromMs != null) t.timestamp.isBiggerOrEqualValue(f.fromMs!),
      if (f.toMs != null) t.timestamp.isSmallerThanValue(f.toMs!),
      if (f.accountId != null)
        CustomExpression<bool>(
          'transactions.account_id IN (${_accountScope(f.accountId!)})',
        ),
      if (f.category != null) t.category.equals(enumToDb(f.category!)),
      if (f.accountKind != null) t.accountKind.equals(enumToDb(f.accountKind!)),
      if (f.usage != null) CustomExpression<bool>(_usageSql(f.usage!)),
      if (f.sources.isNotEmpty)
        t.id.isInQuery(
          _db.selectOnly(_db.transactionSources)
            ..addColumns([_db.transactionSources.transactionId])
            ..where(
              _db.transactionSources.source.isIn(f.sources.map(enumToDb)),
            ),
        ),
      if (f.groupId != null)
        t.id.isInQuery(
          _db.selectOnly(_db.txGroupMembers)
            ..addColumns([_db.txGroupMembers.transactionId])
            ..where(_db.txGroupMembers.groupId.equals(f.groupId!)),
        ),
      if (f.banks.isNotEmpty) t.bankName.isIn(f.banks),
      if (f.minMinor != null) t.amountMinor.isBiggerOrEqualValue(f.minMinor!),
      if (f.maxMinor != null) t.amountMinor.isSmallerOrEqualValue(f.maxMinor!),
    ];
    final q = f.query.trim();
    if (q.isNotEmpty) {
      final labels = [
        for (final cat in Category.values)
          if (cat.label.toLowerCase().contains(q.toLowerCase())) enumToDb(cat),
      ];
      final digits = q.replaceAll(',', '');
      c.add(
        t.merchant.contains(q) |
            t.bankName.contains(q) |
            t.note.contains(q) |
            t.referenceNumber.contains(q) |
            t.upiId.contains(q) |
            t.id.isInQuery(
              _db.selectOnly(_db.transactionTags).join([
                innerJoin(
                  _db.tags,
                  _db.tags.id.equalsExp(_db.transactionTags.tagId),
                ),
              ])
                ..addColumns([_db.transactionTags.transactionId])
                ..where(_db.tags.name.contains(q.replaceAll('#', ''))),
            ) |
            (labels.isEmpty ? const Constant(false) : t.category.isIn(labels)) |
            (RegExp(r'^\d+$').hasMatch(digits)
                ? CustomExpression<bool>(
                    "CAST(transactions.amount_minor / 100 AS TEXT) LIKE '$digits%'",
                  )
                : const Constant(false)),
      );
    }
    return c.reduce((a, b) => a & b);
  }

  @override
  Stream<List<LedgerTx>> watch(LedgerFilter filter, {int? limit}) {
    final q = _db.select(_db.transactions)
      ..where((t) => _where(t, filter))
      ..orderBy([
        (t) => OrderingTerm.desc(t.timestamp),
        (t) => OrderingTerm.desc(t.id),
      ]);
    if (limit != null) q.limit(limit);
    return q.watch().asyncMap((rows) async {
      final aliases = await _aliases();
      final tags = await _tagMap();
      final parts = await _partMap();
      return [
        for (final r in rows)
          toLedgerTx(
            r,
            alias: aliases[MerchantRule.keyOf(r.merchant, r.upiId)],
            tags: tags[r.id] ?? const [],
            parts: parts[r.id] ?? const [],
          ),
      ];
    });
  }

  @override
  Stream<List<LedgerTx>> watchRecent(int n) =>
      watch(const LedgerFilter(), limit: n);

  // Cash-basis totals (ADR-0011) through SpendCalc; rows within the card
  // payment window outside the period only serve to pair payments.
  @override
  Stream<PeriodTotals> watchTotals({
    required int fromMs,
    required int toMs,
    int? accountId,
    String? usage,
  }) =>
      _db
          .customSelect(
            'SELECT * FROM transactions '
            'WHERE needs_review = 0 AND excluded = 0 AND inr_minor IS NOT NULL '
            'AND timestamp >= ? AND timestamp < ?'
            '${accountId == null ? '' : ' AND account_id IN (${_accountScope(accountId)})'}'
            '${usage == null ? '' : ' AND ${_usageSql(usage).replaceAll('transactions.account_id', 'account_id')}'}',
            variables: [
              Variable<int>(fromMs - TransferPairing.cardWindowMs),
              Variable<int>(toMs + TransferPairing.cardWindowMs),
            ],
            readsFrom: {_db.transactions, _db.accounts},
          )
          .watch()
          .map((rows) {
            final all = [
              for (final r in rows) toLedgerTx(_db.transactions.map(r.data)),
            ];
            final inRange =
                all.where((t) => t.timestamp >= fromMs && t.timestamp < toMs);
            final cardOnly = all.isNotEmpty && all.every(SpendCalc.isCard);
            final c =
                SpendCalc.totals(inRange, context: all, cardAsSpend: cardOnly);
            return PeriodTotals(
              spentMinor: c.spentMinor,
              investedMinor: c.investedMinor,
              incomeMinor: c.incomeMinor,
              refundMinor: c.refundMinor,
              cardPurchasesMinor: c.cardPurchasesMinor,
              cardPaymentsMinor: c.cardPaymentsMinor,
              count: c.count,
            );
          });

  @override
  Stream<int> watchReviewCount() => _db
      .customSelect(
        'SELECT COUNT(*) AS c FROM transactions WHERE needs_review = 1',
        readsFrom: {_db.transactions},
      )
      .watchSingle()
      .map((r) => r.read<int>('c'));

  @override
  Stream<List<ReviewPair>> watchReviewPairs() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {_db.transactions},
      )
      .watch()
      .asyncMap((_) async {
        final flagged = await (_db.select(_db.transactions)
              ..where((t) => t.needsReview.equals(true))
              ..orderBy([(t) => OrderingTerm.desc(t.timestamp)]))
            .get();
        final out = <ReviewPair>[];
        for (final f in flagged) {
          final target =
              f.duplicateOfId == null ? null : await byId(f.duplicateOfId!);
          out.add(ReviewPair(toLedgerTx(f), target));
        }
        return out;
      });
}
