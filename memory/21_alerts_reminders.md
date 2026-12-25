# Alerts & Reminders

| Field | Value |
|---|---|
| Feature ID | F-21 |
| Status | In progress (rules done; posting engine, native `alerts` channel, Alerts settings screen and launch-route handling landed but native Kotlin unverified on device; card reminders, untracked-change alerts, new-transaction/balance/statement notifications, action buttons and AlertsWorker scheduling pending; 2026-10-26: weekly summary (rule, engine check, toggle) added); 2026-10-27 parity: Card reminders, new-transaction alerts with category buttons and action routes (FR-21-22..25); untracked-change alerts still pending; Kotlin buttons uncompiled |
| Priority | P1 |
| Phase | 4 |
| Last Updated | 2026-12-25 |

## 1. Description

Alerts and Reminders is everything the app tells the user outside the app, plus the settings that control it. It sends a notification for each new transaction, budget warnings, low-balance warnings before a bill is debited, insurance renewals, credit-card bill reminders and a notice when a statement needs a password. It exists so the user hears about money events in time without opening the app. All checks run on the phone and each alert is sent only once.

## 2. What This Feature Will Do

- Notifies only where an action is needed (see the Action? column in 3.1); everything else goes to the Activity log ([22_activity_log.md](22_activity_log.md)).
- Notifies on each new spend or credit with a one-line text and 2 one-tap category guesses plus More….
- Saves the category the user taps and learns it for that merchant, with no confirmation notification (the pending one is removed; the event is logged).
- Notifies when a bank balance changes by an amount no transaction explains, at most once per account per day.
- Notifies when a category budget is used up; reaching the chosen percentage is only written to the Activity log.
- Warns when a bill due within 3 days is more than the paying account's known balance.
- Reminds of insurance renewals due within 7 days.
- Reminds of credit-card bills 5 days before, 2 days before, on the due date and once when overdue.
- Offers Mark paid and Remind tomorrow buttons on card reminders.
- Notifies when money moved on an account with no message, so the user can add it.
- Notifies when a statement arrives that needs a password, without showing any figures.
- Opens the matching screen when an alert is tapped.
- Never sends the same alert twice.
- Runs the checks every day, after transaction changes and when the app starts or syncs.
- Lets the user turn transaction alerts and card reminders on or off and choose the budget alert percentage (80, 90 or 95).
- Shows a banner when notifications are blocked in Android settings.

### 2.1 Inputs

- A newly added transaction from a live SMS or a payment-app notification.
- Balance and unexplained-difference results from account reconciliation.
- Budgets and monthly category totals, recurring bills and insurance policies, and credit-card bill positions already stored.
- A statement that arrives locked.
- The user's taps on notification buttons and on the three settings.
- A daily scheduled check, transaction changes, app start and the sync button.

### 2.2 Processing

1. Confirm notifications are allowed before sending anything.
2. For a new transaction, skip merged, duplicate and transfer entries, then suggest the user's most-used categories for that type.
3. For budgets, find the highest alert level reached this month and send it if not already sent.
4. For bills, compare the paying account's balance with the amount due in the next 3 days; for insurance, look 7 days ahead.
5. For credit cards, pick the most urgent reminder stage, skipping paid, snoozed or long-overdue bills.
6. Record a key for each sent alert so it is not repeated.
7. When the user taps Mark paid or Remind tomorrow, store the choice and remove the notification.
8. Run the checks one at a time so a failure in one does not stop the others.

### 2.3 Outputs

- The user sees notifications in three groups (New transactions, Budgets and bills, Statements) and the Notifications and alerts screen with its banner and settings.
- Stored on the phone: the three settings, the keys of alerts already sent, and the card reminder state (sent, paid, snoozed).
- Other features receive category choices ([09_categorization.md](09_categorization.md)) and deep links into their screens ([10_expense_tracking.md](10_expense_tracking.md), [12_recurring_transactions.md](12_recurring_transactions.md), [13_accounts_management.md](13_accounts_management.md), [05_statement_import.md](05_statement_import.md)).

### 2.4 Out of Scope

- Does not produce the data the alerts read: budgets ([10_expense_tracking.md](10_expense_tracking.md)), recurring and insurance detection ([12_recurring_transactions.md](12_recurring_transactions.md)), gap and balance reconciliation ([13_accounts_management.md](13_accounts_management.md)), card bill figures ([14_credit_cards.md](14_credit_cards.md)) and statement unlocking ([05_statement_import.md](05_statement_import.md)).
- Does not make the first-run notification permission request or show the in-app notice sheet ([17_dashboard_home.md](17_dashboard_home.md)).
- Does not offer quiet hours or a limit of 3 alerts per hour (proposed only, not in the existing app).

## 3. Behaviour in Existing App

Source: `app/src/main/kotlin/com/hisaab/app/notify/` (`Alerts.kt` 219 lines, `NewTransactionNotifier.kt` 146, `CardDueReminders.kt`, `BalanceNotifications.kt` 94, `StatementNotifications.kt` 72), `ui/more/AlertsScreen.kt` (80), analysis Part A 4.5 and 4.6, Part B 2.8.

### 3.1 Channels, ids and actions

| Notification | Action? | Channel id (name, importance) | Notification id | Trigger | Tap target | Actions |
|---|---|---|---|---|---|---|
| New transaction | Yes: pick a category | `new_transactions` ("New transactions", LOW) | `10000 + txId` | `NewTransactionNotifier.onIngested` | `hisaab://transaction/<id>` | Up to 3 category buttons (`CategoryActionReceiver`) |
| Category saved confirmation | No: never posted (2026-10-31); pending notification removed, Activity log entry | `new_transactions` | `10000 + txId` (replaces the above) | After a category button tap | none | none; auto-removed after 4 s |
| Balance updated | No: Activity log only | `new_transactions` | `9000` | `BalanceNotifications.onBalancesUpdated` | opens the app (no deep link) | none |
| Budget alert | Used up (100%): yes. Earlier user-percent level: no, Activity log only | `budgets_bills` ("Budgets & bills", DEFAULT) | `key.hashCode()` | `AlertsChecker.checkBudgets` | `hisaab://budgets` | none |
| Upcoming payment (low balance) | Yes: add money | `budgets_bills` | `key.hashCode()` | `checkUpcoming` | `hisaab://bills` | none |
| Insurance renewal | Yes: renew | `budgets_bills` | `key.hashCode()` | `checkUpcoming` | `hisaab://bills` | none |
| Untracked change | Yes: assign it | `budgets_bills` | `key.hashCode()` (key `gap:<gapKey>`) | `checkGaps` | `hisaab://account/<accountId>` | none |
| Card bill reminder | Yes: pay, Mark paid, Remind tomorrow | `budgets_bills` | `30000 + cardId * 3` | `CardDueReminderChecker.check` | `hisaab://account/<cardId>` | "Mark paid" (request id +1, action `com.hisaab.app.CARD_DUE_PAID`), "Remind tomorrow" (+2, `com.hisaab.app.CARD_DUE_SNOOZE`) via `CardDueActionReceiver` |
| Statement needs password | Yes: unlock | `statements` ("Statements", DEFAULT) | `4000 + statementId` | `StatementNotifications.onLocked` | `hisaab://statements?unlock=<statementId>` | none |

Opt-in or default-on single-purpose posts kept as they are (shorter text): weekly summary (opt-in), update available.

Flutter 2026-10-31 (action-only): the table's Action? column is the rule. New transaction: title "Spent ₹X at <merchant>", one body line "<bank> ••1234 · <Category>". Card reminder body "₹X · pay by 22 Oct · min ₹Y". Statement: "<bank> statement needs a password" / "Tap to unlock it.". Low balance: "<account> ••1234 has ₹300, add ₹349.". Renewal body "Last premium ₹X on <date>.". Budget used up body "₹10,200 of ₹10,000 spent, ₹200 over.". Since 2026-12-25 (FR-21-39) bodies use short lines, replacing the one-line rule.

