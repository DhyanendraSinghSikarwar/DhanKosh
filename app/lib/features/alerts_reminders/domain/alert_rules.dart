import 'package:hisaab/features/alerts_reminders/domain/alert_models.dart';
import 'package:hisaab/features/alerts_reminders/domain/alert_text.dart';
import 'package:hisaab/features/analytics/domain/civil_date.dart';
import 'package:hisaab/features/credit_cards/domain/card_reminder_plan.dart';
import 'package:hisaab/features/expense_tracking/domain/budget.dart';
import 'package:hisaab/features/expense_tracking/domain/budget_math.dart';
import 'package:hisaab/features/expense_tracking/domain/spend_calc.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/news_support_updates/domain/version_compare.dart';
import 'package:hisaab/features/recurring_transactions/domain/price_change.dart';
import 'package:hisaab/features/transactions_ledger/domain/ledger_tx.dart';
import 'package:parser_core/parser_core.dart';

/// Pure alert decisions (memory 21 sections 3 and 10). Each function takes
/// plain input values and returns [AlertDecision]s; nothing is posted or
/// stored here. Callers pass the already-alerted keys (FR-21-14, cap 300) and
/// post under a global lock (FR-21-19).
abstract final class AlertRules {
  /// Window of due-soon bills in days, inclusive (FR-21-06).
  static const billWindowDays = 3;

  /// Window of insurance renewals in days, inclusive (FR-21-07).
  static const renewalWindowDays = 7;

  /// Untracked changes announced only within this many days (FR-21-08).
  static const gapWindowDays = 14;

  /// At most this many gap alerts per run.
  static const maxGapAlertsPerRun = 3;

  /// Fixed notification id bases.
  static const newTransactionIdBase = 10000;
  static const balanceUpdatedId = 9000;
  static const cardBillIdBase = 30000;

  /// Notification ids of "Spent X at Y?" alerts (FR-38-13).
  static const learnedSenderIdBase = 600000;
  static const statementIdBase = 4000;

  /// Budget alerts for the month `yyyy-MM` (FR-21-05): per budget the single
  /// highest reached level of {user percent, 100} not yet alerted.
  /// Budgets with a non-positive limit are skipped (memory 21 Open Question
  /// 12 decision: Home and Analysis ignore them).
  /// "Spent ₹X at Y?" for a message from a sender the user taught the app
  /// (FR-38-13). Tapping it, or Add, opens the unrecognised list; "Not a
  /// payment" dismisses the message. Null when notifications are off.
  static AlertDecision? learnedSenderAlert({
    required int messageId,
    required int amountMinor,
    required String currency,
    required bool isCredit,
    required String who,
    required AlertSettings settings,
  }) {
    if (!settings.transactionNotifications) return null;
    final amount = AlertText.money(
      amountMinor,
      showPaise: true,
      currency: currency,
    );
    return AlertDecision(
      kind: AlertKind.learnedSender,
      key: '',
      channel: AlertChannel.newTransactions,
      notificationId: learnedSenderIdBase + messageId,
      title:
          isCredit ? 'Received $amount from $who?' : 'Spent $amount at $who?',
      body: 'Not read by a bank format. Add it?',
      link: 'hisaab://unrecognised/$messageId',
      actions: [
        AlertAction(
          id: 'unrecOpen',
          label: t('Add'),
          payload: {'id': '$messageId'},
        ),
        AlertAction(
          id: 'unrecNot',
          label: t('Not a payment'),
          payload: {'id': '$messageId'},
        ),
      ],
    );
  }

