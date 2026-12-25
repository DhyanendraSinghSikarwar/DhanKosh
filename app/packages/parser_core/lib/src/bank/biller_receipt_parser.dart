import 'package:parser_core/src/bank/base_bank_parser.dart';
import 'package:parser_core/src/extract/channel_detector.dart';
import 'package:parser_core/src/extract/money.dart';
import 'package:parser_core/src/hash/transaction_hasher.dart';
import 'package:parser_core/src/model/model.dart';
import 'package:parser_core/src/parse_result.dart';
import 'package:parser_core/src/text/rx.dart';
import 'package:parser_core/src/text/text_normalizer.dart';
import 'package:parser_core/src/util/civil.dart';
import 'package:parser_core/src/util/strings.dart';

/// Receipts from whoever was paid: an insurer's "premium received", an
/// aggregator's "successfully debited" and Jio's "payment received"
/// (FR-06-38). They name no account; dedup attaches them to the bank's own
/// alert.
class BillerReceiptParser extends BaseBankParser {
  /// Creates the parser.
  BillerReceiptParser([super.config]);

  /// SMS headers claimed.
  static const headers = {'AXMAXT', 'POLBAZ', 'JIOPAY'};

  /// The merchant names these receipts are stored under.
  static const merchants = {'Axis Max Life', 'Jio'};

  static const _amt = r'(?:Rs\.?|INR|₹)\s*([\d,]+(?:\.\d{1,2})?)';
  static final RegExp _premium = rx(
    r'\breceived\s+(?:the|your)\s+premium\s+of\s+' +
        _amt +
        r'\s+for\s+your\s+(.{3,40}?)\s+policy\b',
  );
  static final RegExp _debited = rx(
    r'\bpayment\s+of\s+' +
        _amt +
        r'\s+for\s+your\s+(.{3,40}?)\s+policy\b.{0,60}?\bsuccessfully\s+debited\b',
  );
  static final RegExp _jio = rx(
    r'\bpayment\s+of\s+' +
        _amt +
        r'\s+has\s+been\s+received\b.{0,80}?\bJio\s+Number\b',
  );

  @override
  String get bankName => 'Biller';

  @override
  Set<String> get smsHeaders => headers;

  @override
  Set<String> get emailDomains => const {};

  @override
  ParseResult parseDetailed(
    String body,
    String sender,
    int timestamp,
    Source source,
  ) {
    final text = TextNormalizer.normalize(body).replaceAll('\n', ' ');
    final policy = _premium.firstMatch(text) ?? _debited.firstMatch(text);
    final jio = policy == null ? _jio.firstMatch(text) : null;
    final m = policy ?? jio;
    if (m == null) return const NotATransaction('not a payment receipt');
    final money = Money.parse(grp(m, 1));
    if (money == null) return const NotATransaction('no amount');
    return Parsed(
      ParsedTransaction(
        amountMinor: money.minor,
        currency: money.currency,
        type: TransactionType.debit,
        bankName: bankName,
        accountLast4: null,
        accountKind: AccountKind.account,
        merchant: policy == null ? 'Jio' : grp(policy, 2).trim(),
        upiId: null,
        referenceNumber: null,
        channel: ChannelDetector.detect(text, text.toLowerCase()),
        balanceMinor: null,
        availableLimitMinor: null,
        transactionTime: timestamp,
        hasExplicitTime: false,
        category: policy == null ? Category.bills : Category.insurance,
        source: source,
        sender: sender,
        messageTimestamp: timestamp,
        confidence: 0.8,
        transactionHash: TransactionHasher.hash(
          money.minor,
          TransactionType.debit,
          null,
          civilDateOf(timestamp, config.utcOffset),
          null,
        ),
      ),
    );
  }
}