Channel descriptions: `new_transactions` "Each new transaction, with buttons to change its category"; `budgets_bills` "Budget limits, payments due from a low balance, and insurance renewals"; `statements` "A statement arrived that needs its password". Every post first checks `NotificationManagerCompat.areNotificationsEnabled()` and swallows `SecurityException`; small icon `ic_stat_statement`; every string goes through the translation function. Receivers `CategoryActionReceiver` and `CardDueActionReceiver` are not exported and use `goAsync()` with the app scope.

### 3.2 New-transaction notification (`NewTransactionNotifier`)

- Sent only when the ingest outcome is `INSERTED` (not merged, duplicate, or rescan), the setting `transaction_notifications` is on, and the transaction is not a TRANSFER (type or category). Callers seen: live SMS receiver (source "SMS") and the payment-app listener (source "APP"); the transaction is found from `(source, messageId)`.
- Title: CREDIT "{amount} received from {who}", otherwise "{amount} at {who}" with `amount = Money.format(amountMinor, currency)` (paise shown only when non-zero, foreign currency symbol kept) and `who = merchant ?? bankName`.
- Text: "{Category label}[ · ••{last4}] · expand to change". `setOnlyAlertOnce`, `setAutoCancel`, category STATUS.
- Category buttons (`alternatives(current, type)`): the categories this user picked most often for the same transaction type in the last 90 days (`transactions.categoryUsage(type, since)`, already ordered by use), followed by defaults - CREDIT: SALARY, REFUND, INCOME, TRANSFER; otherwise FOOD, GROCERIES, SHOPPING, TRANSPORT, BILLS - `distinct`, excluding the current category and OTHER, first 3. Request code `id * 31 + category.ordinal`.
- Tapping a button: `repository.setCategory([id], category)` (also learns the merchant rule, [09_categorization.md](09_categorization.md)), then replaces the notification (same id) with title "Saved as {category}" and text "DhanKosh will use it for this merchant from now on.", timeout 4 s.

### 3.3 Balance-updated notification (`BalanceNotifications`)

Shown when statement/SMS balances reveal an unexplained difference (`BalanceGap` list from the reconciler, [13_accounts_management.md](13_accounts_management.md)). Requires `transaction_notifications`. At most one notification per account per IST day (`BalanceReconciler.due(lastDay, today)`, SharedPreferences `balance-updates`, per account key -> last epoch day). One notification id 9000, merged as more accounts update that day: single -> title "{what} updated", text "{amount} not explained · transactions may be missing"; several -> title "{n} balances updated", text = lines joined by " · ", InboxStyle with summary "transactions may be missing". Line = "{label} · {amount} not explained" with `amount = Money.format(|unexplained|, showPaise=false)`. Tap opens the app. Uses the `new_transactions` channel.

### 3.4 Budget alerts (`AlertsChecker.checkBudgets`)

For the current calendar month: for each budget, `used` = category total of DEBIT and INVESTMENT rows in the month (`observeCategoryTotals`, rupee-valued); `levels = distinct([budgetAlertPercent, 100]) sorted descending`; for each level: if `used * 100 < limit * level` continue; key `budget:<CATEGORY>:<yyyy-MM>:<level>`; if the key is in `alertedKeys` stop (the highest reached level was already announced); otherwise notify and store the key and stop (so only the highest reached level is sent). Title: "{Category}: budget used up" (level 100) or "{Category}: {level}% of budget used"; text: if `left > 0` "{used} of {limit} spent. {left} left for {Month yyyy}." else "{used} spent against {limit}, {over} over." (amounts `Money.format(.., showPaise=false)`). Tap `hisaab://budgets`. Runs after every transaction change (`TransactionsChangedHub`), on the Home sync button, and once a day. `budget_alert_percent` default 90; the screen offers 80/90/95. Budget CRUD: [10_expense_tracking.md](10_expense_tracking.md).

### 3.5 Upcoming payments and renewals (`checkUpcoming`)

- Inputs: transactions of the last 400 days, accounts with activity since the month start, merged map, manual recurring items. Items = `Planning.withManual(Planning.recurring(...), manual, today)` that are not income ([12_recurring_transactions.md](12_recurring_transactions.md)).
- For each item with `daysUntil(nextDue)` in 0..3: the paying account = the item's account resolved through merge, then through a debit card's linked account; it must be `ACCOUNT` kind with a known `currentBalanceMinor` strictly less than the amount; key `bill:<name>:<nextDue>`; not previously alerted. Title: 0 days "{name} {amount} due today", 1 "{name} {amount} due tomorrow", else "{name} {amount} due in {days} days". Text: "{account} ••{last4} has {balance}. Add {shortfall} so it doesn't bounce." where account = nickname or bank name. Tap `hisaab://bills`.
- Renewals: `Planning.policies(...)` that are not monthly, due in 0..7 days; key `renewal:<insurer>:<nextDue>`; title "{kind} insurance renews today" or "{kind} insurance renews in {days} days"; text "{insurer}: last premium {amount} on {date}. Renew in time to stay covered."; tap `hisaab://bills`.

### 3.6 Untracked change (`checkGaps`)

Requires `transaction_notifications`. `gaps.openNow()` filtered to gaps whose `toTime` is within the last 14 days (`GAP_ALERT_DAYS`), at most 3 per run; each is announced once (`markNotified`). Title "Untracked change"; text by case with `who = BalanceReconciler.accountLabel(bank, last4, nickname)`, `amount = |delta|` without paise: card & money left "{account}: {amount} of limit used with no message. Add it?"; card & came in "{account}: {amount} of limit freed with no message. Add it?"; account & left "{account}: {amount} left the account with no message. Add it?"; else "{account}: {amount} came in with no message. Add it?". Key `gap:<gap.key>`; tap `hisaab://account/<accountId>`. Gap detection and the Add/Assign/Ignore card: [13_accounts_management.md](13_accounts_management.md).

### 3.7 Credit-card bill reminders (`CardDueReminders.kt`)

- Stages `DueStage`: `DAYS_5 (5)`, `DAYS_2 (2)`, `DUE_DAY (0)`, `OVERDUE (-1)`. `CardDueReminderPlan.next(now, dueDate, sentStages, paid, snoozedUntil)`: paid -> null; `snoozedUntil != null && now < snoozedUntil` -> null; `days = dueDate - now`; `days < -7` (`OVERDUE_WINDOW`) -> null; stage = the entry with the smallest offset among those with `days <= offset` (only the most urgent stage reached); null if none or already sent. `markSent` records the stage and every stage with a larger or equal offset as sent.
- Check (daily in `AlertsWorker`, at app start, and cheap to re-run): cards = credit-card rows that are not hidden; for each card the position from `CardDues.position(statements, balance, cardFlow since window, today)`; `billed > 0` and a due day required, otherwise any existing notification for that card is cancelled; if reminders are off (`card_due_reminders`) nothing is sent; if the stage is null and the bill is marked paid the notification is cancelled; sends only when notifications are enabled; on success the stage is marked sent. Bill maths: [14_credit_cards.md](14_credit_cards.md).
- Text: title `days < 0` "{card} bill overdue", 0 "{card} bill due today", 1 "{card} bill due tomorrow", else "{card} bill due in {days} days" (card = nickname if not blank else bank name); body "{amount} · pay by {d MMM}." or "About {amount} · pay by {d MMM}." when estimated, plus " Minimum {amount}." when the minimum due is known (amounts without paise). One notification per card (a later stage replaces the earlier one; id offset by 3 so action request codes +1/+2 stay unique). "Mark paid" stores `paid` for `(card, dueEpochDay)` and cancels the notification (no ledger entry; clears manual overrides elsewhere); "Remind tomorrow" stores `snoozed` until `today + 1` and cancels.
- Store (DataStore `card_due_reminders`): `sent` set of "cardId|dueEpochDay|STAGE", `paid` set of "cardId|dueEpochDay", `snoozed` set of "cardId|dueEpochDay|untilEpochDay" (one per card+due); entries older than 120 days past the due date are pruned on write.