  static List<AlertDecision> budgetAlerts({
    required List<Budget> budgets,
    required Map<Category, int> spentByCategory,
    required int year,
    required int month,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    final ym = '$year-${month.toString().padLeft(2, '0')}';
    final out = <AlertDecision>[];
    for (final b in budgets) {
      if (b.monthlyLimitMinor <= 0) continue;
      final used = spentByCategory[b.category] ?? 0;
      final hit = BudgetMath.pendingAlert(
        budget: b,
        usedMinor: used,
        alertPercent: settings.budgetAlertPercent,
        yearMonth: ym,
        alerted: alerted,
      );
      if (hit == null) continue;
      final left = b.monthlyLimitMinor - used;
      final label = b.category.label;
      final usedUp = hit.level >= 100;
      out.add(
        AlertDecision(
          kind: AlertKind.budget,
          key: hit.key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(hit.key),
          title: usedUp
              ? '$label: budget used up'
              : '$label: ${hit.level}% of budget used',
          body: left > 0
              ? '${AlertText.money(used)} of '
                  '${AlertText.money(b.monthlyLimitMinor)} spent, '
                  '${AlertText.money(left)} left.'
              : left == 0
                  ? '${AlertText.money(used)} of '
                      '${AlertText.money(b.monthlyLimitMinor)} spent.'
                  : '${AlertText.money(used)} of '
                      '${AlertText.money(b.monthlyLimitMinor)} spent, '
                      '${AlertText.money(-left)} over.',
          link: 'hisaab://budgets',
          // Only "used up" needs action; the earlier level goes to the log.
          logOnly: !usedUp,
        ),
      );
    }
    return out;
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Low-balance bill alerts (FR-21-06): non-income items due in 0..3 days
  /// whose paying bank account has a known balance below the amount, once
  /// per (name, due date).
  static List<AlertDecision> lowBalanceBillAlerts({
    required List<BillDueInput> bills,
    required DateTime today,
    required Set<String> alerted,
  }) {
    final out = <AlertDecision>[];
    for (final r in bills) {
      final days = daysBetween(today, r.nextDue);
      if (days < 0 || days > billWindowDays) continue;
      final label = r.accountLabel;
      final balance = r.accountBalanceMinor;
      if (label == null || !r.accountIsBank || balance == null) continue;
      if (balance >= r.amountMinor) continue;
      final key = 'bill:${r.name}:${_date(r.nextDue)}';
      if (alerted.contains(key)) continue;
      final amount = AlertText.money(r.amountMinor);
      out.add(
        AlertDecision(
          kind: AlertKind.lowBalanceBill,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: switch (days) {
            0 => '${r.name} $amount due today',
            1 => '${r.name} $amount due tomorrow',
            _ => '${r.name} $amount due in $days days',
          },
          body: '$label ••${r.accountLast4} has ${AlertText.money(balance)}, '
              'add ${AlertText.money(r.amountMinor - balance)}.',
          link: 'hisaab://bills',
        ),
      );
    }
    return out;
  }

  /// "Balance low" for accounts with a threshold (FR-13-23): once per account
  /// per day while the balance stays below it.
  static List<AlertDecision> lowBalanceAccountAlerts({
    required List<LowBalanceInput> accounts,
    required DateTime today,
    required Set<String> alerted,
  }) {
    final out = <AlertDecision>[];
    for (final a in accounts) {
      if (a.balanceMinor >= a.thresholdMinor) continue;
      final key = 'lowbal:${a.id}:${_date(today)}';
      if (alerted.contains(key)) continue;
      out.add(
        AlertDecision(
          kind: AlertKind.lowBalanceAccount,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: t('{label} balance is low', args: {'label': a.label}),
          body: '${AlertText.money(a.balanceMinor)} left, below '
              '${AlertText.money(a.thresholdMinor)}.',
          link: 'hisaab://account/${a.id}',
        ),
      );
    }
    return out;
  }

  /// Insurance renewal alerts (FR-21-07): non-monthly policies due in 0..7
  /// days, once per (insurer, due date). Wording fix: "in 1 day" (memory 21
  /// Open Question 6).
  static List<AlertDecision> renewalAlerts({
    required List<RenewalInput> policies,
    required DateTime today,
    required Set<String> alerted,
  }) {
    final out = <AlertDecision>[];
    for (final p in policies) {
      final days = daysBetween(today, p.nextDue);
      if (days < 0 || days > renewalWindowDays) continue;
      final key = 'renewal:${p.insurer}:${_date(p.nextDue)}';
      if (alerted.contains(key)) continue;
      out.add(
        AlertDecision(
          kind: AlertKind.insuranceRenewal,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: days == 0
              ? '${p.kindLabel} insurance renews today'
              : '${p.kindLabel} insurance renews in $days '
                  '${days == 1 ? 'day' : 'days'}',
          body: 'Last premium ${AlertText.money(p.premiumMinor)} on '
              '${_date(p.lastPaid)}.',
          link: 'hisaab://bills',
        ),
      );
    }
    return out;
  }

  /// Untracked-change alerts (FR-21-08): needs transaction notifications on;
  /// gaps ending within 14 days of [nowMs], at most 3 per run, once each.
  static List<AlertDecision> gapAlerts({
    required List<GapInput> gaps,
    required int nowMs,
    required AlertSettings settings,
    Set<String> alerted = const {},
  }) {
    if (!settings.transactionNotifications) return const [];
    final recent = nowMs - gapWindowDays * 86400000;
    final out = <AlertDecision>[];
    for (final g in gaps.where((g) => g.toTimeMs >= recent)) {
      if (out.length >= maxGapAlertsPerRun) break;
      final key = 'gap:${g.key}';
      if (alerted.contains(key)) continue;
      final amount = AlertText.money(g.deltaMinor.abs());
      final who = g.accountLabel;
      final text = g.card && g.moneyLeft
          ? '$who: $amount of limit used with no message. Add it?'
          : g.card
              ? '$who: $amount of limit freed with no message. Add it?'
              : g.moneyLeft
                  ? '$who: $amount left the account with no message. Add it?'
                  : '$who: $amount came in with no message. Add it?';
      out.add(
        AlertDecision(
          kind: AlertKind.untrackedChange,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: t('Untracked change'),
          body: text,
          link: 'hisaab://account/${g.accountId}',
        ),
      );
    }
    return out;
  }

  /// Card bill reminders (FR-21-09, FR-21-10) at [todayEpochDay]. Uses
  /// `CardReminderPlan` (stages 5, 2, 0, overdue; most urgent only; none
  /// after 7 days overdue, paid or snoozed). Cancels when the card is not
  /// billed or has no due day, or when no stage is due and the bill is paid.
  static List<AlertDecision> cardBillAlerts({
    required List<CardBillInput> cards,
    required int todayEpochDay,
    required AlertSettings settings,
  }) {
    final out = <AlertDecision>[];
    for (final c in cards) {
      final id = cardBillIdBase + c.cardId * 3;
      final billed = c.billedMinor;
      final due = c.dueEpochDay;
      if (billed == null || billed <= 0 || due == null) {
        out.add(
          AlertDecision.cancel(kind: AlertKind.cardBill, notificationId: id),
        );
        continue;
      }
      if (!settings.cardDueReminders) continue;
      final stage = CardReminderPlan.next(
        today: todayEpochDay,
        due: due,
        sent: c.sent,
        paid: c.paid,
        snoozedUntilDay: c.snoozedUntilEpochDay,
      );
      if (stage == null) {
        if (c.paid) {
          out.add(
            AlertDecision.cancel(kind: AlertKind.cardBill, notificationId: id),
          );
        }
        continue;
      }
      final days = due - todayEpochDay;
      final dueDate = fromEpochDay(due);
      final min = c.minDueMinor;
      final amount = AlertText.money(billed);
      final payBy = '${dueDate.day} ${_short[dueDate.month - 1]}';
      out.add(
        AlertDecision(
          kind: AlertKind.cardBill,
          key: '',
          channel: AlertChannel.budgetsBills,
          notificationId: id,
          title: days < 0
              ? '${c.name} bill overdue'
              : days == 0
                  ? '${c.name} bill due today'
                  : days == 1
                      ? '${c.name} bill due tomorrow'
                      : '${c.name} bill due in $days days',
          body: '${c.estimated ? 'About $amount' : amount} · pay by $payBy'
              '${min != null ? ' · min ${AlertText.money(min)}' : ''}',
          link: 'hisaab://account/${c.cardId}',
          stage: stage,
          actions: [
            AlertAction(
              id: 'com.hisaab.app.CARD_DUE_PAID',
              label: t('Mark paid'),
              payload: {'cardId': '${c.cardId}', 'dueEpochDay': '$due'},
            ),
            AlertAction(
              id: 'com.hisaab.app.CARD_DUE_SNOOZE',
              label: t('Remind tomorrow'),
              payload: {'cardId': '${c.cardId}', 'dueEpochDay': '$due'},
            ),
          ],
        ),
      );
    }
    return out;
  }

  static const _short = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];

  /// How long a new-transaction notification stays in the bar.
  static const int newTransactionTimeoutMs = 24 * 60 * 60 * 1000;

  /// New-transaction notification (FR-21-02, FR-21-03): only for newly
  /// inserted, non-transfer rows with transaction notifications on.
  /// [usedMostFirst] are the categories used most for this type in the last
  /// 90 days.
  static AlertDecision? newTransactionAlert({
    required int txId,
    required int amountMinor,
    required String currency,
    required bool isCredit,
    required String who,
    required Category category,
    required bool inserted,
    required bool isTransfer,
    required AlertSettings settings,
    String? last4,
    String bank = '',
    List<Category> usedMostFirst = const [],
    List<Category> merchantFirst = const [],
  }) {
    if (!inserted || isTransfer || !settings.transactionNotifications) {
      return null;
    }
    final amount = AlertText.money(
      amountMinor,
      showPaise: true,
      currency: currency,
    );
    // FR-21-33: "What was this for?" with the category the app chose (or its
    // best guess when it chose Other), "Not an expense", and More....
    final alts = alternativeCategories(
      current: category,
      isCredit: isCredit,
      usedMostFirst: usedMostFirst,
      merchantFirst: merchantFirst,
      max: 1,
    );
    final first = category == Category.other || category == Category.transfer
        ? (alts.isEmpty ? null : alts.first)
        : category;
    final id = newTransactionIdBase + txId;
    return AlertDecision(
      kind: AlertKind.newTransaction,
      key: '',
      channel: AlertChannel.newTransactions,
      notificationId: id,
      title: isCredit ? 'Received $amount from $who' : 'Spent $amount at $who',
      body: [
        'What was this for?',
        if (bank.isNotEmpty || (last4 != null && last4.isNotEmpty))
          '$bank${(last4 != null && last4.isNotEmpty) ? ' ••$last4' : ''}'
              .trim(),
      ].join(' · '),
      link: 'hisaab://transaction/$txId',
      // FR-21-35: an unread one fades after a day.
      timeoutMs: newTransactionTimeoutMs,
      actions: [
        if (first != null)
          AlertAction(
            id: 'category',
            label: first.label,
            payload: {'txId': '$txId', 'category': first.name},
          ),
        AlertAction(
          id: 'notExpense',
          label: isCredit ? 'Not income' : 'Not an expense',
          payload: {'txId': '$txId'},
        ),
        AlertAction(
          id: 'more',
          label: t('More…'),
          payload: {'txId': '$txId'},
        ),
      ],
    );
  }

  static const List<Category> _creditDefaults = [
    Category.salary,
    Category.refund,
    Category.income,
    Category.transfer,
  ];
  static const List<Category> _debitDefaults = [
    Category.food,
    Category.groceries,
    Category.shopping,
    Category.transport,
    Category.bills,
  ];

  /// Up to 2 best guesses (FR-21-03): this merchant's earlier categories
  /// first, then the most-used for the type, then defaults; distinct,
  /// excluding the current category and OTHER. "More…" follows them.
  static List<Category> alternativeCategories({
    required Category current,
    required bool isCredit,
    required List<Category> usedMostFirst,
    List<Category> merchantFirst = const [],
    int max = 2,
  }) {
    final out = <Category>[];
    for (final c in [
      ...merchantFirst,
      ...usedMostFirst,
      ...(isCredit ? _creditDefaults : _debitDefaults),
    ]) {
      if (c == current || c == Category.other || out.contains(c)) continue;
      out.add(c);
      if (out.length == max) break;
    }
    return out;
  }

  /// Every category offered by the "Change category" sheet (FR-21-22):
  /// income-side for credits, the rest for spends; [current] always listed.
  static List<Category> categoriesFor({
    required bool isCredit,
    required Category current,
  }) {
    const income = {
      Category.salary,
      Category.income,
      Category.refund,
      Category.gifts,
      Category.investment,
      Category.transfer,
      Category.other,
    };
    return [
      for (final c in Category.values)
        if (c == current ||
            (isCredit
                ? income.contains(c)
                : !const {
                    Category.salary,
                    Category.income,
                    Category.refund,
                  }.contains(c)))
          c,
    ];
  }

  /// The "balance updated" event (FR-21-04), or null when [gaps] is empty or
  /// transaction notifications are off. Informational: [AlertDecision.logOnly],
  /// never posted (FR-21-27). The once-per-IST-day-per-account filtering is
  /// the caller's.
  static AlertDecision? balanceUpdatedAlert({
    required List<BalanceGapInput> gaps,
    required AlertSettings settings,
  }) {
    if (gaps.isEmpty || !settings.transactionNotifications) return null;
    final lines = [
      for (final g in gaps)
        '${g.label} · ${AlertText.money(g.unexplainedMinor.abs())} not explained',
    ];
    final single = gaps.length == 1;
    return AlertDecision(
      kind: AlertKind.balanceUpdated,
      key: '',
      channel: AlertChannel.newTransactions,
      notificationId: balanceUpdatedId,
      title: single
          ? '${gaps.first.label} updated'
          : '${gaps.length} balances updated',
      body: single
          ? '${AlertText.money(gaps.first.unexplainedMinor.abs())} not '
              'explained · transactions may be missing'
          : lines.join(' · '),
      link: '',
      logOnly: true,
    );
  }

  /// Password-protected statement notice (FR-21-12); never shows figures. The
  /// mail's [subject] says what kind of statement it is (FR-05-30); amounts in
  /// it are removed.
  static AlertDecision statementLockedAlert({
    required int statementId,
    String? bank,
    String? subject,
  }) =>
      AlertDecision(
        kind: AlertKind.statementLocked,
        key: '',
        channel: AlertChannel.statements,
        notificationId: statementIdBase + statementId,
        title: (bank == null || bank.isEmpty)
            ? 'Statement needs a password'
            : '$bank statement needs a password',
        body: AlertText.safeSubject(subject) ?? 'Tap to unlock it.',
        link: 'hisaab://statements?unlock=$statementId',
      );

  static String _mon(int m) => AlertText.monthNames[m - 1].substring(0, 3);

  /// Monday (UTC-midnight IST day) of the last completed week at [today]
  /// (FR-21-21). A Monday gives the week that ended yesterday.
  static DateTime lastWeekStart(DateTime today) =>
      DateTime.utc(today.year, today.month, today.day)
          .subtract(Duration(days: today.weekday - 1 + 7));

  /// Dedupe key of the summary for the week starting [monday].
  static String weeklyKey(DateTime monday) =>
      'weekly:${monday.year}-${monday.month.toString().padLeft(2, '0')}-'
      '${monday.day.toString().padLeft(2, '0')}';

  /// Weekly summary of the last completed week against the one before
  /// (FR-21-21). Null when the toggle is off, nothing was spent in either
  /// week, or this week's summary was already sent (once per week).
  static AlertDecision? weeklySummary({
    required DateTime today,
    required WeekSpend week,
    required WeekSpend previous,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.weeklySummary) return null;
    final monday = lastWeekStart(today);
    final key = weeklyKey(monday);
    if (alerted.contains(key)) return null;
    if (week.spentMinor <= 0 && previous.spentMinor <= 0) return null;
    final sunday = monday.add(const Duration(days: 6));
    final range = monday.month == sunday.month
        ? '${monday.day}-${sunday.day} ${_mon(sunday.month)}'
        : '${monday.day} ${_mon(monday.month)}-'
            '${sunday.day} ${_mon(sunday.month)}';
    final diff = week.spentMinor - previous.spentMinor;
    final String cmp;
    if (previous.spentMinor <= 0) {
      cmp = 'Nothing spent the week before.';
    } else if (diff == 0) {
      cmp = 'Same as the week before.';
    } else {
      cmp = '${AlertText.money(diff.abs())} '
          '${diff > 0 ? 'more' : 'less'} than the week before.';
    }
    final top = week.topCategory;
    final topText = top == null || week.topCategoryMinor <= 0
        ? ''
        : ' Top: ${top.label} ${AlertText.money(week.topCategoryMinor)}.';
    return AlertDecision(
      kind: AlertKind.weeklySummary,
      key: key,
      channel: AlertChannel.budgetsBills,
      notificationId: AlertText.stableId(key),
      title: 'Week $range: ${AlertText.money(week.spentMinor)} spent',
      body: '$cmp$topText',
      link: 'hisaab://home',
    );
  }

  /// Reminder for a declared bill due today or tomorrow that is not paid yet
  /// (FR-21-30): once per (name, due date), from 08:00, with Mark paid and
  /// Skip this time.
  static List<AlertDecision> billReminders({
    required List<BillReminderInput> bills,
    required DateTime today,
    required int hour,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.billReminders || hour < 8) return const [];
    final out = <AlertDecision>[];
    for (final b in bills) {
      final days = daysBetween(today, b.nextDue);
      if (b.paid || days < 0 || days > 1) continue;
      final key = 'billrem:${b.name}:${_date(b.nextDue)}';
      if (alerted.contains(key)) continue;
      final payload = {
        'name': b.name,
        'amount': '${b.amountMinor}',
        'category': b.categoryName,
        if (b.accountId != null) 'accountId': '${b.accountId}',
        'key': key,
      };
      out.add(
        AlertDecision(
          kind: AlertKind.billReminder,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: '${b.name} ${AlertText.money(b.amountMinor)} due '
              '${days == 0 ? 'today' : 'tomorrow'}',
          body: 'Not paid yet.',
          link: 'hisaab://bills',
          actions: [
            AlertAction(
              id: 'billPaid',
              label: t('Mark paid'),
              payload: payload,
            ),
            AlertAction(
              id: 'billSkip',
              label: t('Skip this time'),
              payload: payload,
            ),
          ],
        ),
      );
    }
    return out;
  }

  /// "Netflix now ₹649 (was ₹499)" when a repeating payment's price changed
  /// (FR-21-31); once per charge. Uses the bill-reminders switch.
  static List<AlertDecision> priceChangeAlerts({
    required List<PriceChange> changes,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.billReminders) return const [];
    final out = <AlertDecision>[];
    for (final c in changes) {
      final key = 'price:${c.txId}';
      if (alerted.contains(key)) continue;
      out.add(
        AlertDecision(
          kind: AlertKind.priceChange,
          key: key,
          channel: AlertChannel.budgetsBills,
          notificationId: AlertText.stableId(key),
          title: '${c.name} now ${AlertText.money(c.newMinor)}',
          body: 'Was ${AlertText.money(c.oldMinor)}. '
              '${c.newMinor > c.oldMinor ? 'Price went up.' : 'Price went down.'}',
          link: 'hisaab://transaction/${c.txId}',
        ),
      );
    }
    return out;
  }

  /// Evening recap (FR-21-29): today's spend and how many payments still wait
  /// for a category. Silent on a day with neither, and before 21:00.
  static AlertDecision? dailySummary({
    required DateTime today,
    required int hour,
    required int spentMinor,
    required int paymentCount,
    required int uncategorisedCount,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.dailySummary || hour < 21) return null;
    final key = 'daily:${_date(today)}';
    if (alerted.contains(key)) return null;
    if (spentMinor <= 0 && uncategorisedCount <= 0) return null;
    return AlertDecision(
      kind: AlertKind.dailySummary,
      key: key,
      channel: AlertChannel.budgetsBills,
      notificationId: AlertText.stableId(key),
      title: spentMinor > 0
          ? 'Today: ${AlertText.money(spentMinor)} spent'
          : 'Today: nothing spent',
      body: [
        '$paymentCount ${paymentCount == 1 ? 'payment' : 'payments'}',
        if (uncategorisedCount > 0) '$uncategorisedCount to categorise',
      ].join(' · '),
      link: 'hisaab://transactions',
    );
  }

  /// Spend and top category of [txs] inside [fromMs, toMs): debits that are
  /// not transfers or review rows, in INR (FR-21-21).
  static WeekSpend weekSpend(Iterable<LedgerTx> txs, int fromMs, int toMs) {
    final inRange =
        txs.where((t) => t.timestamp >= fromMs && t.timestamp < toMs).toList();
    // Headline total is cash basis (ADR-0011): card purchases excluded, card
    // bill payments included. The top category still sees card purchases.
    final total = SpendCalc.totals(inRange, context: txs.toList()).spentMinor;
    final by = <Category, int>{};
    for (final t in inRange) {
      if (t.needsReview || t.excluded || t.type != TransactionType.debit) {
        continue;
      }
      final inr = SpendCalc.rupees(t);
      by.update(t.category, (v) => v + inr, ifAbsent: () => inr);
    }
    Category? top;
    var topMinor = 0;
    for (final e in by.entries) {
      if (e.value > topMinor) {
        top = e.key;
        topMinor = e.value;
      }
    }
    return WeekSpend(
      spentMinor: total,
      topCategory: top,
      topCategoryMinor: topMinor,
    );
  }

  /// Dedupe key of the update notification for [version].
  static String updateKey(String version) => 'update:$version';

  /// One "DhanKosh x.y.z is available" notification per version (FR-31-34).
  /// Null when the toggle is off, [version] is not newer than [installed],
  /// or it was already announced.
  static AlertDecision? updateAvailable({
    required String version,
    required String installed,
    required AlertSettings settings,
    required Set<String> alerted,
  }) {
    if (!settings.updateAvailable || version.isEmpty) return null;
    if (!isNewer(version, installed)) return null;
    final key = updateKey(version);
    if (alerted.contains(key)) return null;
    return AlertDecision(
      kind: AlertKind.updateAvailable,
      key: key,
      channel: AlertChannel.budgetsBills,
      notificationId: AlertText.stableId(key),
      title: t('DhanKosh {version} is available', args: {'version': version}),
      body: 'Open About and updates to install it.',
      link: 'hisaab://updates',
    );
  }
}