### 3.8 Statement locked notice (`StatementNotifications`)

On a password-protected statement: title "{bank} statement detected" (or "A statement detected"), text "It's password protected. Tap to enter the password so DhanKosh can read it.", BigText "{file} is password protected. Tap to enter its password. It's read and kept only on this phone."; category REMINDER; never shows figures; id `4000 + statementId`; tap opens the unlock dialog ([05_statement_import.md](05_statement_import.md)).

### 3.9 Scheduling

`AlertsWorker` (HiltWorker, unique periodic `daily-alerts`, 1 day, `KEEP`): runs `cardDues.check()`, `alerts.checkUpcoming()`, `alerts.checkBudgets()`, `alerts.checkGaps()` each in `runCatching`, returns success. `TransactionsChangedHub` (after any transaction change): update the home widget ([30_home_widget.md](30_home_widget.md)) and `checkBudgets()`. App start runs `cardDueReminders.check()` and schedules the worker ([17_dashboard_home.md](17_dashboard_home.md) sync also runs budget/upcoming checks). A process-wide `Mutex` serialises checks.

### 3.10 Alerts screen (`AlertsRoute`, `AlertsScreen.kt:35`)

Scaffold "Notifications & alerts" with cards:

1. Banner (only when notifications are disabled; re-checked on every resume): "Notifications are off" / "Android is blocking alerts from DhanKosh" with button "Allow" (opens the app's notification settings; the lock is skipped once).
2. Card "Transactions": switch "Transaction alerts" - "Each new spend, with quick category buttons" (`transaction_notifications`, default on).
3. Card "Budgets": text "Alert me when a budget reaches", `Segmented` 80% / 90% / 95% (`budget_alert_percent`), help "You are also told when a budget is used up."
4. Card "Credit cards": switch "Card bill reminders" - "5 days, 2 days and on the due date" (`card_due_reminders`, default on).

## 4. User Stories

1. As a user I get a notification for each new spend and can fix its category from the notification.
2. As a user I am warned when a category budget reaches my chosen percentage and again when it is used up.
3. As a user I am warned before a bill is debited from an account that cannot cover it.
4. As a user I am reminded of insurance renewals a week before.
5. As a user I get credit-card bill reminders 5 days and 2 days before, on the due date, and once after it is overdue, and can mark the bill paid or snooze it for a day.
6. As a user I am told when money moved on an account without any message so I can add it.
7. As a user I choose which alerts I receive and what budget percentage triggers one.
8. As a user I never get the same alert twice.

## 5. Functional Requirements (FR-21-01 ...)

1. FR-21-01: Create three channels with the ids, names, importance and descriptions in section 2.1 before posting; reuse them if present.
2. FR-21-02: Post a new-transaction notification only for newly inserted (not merged/duplicate/rescanned) non-transfer transactions from live SMS and payment-app notifications when `transaction_notifications` is on; title, text, id (10000 + txId) and tap link per section 2.2.
3. FR-21-03: Title "Spent ₹X at <merchant>" (credit "Received ₹X from <merchant>"); one body line "<bank> ••<last4> · <Category>" (no multi-line text). Buttons: up to 2 best-guess categories (earlier categories of the same merchant first, then 90-day usage for the same type, then defaults; excluding the current category and OTHER) followed by "More…" (route `/alert-action?a=more&txId=`). Tapping a guess sets the category, learns the merchant rule and removes the notification; no confirmation is posted (FR-21-27).
4. FR-21-04: A "balance updated" event (at most once per account per IST day when `transaction_notifications` is on) is informational: `AlertRules.balanceUpdatedAlert` returns a `logOnly` decision and nothing is posted (FR-21-27). Not yet wired to a caller.
5. FR-21-05: `checkBudgets` finds the highest reached level of {user percent, 100} once per (category, month, level); level 100 ("used up") is posted, the user-percent level is `logOnly` (stored once, written to the Activity log, never posted); it runs after every transaction change, on sync, and daily.
6. FR-21-06: `checkUpcoming` alerts for non-income recurring items due in 0-3 days whose paying bank account balance is known and lower than the amount, once per (name, due date), with the title/text variants in section 2.5.
7. FR-21-07: `checkUpcoming` alerts for non-monthly insurance renewals due in 0-7 days once per (insurer, due date).
8. FR-21-08: `checkGaps` announces at most 3 recent (last 14 days) untracked changes per run, once each, when `transaction_notifications` is on, with the four text variants.
9. FR-21-09: Card reminders follow `CardDueReminderPlan` (stages 5, 2, 0, overdue; only the most urgent stage; none after 7 days overdue; none if paid or snoozed) and are cancelled when the bill is no longer billed or paid.
10. FR-21-10: The reminder carries "Mark paid" and "Remind tomorrow" actions that persist `paid` or `snoozed` state without opening the app, and cancel the notification.
11. FR-21-11: Reminder state (sent stages, paid, snoozed) is stored per card and due date and pruned 120 days after the due date.
12. FR-21-12 (body from 2026-11-06: the mail's subject with amounts removed, one line of 70 characters, else "Tap to unlock it."; [Statement import](05_statement_import.md) FR-05-30): A statement-locked notification (channel `statements`, id 4000 + id) shows only issuer and file name (title "<bank> statement needs a password", body "Tap to unlock it.") and opens the unlock dialog.
13. FR-21-13: `AlertsWorker` runs once a day (unique, keep-existing) and executes card reminders, upcoming/renewals, budgets and gaps, each isolated so one failure does not stop the rest; the app also runs card reminders at start.
14. FR-21-14: Alert de-duplication keys (`budget:`, `bill:`, `renewal:`, `gap:`) are persisted (cap 300 most recent) and checked before sending.
15. FR-21-15: Tapping any alert deep-links to the matching screen (`hisaab://transaction/<id>`, `budgets`, `bills`, `account/<id>`, `statements?unlock=<id>`).
16. FR-21-16: Before posting, verify that notifications are enabled and swallow permission errors; never log notification text.
17. FR-21-17: The Alerts screen shows the "Notifications are off" banner (re-checked on resume) with an Allow action, the Transaction alerts switch, the 80/90/95 budget segmented control, and the Card bill reminders switch, each persisting immediately.
18. FR-21-18: Settings defaults: `transaction_notifications = true`, `budget_alert_percent = 90`, `card_due_reminders = true`.
19. FR-21-19: A global mutex serialises alert checks so concurrent triggers cannot double-send.
20. FR-21-20: All amounts in alert text use Indian grouping; amounts without paise except in the new-transaction title (`Money.format` default).
21. FR-21-21: Weekly summary (new; setting `weekly_summary_alert`, bool, default false, switch "Weekly summary" on the Alerts screen). On any alerts run the engine looks at the last completed Monday-to-Sunday IST week and the week before it (debits that are not transfers or review rows, INR). If the toggle is on, something was spent in either week and the key `weekly:<monday yyyy-MM-dd>` is not in the alerted keys, it posts once: title "Week 14-20 Sep: ₹4,200 spent", body "₹1,100 less than the week before. Top: Food & Dining ₹1,800." ("more", "Same as the week before." or "Nothing was spent the week before."). The key is stored after a successful post, so a week is announced once; opening the app later in the week still sends it. Link `hisaab://home`, id `AlertText.stableId(key)`.
22. FR-21-22: The engine shall post card bill reminders (stages 5 days, 2 days, due day, overdue) from `CardDueService` cards, honouring paid, snoozed and already-sent state kept in `CardReminderStateStore`, and mark the stage sent only after a successful post.
23. FR-21-23: Notification buttons (card Mark paid, Remind tomorrow, new-transaction category buttons) shall open the in-app route `/alert-action?a=<paid|snooze|category>&...`; `AlertActionHandler` runs the action once (mark paid, snooze to the next day, set category and remove the pending notification) and returns home. Kotlin only launches the route.
24. FR-21-24: The engine shall post a new-transaction notification (with up to 3 category buttons) for non-transfer, non-review rows created in the last 30 minutes, once per row (key `tx:<id>`), when transaction notifications are on.
25. FR-21-25: The weekly summary total shall use the cash-basis `SpendCalc.totals` (ADR-0011: card purchases excluded, card bill payments included).
26. FR-21-26: "More…" opens the app on a "Change category" modal bottom sheet over the transaction (`ChangeCategoryScreen`, behind the app lock): lists every category of the type (spend or income side, current always shown) with a colour dot, a check on the current one; tapping one saves it like a guess (setCategory, merchant rule learned, pending notification removed) and closes to home; dismissing changes nothing. No tags field (not in the schema).
27. FR-21-27: Action-only notifications. Only events that need the user to act are posted (new transaction category, card bill, statement password, low-balance payment, insurance renewal, untracked change, budget used up); opt-in weekly summary and update-available stay. Informational events (balance updated, budget at the user percent, category saved) post nothing: `AlertDecision.logOnly` decisions store their dedupe key and are written to the Activity log, also when OS notifications are blocked. Every posted notification and every informational event leaves an `ALERTS` Activity-log entry (one per kind per engine run, code `sent:<kind>` or `log:<kind>`, count; codes and counts only, [22_activity_log.md](22_activity_log.md) FR-22-18, [35_diagnostic_log.md](35_diagnostic_log.md) privacy rules). Notification text is one title line and at most one short body line.
28. FR-21-28: The Alerts screen says which notifications need action ("Only alerts that need action notify. The rest go to the Activity log."), each switch has a one-line subtitle, and the budget control notes that only "used up" notifies.
29. FR-21-29: Daily summary (opt-in, setting `daily_summary_alert`, default off; Alerts screen switch "Daily summary"). A daily job at about 21:00 local (`daily-summary`, runs the alert check) posts "Today: ₹X spent" with "N payments · M to categorise" once per day (key `daily:<date>`, Budgets & bills channel, opens Transactions). Nothing is posted before 21:00, on a day with no spend and nothing to categorise, or when off. Today's spend uses the cash-basis total (left-out rows excluded); the job is cancelled when the switch is turned off. Saved in the backup settings.
30. FR-21-30: Bill reminders (setting `bill_reminders_alert`, default on; Alerts switch "Bill reminders"). A daily job at about 09:00 local (`bill-reminders`, re-requested at every app start) runs the alert check. From 08:00 it posts "<name> ₹X due tomorrow" (or "today") once per (name, due date) for bills the user declared (own recurring items and loan EMIs) that the ledger does not already show as paid this cycle. Buttons: Mark paid books a manual debit of that amount, payee and category on the bill's account (the account is used only if it still exists); Skip this time books nothing. Detected (undeclared) subscriptions get no reminder.
31. FR-21-31: Price-change alert: "<name> now ₹X" with "Was ₹Y. Price went up/down." once per charge (key `price:<txId>`, Budgets & bills channel, opens the transaction). It follows the Bill reminders switch.
32. FR-21-32: Low-balance bill alerts and insurance renewal alerts skip an item already paid for its due date (same rule as FR-12-23).
33. FR-21-33: A new SMS or payment-app transaction notification reads "What was this for? · <bank> ••<last4>" with up to three buttons: the category the app chose (or its best guess when it chose Other), "Not an expense" ("Not income" for a credit; the row stays but leaves every total) and More…. Tapping a category saves and learns it.
34. FR-21-34: Mail and statement rows never post a notification; only rows with an SMS or payment-app source do. What mail leaves to decide (possible duplicates) shows in the app (Home Needs attention, Review).
35. FR-21-35: A new-transaction notification fades after 24 hours, and opening the app removes the ones still in the bar, so only unread ones stay.
36. FR-21-36: Notification actions that change data run only from a tap on the app's own notification. Kotlin accepts an `/alert-action` route only with the app's private token; Dart runs it only when opened by that tap. Links and other apps just land on Home.
FR-21-37: Spending warnings (on by default). Possible double charge: two debits with different bank references, same payee, amount and account, within 10 minutes, the later saved in the last 24 hours. Once per pair.
FR-21-38: Category spike: this month's debits in a category are at least 150% of the three-month average and Rs 2,000 above it, with spend in two of those months. Once per category and month.
FR-21-39: Notification text is arranged in short lines. New transaction: title "₹X spent · <merchant>" (or "received"), lines "<bank> ••1234" and "What was this for?". Budget, low-balance bill, card bill and weekly summary put each fact on its own line. The status bar uses a single-colour rupee icon.

## 6. Non-Functional Requirements (performance, battery, privacy, offline)

- Performance: each check reads at most 400 days of rows and the budget totals; under 200 ms typical; alert posting is non-blocking.
- Battery: one daily periodic job (no network, no wake-ups beyond WorkManager); ingest-driven checks piggy-back on existing writes; target total under 1%/day.
- Privacy: all checks local; notification text for statements never contains figures; payment-app notification text is never logged; amounts shown in alerts are real (lock-screen visibility follows the OS; use `VISIBILITY_PRIVATE`/public version when hide-amounts is on - see section 17).
- Offline: fully offline.
- Reliability: de-duplication keys persist across restarts and reinstalls of the worker; a failed post never marks an alert as sent (see section 17 for the existing exception).
- Accessibility: action buttons have text labels; titles are self-contained.
- Localisation: all texts via translation keys with `{named}` placeholders ([29_localization.md](29_localization.md)).

## 7. UI / Screens & User Flow (screen list + flow diagram)

| Screen / surface | Source (Kotlin) | Notes |
|---|---|---|
| Notifications & alerts screen | `AlertsScreen.kt:35` | Banner, 2 switches, budget segmented |
| New transaction notification (expanded with buttons) | `NewTransactionNotifier.kt:64-83` | Up to 3 category buttons |
| Category saved confirmation | No: never posted (2026-10-31); pending notification removed, Activity log entry | `NewTransactionNotifier.kt:133` | 4 s |
| Balance updated notification | `BalanceNotifications.kt:64` | Single and inbox styles |
| Budget alert notification | `Alerts.kt:73` | Two levels |
| Upcoming payment / renewal notification | `Alerts.kt:101,118` | Low balance, insurance |
| Untracked change notification | `Alerts.kt:143` | Opens account |
| Card bill reminder (Mark paid / Remind tomorrow) | `CardDueReminders.kt:158` | Staged |
| Statement locked notification | `StatementNotifications.kt:38` | Opens unlock dialog |

```mermaid
flowchart TD
  T["Transaction inserted (live SMS / app notification)"] --> N1{"transaction_notifications on and not transfer?"}
  N1 -- "yes" --> N2["New-transaction notification + up to 3 category buttons"]
  N2 -- "button tap" --> N3["setCategory + learn rule; Saved as category (4 s)"]
  N2 -- "tap body" --> N4["Transaction detail"]
  C["Any transaction change"] --> B["checkBudgets"]
  W["Daily AlertsWorker"] --> CD["Card due reminders"]
  W --> UP["checkUpcoming: bills + renewals"]
  W --> B
  W --> GP["checkGaps"]
  CD --> CD1{"stage due and not paid/snoozed?"}
  CD1 -- "yes" --> CD2["Reminder with Mark paid / Remind tomorrow"]
  B --> BA["Budget alert (highest level, once)"]
  UP --> UA["Low-balance or renewal alert"]
  GP --> GA["Untracked change alert (max 3)"]
  BA --> D["Deep link: Budgets"]
  UA --> E["Deep link: Bills"]
  GA --> F["Deep link: Account"]
  CD2 --> G["Deep link: Account"]
  S["Alerts screen"] --> S1["Switches and 80/90/95 control persist"]
  S1 --> B
```

Reference GIFs (all Status: Pending, not yet captured):

- ![Notifications & alerts](../assets_reference/21_alerts_reminders/alerts_settings.gif) (Status: Pending, not yet captured)
- ![Alerts: notifications off banner](../assets_reference/21_alerts_reminders/alerts_banner_off.gif) (Status: Pending, not yet captured)
- ![New transaction notification](../assets_reference/21_alerts_reminders/notification_new_transaction.gif) (Status: Pending, not yet captured)
- ![Category button saved](../assets_reference/21_alerts_reminders/notification_category_saved.gif) (Status: Pending, not yet captured)
- ![Budget alert notification](../assets_reference/21_alerts_reminders/notification_budget.gif) (Status: Pending, not yet captured)
- ![Bill low balance notification](../assets_reference/21_alerts_reminders/notification_bill_low_balance.gif) (Status: Pending, not yet captured)
- ![Card bill reminder](../assets_reference/21_alerts_reminders/notification_card_due.gif) (Status: Pending, not yet captured)
- ![Balance updated notification](../assets_reference/21_alerts_reminders/notification_balance_updated.gif) (Status: Pending, not yet captured)
- ![Untracked change notification](../assets_reference/21_alerts_reminders/notification_gap.gif) (Status: Pending, not yet captured)
- ![Statement locked notification](../assets_reference/21_alerts_reminders/notification_statement_locked.gif) (Status: Pending, not yet captured)

## 8. Data Models (Dart entities + fields + types)

In `lib/features/alerts_reminders/domain/entities/`. Amounts `int` paise.

```dart
enum DueStage { days5(5), days2(2), dueDay(0), overdue(-1); const DueStage(this.offsetDays); final int offsetDays; }

enum AlertChannel { newTransactions, budgetsBills, statements }

@freezed
class AlertSettings with _$AlertSettings {
  const factory AlertSettings({
    @Default(true) bool transactionNotifications,
    @Default(90) int budgetAlertPercent,       // UI offers 80, 90, 95
    @Default(true) bool cardDueReminders,
  }) = _AlertSettings;
}

@freezed
class AlertMessage with _$AlertMessage {
  const factory AlertMessage({
    required String key,            // dedupe key, e.g. budget:FOOD:2026-10:90
    required AlertChannel channel,
    required int notificationId,
    required String title,
    required String body,
    required String link,           // hisaab://...
    @Default([]) List<AlertAction> actions,
  }) = _AlertMessage;
}

@freezed
class AlertAction with _$AlertAction {
  const factory AlertAction({required String id, required String label, required Map<String, String> payload}) = _AlertAction;
}

@freezed
class CardDueState with _$CardDueState {
  const factory CardDueState({
    required int cardId, required int dueEpochDay,
    @Default({}) Set<DueStage> sent,
    @Default(false) bool paid,
    int? snoozedUntilEpochDay,
  }) = _CardDueState;
}

@freezed
class BalanceGap with _$BalanceGap {
  const factory BalanceGap({required String key, required String label, required int unexplainedMinor}) = _BalanceGap;
}
```

`UntrackedGap` (`key`, `accountId`, `deltaMinor`, `card`, `moneyLeft`, `toTime`) is defined in [13_accounts_management.md](13_accounts_management.md); `Recurring`, `InsurancePolicy` in [12_recurring_transactions.md](12_recurring_transactions.md); `CardPosition` in [14_credit_cards.md](14_credit_cards.md).

Pure planner (testable without the OS):

```dart
DueStage? nextDueStage({required DateTime now, required DateTime dueDate, required Set<DueStage> sent, required bool paid, DateTime? snoozedUntil});
List<Category> alternativeCategories({required Category current, required TransactionType type, required List<Category> usedMostFirst});
```

## 9. Database Tables / Changes

Settings in the key-value store ([26_settings_data_sources.md](26_settings_data_sources.md)): `transaction_notifications` (bool, default true), `budget_alert_percent` (int, default 90), `card_due_reminders` (bool, default true), `notifications_asked` (bool). Replace the DataStore string sets with Drift tables (the DataStore `alerted_keys` set capped at 300; `card_due_reminders` sets pruned at 120 days; SharedPreferences `balance-updates`):

```dart
class AlertedKeys extends Table {
  TextColumn get key => text()();                 // budget:CAT:yyyy-MM:level | bill:name:date | renewal:insurer:date | gap:key
  IntColumn get sentAt => integer()();            // epoch ms; keep newest 300, prune older on insert
  @override
  Set<Column> get primaryKey => {key};
}

class CardDueReminderState extends Table {
  IntColumn get cardId => integer()();
  IntColumn get dueEpochDay => integer()();
  TextColumn get stagesSent => text().withDefault(const Constant(''))(); // csv of DueStage names
  BoolColumn get paid => boolean().withDefault(const Constant(false))();
  IntColumn get snoozedUntilEpochDay => integer().nullable()();
  @override
  Set<Column> get primaryKey => {cardId, dueEpochDay};
}

class BalanceNoticeDays extends Table {
  TextColumn get accountKey => text()();          // per account key from the reconciler
  IntColumn get lastEpochDay => integer()();      // IST day of the last notice
  @override
  Set<Column> get primaryKey => {accountKey};
}
```

Prune `CardDueReminderState` rows whose `dueEpochDay` is more than 120 days old on every write. Reads (other features): `budgets`, `transactions` (category totals, `categoryUsage(type, sinceMs)` = `SELECT category, COUNT(*) FROM transactions WHERE type = ? AND timestamp >= ? GROUP BY category ORDER BY COUNT(*) DESC`), `accounts`, `statements`, `recurring`, `transaction_sources` (message id to transaction id).

## 10. Business Rules & Logic (regex, parsing rules, algorithms, thresholds)

Constants: card stages 5, 2, 0, -1; overdue window 7 days; upcoming window 0-3 days; renewal window 0-7 days; gap window 14 days, max 3 per run; `alerted_keys` cap 300; reminder-state prune 120 days; category-usage window 90 days; saved-confirmation timeout 4000 ms; notification id bases 10000, 9000, 30000 (x3), 4000; budget levels {user percent, 100}.

Card-due staging table (`now`, `due` in days):

| days to due | Stage chosen | Notes |
|---|---|---|
| 10 | none | no offset >= 10 |
| 5, 4, 3 | DAYS_5 | sent once |
| 2, 1 | DAYS_2 | a card first seen at 1 day gets the 2-day reminder only |
| 0 | DUE_DAY | |
| -1 .. -7 | OVERDUE | sent once |
| <= -8 | none | window over |

`markSent(stage)` also marks every stage with offset >= stage's offset as sent (so a DAYS_2 send marks DAYS_5 and DAYS_2).

Budget alert algorithm:

```text
for b in budgets:
  used = categoryTotal(b.category, thisMonth)
  for level in distinct([alertPercent, 100]) sorted desc:
    if used * 100 < b.limit * level: continue
    key = "budget:${b.category.name}:${yyyy-MM}:$level"
    if key in alerted: break
    notify(...); alerted.add(key); break
```

Worked example: limit ₹10,000 FOOD, percent 90. Used ₹9,000 -> level 100 not reached, level 90 reached -> "Food: 90% of budget used" and key `...:90`. Later used ₹10,200 -> level 100 reached, key `...:100` new -> "Food: budget used up" ("₹10,200 spent against ₹10,000, ₹200 over."). Later checks do nothing.

Low-balance alert example: bill "Netflix" ₹649 due in 2 days, paying account HDFC ••1234 balance ₹300 -> "Netflix ₹649 due in 2 days" / "HDFC ••1234 has ₹300. Add ₹349 so it doesn't bounce." Key `bill:Netflix:2026-10-19`.

Category-button example: HDFC debit ₹250 at Swiggy, category FOOD; last-90-days DEBIT usage order SHOPPING, FOOD, TRANSPORT, OTHER -> buttons: Shopping, Transport, Groceries (current FOOD and OTHER excluded; defaults GROCERIES next).

Notification texts: section 2 lists each; Money formatting `Money.format` (₹ with en-IN grouping, paise only when non-zero, `showPaise=false` where noted).

Dedup keys: exact formats in section 9; stored after the notification call (existing behaviour; see section 17).

## 11. Platform / Native Requirements (permissions, channels, background work)

- Permission: `POST_NOTIFICATIONS` (Android 13+), requested once from Home ([17_dashboard_home.md](17_dashboard_home.md)); `areNotificationsEnabled` checked before each post; Allow button opens app notification settings (`Settings.ACTION_APP_NOTIFICATION_SETTINGS` with the package extra).
- Flutter packages: `flutter_local_notifications` (channels, actions, big text, inbox style, `timeoutAfter`, `onlyAlertOnce`, `autoCancel`), `workmanager` (daily periodic task named `daily-alerts`, keep-existing), `app_links`/`go_router` for `hisaab://` deep links (payload carries the link).
- Notification actions must run without opening the UI: use `onDidReceiveBackgroundNotificationResponse` (top-level `@pragma('vm:entry-point')` function that opens the Drift database in the background isolate) for category buttons and Mark paid / Remind tomorrow; or a small native `BroadcastReceiver` that calls a headless Dart entry point.
- Android 12+ exact timing is not required (daily job is approximate); no exact-alarm permission.
- Manifest: `POST_NOTIFICATIONS`; receivers not exported.
- iOS (future): no SMS-driven notifications; reminders would be scheduled local notifications.

## 12. Dependencies (other features → link to their memory file; packages)

Features: [02_sms_ingestion.md](02_sms_ingestion.md) and [04_notification_ingestion.md](04_notification_ingestion.md) (ingest outcomes that trigger new-transaction alerts), [05_statement_import.md](05_statement_import.md) (locked statements), [09_categorization.md](09_categorization.md) (setCategory + rule learning, categories), [10_expense_tracking.md](10_expense_tracking.md) (budgets, category totals), [12_recurring_transactions.md](12_recurring_transactions.md) (recurring and policies), [13_accounts_management.md](13_accounts_management.md) (balances, gaps, reconciliation), [14_credit_cards.md](14_credit_cards.md) (CardDues position), [17_dashboard_home.md](17_dashboard_home.md) (permission prompt, sync-triggered checks), [30_home_widget.md](30_home_widget.md) (refresh on change), [25_security_privacy.md](25_security_privacy.md) (hide amounts), [26_settings_data_sources.md](26_settings_data_sources.md) (settings store), [29_localization.md](29_localization.md).

Packages: `flutter_local_notifications`, `workmanager`, `permission_handler`, `flutter_riverpod`, `drift`, `freezed`, `timezone` (IST day for balance notices).

## 13. Folder Location (lib/features/<name>/...)

```text
lib/features/alerts_reminders/
  data/
    notification_service.dart             # channels, post, cancel, action handlers
    alert_store.dart                      # alerted keys, card due state, balance notice days (Drift)
    alerts_worker.dart                    # workmanager callback: daily-alerts
  domain/
    entities/alert_message.dart, alert_settings.dart, card_due_state.dart, due_stage.dart
    usecases/check_budgets.dart, check_upcoming.dart, check_gaps.dart, check_card_dues.dart,
             next_due_stage.dart, alternative_categories.dart, notify_new_transaction.dart, notify_balance_updated.dart
  presentation/
    alerts_screen.dart
    providers/alert_settings_provider.dart
    widgets/notifications_off_banner.dart
android/app/src/main/kotlin/com/hisaab/notifications/   # optional native action receivers
```

## 14. Edge Cases & Error Handling

- Notifications disabled at OS level: posts are skipped; the Alerts screen shows the banner with Allow; (existing behaviour still marks alert keys as sent, see section 17).
- `SecurityException` (permission revoked mid-post): swallowed.
- No budgets: `checkBudgets` returns immediately.
- Alert percent outside 80/90/95 (value stored elsewhere): the segmented control has no selection; checks use the stored value.
- A budget with limit 0 would alert immediately (`used*100 >= 0*level` is always true); the existing code does not guard it (Home and Analysis ignore limit 0; see section 17).
- Bill account unknown, card kind, or balance unknown: no low-balance alert.
- Debit card payee: the paying account is its linked bank account.
- A merged-away account id resolves to its target before the balance lookup.
- Duplicate triggers (ingest burst + daily worker): the mutex and stored keys prevent repeats.
- Card first seen with an unpaid bill 1 day before due gets the 2-day reminder only; a card first seen overdue (<= 7 days) gets one overdue reminder; later than 7 days gets none.
- Marking paid after the reminder hides it; if the bill amount later reappears as billed for a new due date a new reminder cycle starts (state is per due date).
- Snooze applies for the rest of the day only (`now < snoozedUntil` with `snoozedUntil = today + 1`).
- Category button tapped after the transaction was deleted: do nothing.
- Notification id collisions for hash-based ids are possible but rare (see section 17).
- Time zone: card-due days use the device zone (`Periods.zone`); balance notices use IST.
- Gap alerts older than 14 days are not announced (they stay on the account screen).

## 15. Test Cases (unit / widget / integration + sample fixtures)

Unit:

1. TC-21-01 (FR-21-09): `nextDueStage` table: days 10 -> null, 5 -> days5, 3 -> days5, 2 -> days2, 1 -> days2, 0 -> dueDay, -1 -> overdue, -7 -> overdue, -8 -> null; already sent stage -> null; paid -> null; snoozed until tomorrow -> null today and allowed tomorrow.
2. TC-21-02 (FR-21-11): `markSent(days2)` also records days5; a stage sent for one due date does not block the next due date; rows older than 120 days pruned.
3. TC-21-03 (FR-21-05, FR-21-27): budget algorithm worked example: 9,000 -> 90% `logOnly` (no post, log entry `log:budgetWarning`); 10,200 -> used-up post (`sent:budget`); repeat -> none; percent 80 and used 8,000 -> 80% alert; month change creates new keys.
4. TC-21-04 (FR-21-06): bill alert fires only for days 0..3, balance < amount, kind ACCOUNT, known balance; resolves merged and debit-card links; key stored; text variants for days 0, 1, 2.
5. TC-21-05 (FR-21-07): renewal alert for yearly policies within 0..7 days; monthly policies skipped.
6. TC-21-06 (FR-21-08): gaps: only `toTime` within 14 days, max 3, once each, four text variants, nothing when `transaction_notifications` off.
7. TC-21-07 (FR-21-03): guesses example gives [Shopping, Transport] then "More…"; merchant-learned category goes first; credit defaults [Refund, Income] for current Salary.
8. TC-21-08 (FR-21-02): new-transaction title/text/id for DEBIT ₹250 Swiggy HDFC ••1234 ("Spent ₹250 at Swiggy" / "HDFC Bank ••1234 · Food & Dining", one line), CREDIT with currency USD, transfer skipped, MERGED outcome skipped.
9. TC-21-09 (FR-21-14): alerted key store caps at 300 newest and survives restart.
10. TC-21-10 (FR-21-04, FR-21-27): balance updated is `logOnly` (single and multi-account texts kept for the log), nothing posted.

Widget:

11. TC-21-11 (FR-21-17, FR-21-18): Alerts screen shows banner only when notifications are disabled, switches and segmented control persist, defaults true/90/true, resume re-check.

Integration:

12. TC-21-12 (FR-21-13, FR-21-19): run the worker twice in a row with fixture data: each alert posts once; one check throwing does not stop the others.
13. TC-21-13 (FR-21-10): simulate action "Mark paid": state stored, notification cancelled, next check sends nothing; "Remind tomorrow": nothing today, reminder tomorrow.
14. TC-21-14 (FR-21-15): each alert's tap payload opens the correct route.
15. TC-21-15 (FR-21-21): `AlertRules.weeklySummary`: week start for Monday, Friday and Sunday; text for less, more, same and no previous week; off by default; once per week; nothing when no spend; month-spanning label. Engine posts once with the totals and top category and not when the toggle is off (`weekly_summary_test.dart`); the Alerts screen switch persists (`alerts_forex_screens_test.dart`).
16. TC-21-16 (FR-21-26): Change category sheet lists the spend-side categories, checks the current one; tapping saves and closes; `more` handler returns false and posts nothing.
17. TC-21-17 (FR-21-27, FR-21-28): informational events post nothing and write one `ALERTS` log entry (also with OS notifications blocked); action notifications (new transaction, card bill, budget used up) are one-line, keep their buttons and log `sent:<kind>`; category button posts nothing, cancels the pending notification and logs `log:categorySaved`; Alerts screen shows the action-only copy (`alerts_engine_test.dart`, `alert_actions_test.dart`, `alert_rules_test.dart`, `alerts_forex_screens_test.dart`, `activity_log/alert_entries_test.dart`).

Fixture messages (masked): `HDFC Bank: Rs 250.00 debited from a/c XX1234 on 17-10-26 to VPA swiggy@icici (UPI Ref 6xxxxxxxx1)` (new-tx alert); card bill SMS `Your HDFC Bank Credit Card XX4321 statement: Total Due Rs 12,450.00, Min Due Rs 620.00, Due Date 25-Oct-26` (card reminder).

## 16. Acceptance Criteria

1. AC-21-01: Channels, ids, importance, actions and texts match section 2.1 exactly. (FR-21-01, FR-21-02, FR-21-12; TC-21-08)
2. AC-21-02: A newly inserted spend produces one one-line notification with 2 category guesses and More…; tapping one saves the category and removes the notification (no confirmation post). (FR-21-02, FR-21-03; TC-21-07, TC-21-08)
3. AC-21-03: Budget used-up notifies once per month; the user-percent level is only logged. (FR-21-05, FR-21-14, FR-21-18; TC-21-03, TC-21-09)
4. AC-21-04: Low-balance and renewal alerts fire in the stated windows once. (FR-21-06, FR-21-07; TC-21-04, TC-21-05)
5. AC-21-05: Card reminders follow the staging table, honour Mark paid and snooze, and are cancelled when no longer billed. (FR-21-09, FR-21-10, FR-21-11; TC-21-01, TC-21-02, TC-21-13)
6. AC-21-06: Untracked-change notifications respect their cap and the transaction-alerts setting; balance updates never notify. (FR-21-04, FR-21-08; TC-21-06, TC-21-10)
7. AC-21-07: The daily worker runs all checks, isolates failures, and does not double-send. (FR-21-13, FR-21-19; TC-21-12)
8. AC-21-08: The Alerts screen reflects the OS notification state and persists the three settings. (FR-21-17, FR-21-18; TC-21-11)
9. AC-21-09: Every alert deep-links to the right screen. (FR-21-15; TC-21-14)
10. AC-21-10: The weekly summary is opt-in and arrives once per week with the total, the change on the week before and the top category. (FR-21-21; TC-21-15)

## 17. Open Questions

1. Lost alerts: `AlertsChecker.notify` returns silently when notifications are disabled, but the callers still call `settings.addAlerted(key)` afterwards, so an alert suppressed by the OS setting is marked as sent and never shown even after the user turns notifications on. Keep, or only mark after a successful post?
2. Default budget percent: setting default 90 vs `BudgetSummary.alertPercent` fallback 80 in Analysis; UI offers 80/90/95 (analysis Open Question 2). Confirm 90 canonical.
3. The "Transaction alerts" switch (subtitle "Each new spend, with quick category buttons") also gates balance-updated and untracked-change notifications; should the copy say so or should they get their own switches?
4. Notification ids for budget, bill, renewal and gap alerts are `key.hashCode()`; collisions are possible and `hashCode` of strings is stable across Dart runs only if a deterministic hash is used. Use a stable int hash in Dart.
5. The new-transaction notification is wired for live SMS and payment-app notifications; email-sourced and statement-sourced inserts were not seen calling it. Intended?
6. Renewal text says "renews in {days} days" even for 1 day ("in 1 days").
7. Card reminder snooze is exactly "until tomorrow"; no longer snooze options exist. Intended?
8. Hide-amounts and lock screen: alerts show real amounts regardless of `hide_amounts`. Should Flutter use private lock-screen visibility with a redacted public version?
9. `AlertsWorker` is periodic 1 day with no flex or time-of-day anchor (the nightly SMS sync is anchored at 02:30, [02_sms_ingestion.md](02_sms_ingestion.md)); confirm the desired time for reminders (morning is better for "due today").
10. Quiet hours and "max 3 per hour" are in the v2 spec only; not part of this file until scheduled.
11. `Info`/explanation text for alerts is not wired in the Alerts screen; none needed?
12. `checkBudgets` has no guard for `monthlyLimitMinor <= 0` (always alerts) while Home/Analysis ignore such budgets; confirm the budget dialog can never save 0.
13. The `BalanceReconciler.due` rule is documented here as "once per account per IST day" from the call sites; its exact predicate was not read.

## 18. Implementation Notes

Phase 4 domain logic (no OS code). Code in `lib/features/alerts_reminders/domain/`: `alert_models.dart`, `alert_text.dart`, `alert_rules.dart`. Decisions are plain `AlertDecision` values; posting, the 300-key alerted store, the lock and cancel calls are the callers' jobs. Card reminder staging reuses `CardReminderPlan` from `credit_cards/domain`; budget levels reuse `BudgetMath.pendingAlert` from `expense_tracking/domain`.

FR status: done in domain: FR-21-02 and 03 (`newTransactionAlert`, `alternativeCategories`, `categorySavedAlert`), 04 (`balanceUpdatedAlert`; once per IST day per account is the caller's filter), 05 (`budgetAlerts`), 06 (`lowBalanceBillAlerts`), 07 (`renewalAlerts`), 08 (`gapAlerts`), 09 and 10 (`cardBillAlerts`, actions "Mark paid" / "Remind tomorrow"), 12 (`statementLockedAlert`), 15 (links), 18 (`AlertSettings` defaults), 20 (`AlertText.money`). Pending: FR-21-01, 11 (state store), 13, 14 (persisted keys), 16, 17, 19, and the Alerts screen.

Public API:
- `AlertRules.budgetAlerts({budgets, spentByCategory, year, month, settings, alerted}) -> List<AlertDecision>`; `lowBalanceBillAlerts({List<BillDueInput> bills, today, alerted})`; `renewalAlerts({List<RenewalInput> policies, today, alerted})`; `gapAlerts({List<GapInput> gaps, nowMs, settings, alerted})` (<= 3, <= 14 days); `cardBillAlerts({List<CardBillInput> cards, todayEpochDay, settings})` (includes cancel decisions); `newTransactionAlert({...}) -> AlertDecision?`; `categorySavedAlert`; `alternativeCategories({current, isCredit, usedMostFirst}) -> List<Category>`; `balanceUpdatedAlert({gaps, settings}) -> AlertDecision?`; `statementLockedAlert({statementId, bank})`.
- `AlertDecision{kind, key, channel, notificationId, title, body, link, actions, stage, timeoutMs, cancel}` plus `AlertDecision.cancel(...)`; `AlertChannel{id}`, `AlertKind`, `AlertAction{id,label,payload}`, `AlertSettings{transactionNotifications=true, budgetAlertPercent=90, cardDueReminders=true}`; input values `BillDueInput`, `RenewalInput`, `GapInput`, `CardBillInput`, `BalanceGapInput`; `AlertText.money/monthYear/stableId`.

Decisions: dedupe keys are to be stored only after a successful post (Open Question 1 closed: no lost alerts); notification ids for keyed alerts use `AlertText.stableId` (FNV-1a, Open Question 4 closed); budgets with a limit <= 0 never alert (Open Question 12 closed); renewal title says "in 1 day" (Open Question 6 closed); default percent 90 (Open Question 2 closed, memory 10). The bill alert resolves the paying account outside (merge map, then a debit card's linked account) and passes label, last4, balance and an `accountIsBank` flag. "Unusual spend" is not in memory 21 or the Kotlin app (only a v2 idea), so no rule was added; the nearest existing signal is the category-drift insight in [Analytics](18_analytics.md).

Tests: `test/features/alerts_reminders/alert_rules_test.dart` (budget boundary values: 90% exactly vs one paisa under, 100, over, already alerted, percents 80/95/100, zero limit, new month; bills 0..3-day window and balance equal to amount; renewals 0..7; gaps 14-day boundary, cap 3, once each; card stage table days 10..-8, snooze ends today, paid cancels; new-transaction text, buttons, gating; balance and statement texts; money grouping).

Phase 4 posting and settings (wave 2). `AlertsEngine` (`domain/alerts_engine.dart`) gathers budgets + month spend, user recurring bills (paying account balance, merge resolved) and yearly insurance items, runs `AlertRules`, posts through the `AlertPoster` port and stores a key only after a successful post; runs are serialised and each check is isolated. Triggers: app start/resume (`lib/app/alerts_lifecycle.dart`), after SMS drain/start in `pipelineSync`, nightly `smsNightlyTask` and a registered `alerts.check` task. Native channel `com.hisaab/alerts` (`android/.../com/hisaab/alerts/AlertsBridge.kt`, UNVERIFIED, not compiled or run): `post{id, channelId in budget|bills|cards|info, title, body, route?}` -> bool (false when POST_NOTIFICATIONS denied or notifications blocked), `cancel{id}`, `areEnabled`, `takeLaunchRoute` (route extra `hisaab_route` stored by MainActivity from the launch intent / onNewIntent; read on start/resume, unknown routes fall back to /home). Channels are created on demand; also attached in the headless engine. Settings screen `/settings/alerts` (More tile `AlertsTile`): off banner with how-to and Allow, transaction alerts, card reminders, budget 80/90/95. Tests: `test/features/alerts_reminders/alerts_engine_test.dart`, `alerts_forex_screens_test.dart`.

FR status additions: done FR-21-05, 06, 07 (posted), 14, 16, 17 (no resume re-check of the banner beyond lifecycle), 18, 19; FR-21-15 partly (links map to routes, `/budgets` and `/bills` exist only if those screens are routed). Pending: FR-21-01 channel ids/names (native uses budget/bills/cards/info instead of memory ids), 02, 03, 04, 08, 09, 10, 11, 12, 13 (daily scheduling of `alerts.check` not enqueued natively; piggybacks the nightly sms task), action buttons.

- 2026-10-26: weekly summary built. `AlertRules.lastWeekStart/weeklyKey/weeklySummary/weekSpend` (pure), `WeekSpend` and `weeklySummaryKey` in `alert_models.dart`, `AlertSettings.weeklySummary`, `AlertSettingsRepository.setWeeklySummary`, `AlertsEngine._weeklyDecisions` (optional `txs` repository; the engine runs it in the same isolated check list), kind `weeklySummary` on the `budgets_bills` Dart channel and native id `info`. No new scheduler: it rides the existing resume and nightly runs. Included in the encrypted backup settings subset ([24_backup_export.md](24_backup_export.md)).

- 2026-10-27: Alerts parity. Domain: `AlertsEngine` gains `_cardDecisions` and `_newTxDecisions` (optional `cards` and `cardState` inputs); `AlertActionHandler` and `alertActionRoute(AlertAction)` added; `AlertActionScreen` at `/alert-action`. Kotlin contract: `AlertsBridge.post` now also takes `actions` (list of `{label, route}`, at most 3, each an `addAction` PendingIntent that launches the main activity with extra `hisaab_route`) and `timeoutMs` (`setTimeoutAfter`, SDK 26+); no receiver and no headless call, so a button tap briefly opens the app. Not compiled here; CI compiles it. Deferred: untracked-change alert wiring (needs the gaps function), statement notices, balance-updated notice.

- 2026-10-31: Action-only notifications. `AlertDecision.logOnly` and `logCode`; `AlertsEngine` takes an optional `ActivityLogger` (`activity`) and writes one `ALERTS` entry per kind per run, and runs informational decisions even when the OS blocks notifications; `AlertActionHandler` cancels the pending notification instead of posting "Saved as" and logs `categorySaved` (`categorySavedAlert` removed); `AlertStatementLockedNotifier` logs `statementLocked`. Texts shortened in `AlertRules`. Kotlin untouched (title/body/actions contract unchanged).

## 19. Change Log (date | change | reason)

| Date | Change | Reason |
|---|---|---|
| 2026-11-06 | Statement-locked notification body carries the mail subject with amounts removed | Owner request I-10: say what kind of statement needs a password |
| 2026-10-17 | Created from hisaab_apk 2.9.8 analysis | Initial |
| 2026-10-19 | Restructured to the 19-section standard (Description, What This Feature Will Do, Implementation Notes added); Last Updated bumped | Audit Gate (Prompt 2, Part A) |
| 2026-10-21 | Phase 4 data layer landed | Phase 4 |
| 2026-10-21 | Phase 4 domain logic landed | Phase 4 |
| 2026-10-21 | Phase 4 alerts posting + forex UI landed | Phase 4 |
| 2026-10-26 | Weekly summary notification (FR-21-21, TC-21-15) | Fold adoption |
| 2026-10-27 | 'Update available' notification and switch (default on), once per version, deep link to the updates screen; spec in [31](31_news_support_updates.md) FR-31-28..38 | Update feature |
| 2026-10-27 | Audit: rules and weekly summary confirmed done; card reminders, budget and low-balance posting, action buttons and untracked alerts confirmed not wired | Kotlin parity audit |
| 2026-10-27 | Alerts parity | Kotlin parity |
| 2026-10-31 | Notification category quick-pick with More…: 2 guesses (merchant first) + More… opening the Change category sheet; text "Spent ₹X at …" | Notification category quick-pick with More… |
| 2026-10-31 | Notifications reduced to actionable ones (new tx, card bill, statement password, low balance, renewal, untracked, budget used up); balance updated, category saved and budget-percent warning go to the Activity log; one-line texts; FR-21-27, FR-21-28, TC-21-17 | Action-only notifications, rest in the Activity log |
| 2026-11-06 | FR-21-29 daily summary notification | PennyWise comparison, W4 |
| 2026-11-06 | FR-21-30 bill reminders with Mark paid / Skip | PennyWise comparison, W5 |
| 2026-11-09 | FR-21-31 price-change alert | PennyWise comparison, W10 |
| 2026-11-09 | FR-21-32 no alert for paid bills | Owner-reported issue |
| 2026-11-12 | FR-21-33..35 PennyWise-style new-transaction notification, no bar notification for mail or statements, unread-only | Owner request |
| 2026-12-23 | FR-21-36 notification actions no longer run from links or other apps (`alert_action_trust_test.dart`) | Security audit |
| 2026-12-25 | FR-21-37, FR-21-38 spending warnings (`spending_warnings_test.dart`) | Improvement plan |
| 2026-12-25 | FR-21-39 notification layout and status bar icon | Owner request |
