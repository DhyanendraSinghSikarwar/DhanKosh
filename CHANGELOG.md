# Changelog

User-visible changes, newest first. Each pull request adds one line under `Unreleased`. Format: Added / Changed / Fixed.

## [Unreleased]

## [0.0.24] - 2026-12-27

### Fixed
- Some real payments with offer text were treated as adverts.
- Update status and Retry were lost on returning to the app.
- Frozen flakes around the bottom bar with animated backgrounds.
- Notes explain why category and Transactions totals differ from Total spent.

## [0.0.23] - 2026-12-25

### Fixed
- Lag with animated backgrounds.
- "Animate background" could not be tapped while Reduce motion was on.
- "Balance does not match" is no longer asked for days an imported statement covers.

## [0.0.22] - 2026-12-25

### Added
- Rupee rain and Dollar rain backgrounds.

### Fixed
- Backgrounds stayed still on phones with animations turned off.

## [0.0.21] - 2026-12-25

### Added
- Adverts and offers no longer show up as payments to check.
- A new version is offered as soon as you open the app.
- "Animate background" switch: stop snowfall, rain and the other effects, keeping the picture.

### Fixed
- Simple mode did not switch on.
- Messages the app now understands leave the Unrecognised list and are booked.

## [0.0.20] - 2026-12-25

### Added
- Simple mode (Customise): three tabs and a shorter More screen.
- Monthly review can be shown for Personal or Business; Business shows money in, money out and profit.

## [0.0.19] - 2026-12-25

### Added
- Cash spend from the Home menu: amount, one tap, saved.

### Changed
- Notifications are laid out in short, clear lines and use a proper status bar icon.

## [0.0.18] - 2026-12-25

### Fixed
- NPS messages from Protean, KFintech and CAMS were skipped; they are now read.
- Premium, Jio and Policybazaar receipts and fund-house SIP messages are now read, without double counting the bank's own alert.

### Added
- Search understands sentences such as "food last month over 500".
- Home shows when a balance does not match the bank; each account shows what the bank last said.

## [0.0.17] - 2026-12-25

### Added
- Credit cards shows totals for all cards; Bills shows each card's next statement date with the unbilled amount.

### Fixed
- Card bills paid from your bank account now reduce the billed amount.
- A spend on another card no longer counts as paying a bill.
- Bills marked paid are no longer counted as debt, and unbilled spends are.
- Transactions marked Left out no longer count in category, merchant and analysis views.

### Added
- Refunds to check: the app finds the spend behind a refund and, after you confirm, leaves both out of all totals.
- Spending warnings: a notification for a possible double charge or unusually high category spending (switch in Alerts).

## [0.0.16] - 2026-12-24

### Added
- More > Monthly review: totals, top categories, biggest payments and bank fees for any month.
- Customise > Background: Snowfall, Rain, Starlight, Fireflies, Bubbles or Petals behind every screen.

### Fixed
- The month forecast on Analysis is no longer lower than what you already spent.
- Net worth chart shows round axis labels.
- Month totals use India time everywhere, also when travelling.

## [0.0.15] - 2026-12-24

### Added
- More > IPO and insurance: IPO applications (blocked, released, allotted) and insurance policies (cover, premium, due date), read from SMS and email.
- Unrecognised messages can be copied with private details masked.

### Changed
- Files mailed by senders you have not listed are no longer imported automatically.
- Widgets hide amounts while app lock is on.

### Fixed
- Links and other apps can no longer change your payments.
- Email sync no longer skips mail in large mailboxes.
- Payment notifications are kept until saved.
- Merging and statement import keep your tags, splits and groups.
- Queued messages are stored encrypted, and notifications are private on the lock screen.

## [0.0.14] - 2026-12-14

### Added
- Every card shows its bank's logo and network; tapping it gives a soft tint (none with pure black).
- Many more outlets and platforms get a coloured brand badge on rows (Reliance Trends, Pantaloons, Zudio, Tanishq, Theobroma, Delhivery and more).
- Customise: choose coloured or simple category icons.

### Changed
- Language files are now JSON and the whole app, including category names, switches language completely. Hindi, Bengali, Gujarati, Kannada, Marathi, Tamil and Telugu are fully translated.

## [0.0.13] - 2026-12-14

### Added
- NPS, APY, Sukanya Samriddhi and EPF contributions read from SMS are listed month by month with a total in the holding. A total you type in is kept, and later messages are added on top.
- Shake to hide (Security & privacy): shake the phone to hide or show amounts. Off by default.
- Backups now also carry merchant names you set, payees not counted, low-balance alerts and which way transfers moved.

## [0.0.12] - 2026-12-06

### Added
- More > Payees not counted: add family or your own other-bank account (your own name is always there); money sent to them and back is a transfer, not spend or income. A transaction's "This payee" row switches it on or off.
- Transaction rows show the payee's brand logo, and the amount takes the brand colour (Flipkart yellow, Swiggy orange, PhonePe purple and so on).

### Fixed
- The bell screen is now called Notifications, and each problem in it opens the screen that fixes it.

## [0.0.11] - 2026-11-20

### Fixed
- A statement now replaces the text and mail entries of its account and period that it did not match, and later ones inside that period are not added again; matched ones keep the extra details.
- Every credit card on Home shows the Left, Unbilled and Billed bar, laid out in three clean columns; cards without a limit show billed against unbilled.
- The bell Inbox shows only what needs attention and what went wrong; read counts and last refresh times stay in the Activity log.

## [0.0.10] - 2026-11-15

### Added
- Four more home-screen widgets: Balance, Budget left (with a progress bar), Upcoming bills and a one-tap Add transaction.
- Automatic backup (Backup & Export): one encrypted file per month plus a base file, updated after each sync and nightly. Always saved on the phone; also to Google Drive only if you allow it and pick the account and folder.
- New SMS payments notify like PennyWise: "Spent ₹X at Shop — What was this for?" with the category, Not an expense and More. Mail and statements no longer notify; unread ones fade after a day and opening the app clears the rest.

### Fixed
- An outgoing NEFT told as "credited to beneficiary NAME, A/c XX…" is a payment to NAME, and the friend's account is no longer shown as yours.
- An incoming NEFT told by a bank SMS and by a statement is one transaction; a statement filed under the wrong account is corrected by the SMS.
- "Came in with no message" changes no longer appear from statement rows; transfers between your accounts now move both balances.

## [0.0.9] - 2026-11-10

### Added
- Statements: a Review import screen lists each row (new, matches existing, possible duplicate, already imported) before anything is saved; untick rows you do not want.
- Accounts: money moved to or from another of your own accounts is an internal transfer (not spend or income); another person's account is never listed.
- Balance-only bank messages ("available balance is ...") now update the balance of an account you already have.
- Statement rows carry their UPI/IMPS/NEFT reference, so a statement and an SMS or email of the same payment are stored once, in either order.
- Home credit cards: each card has one bar — green for the limit left, orange for unbilled spends, red for the billed amount.

### Fixed
- Accounts are no longer created from a phone number's last digits or an unknown bank name; wrong ones are removed when you open Accounts.
- A credit card is listed (Home, Cards) from its first spend message even when no limit is stated, so SBI Card spends show their card.
- An income told twice, as an SMS and an email, is now held for you to merge instead of being counted twice.
- A payment-app notification "Paid X to Shop using SBI Credit Card ending 1234" is a spend on that card, not a card bill; masked numbers like "••4321" and balances or limits in notifications are read.


## [0.0.8] - 2026-11-09

### Added
- More > Groups: bundle transactions (a trip, an event) and see what the group cost; add a transaction to groups from its detail.
- More > People and splits: share a payment equally or by amount (Split with people on the transaction detail), and track who owes you or whom you owe until it is paid back.
- Split into categories (transaction detail): one payment counted in several categories in category lists and budgets.
- Receipts: attach a photo to a transaction (camera or gallery) from its detail screen, view it full screen, replace or remove it.
- Regular payments can add themselves: switch on Add automatically for a bill or income you entered (rent, salary) and it is booked on its due day even if no message arrives.
- Budget month start day (Customise): if you are paid on the 25th, choose 25 and the month on Home, Transactions and Budgets runs 25th to 24th.
- Price-change alert: when a repeating payment such as a subscription is charged a different amount, you get a notification with the old and new price.
- Quick add: long-press the DhanKosh icon for Add transaction, or open a link like hisaab://app/transactions/add?amount=450&merchant=chai to start a pre-filled entry.
- Tags: label a transaction (#trip, #work), see the tags in the list, and find them from the search box.
- Safe to spend (Home, off until you turn it on in Customise): what you can spend each day this month after your bills, within your budgets.
- Date format (Customise): choose 7 Nov 2026, dd/mm/yyyy, mm/dd/yyyy or yyyy-mm-dd. It applies to the main screens now; the rest follow later.
- Bill reminders (Alerts, on by default): the day before a bill or EMI you added is due, a notification with Mark paid and Skip this time.
- Daily summary (Alerts, off by default): at about 9 pm, today's spend and how many payments still need a category.
- Low-balance alert per account (account menu): set a level and get one notification a day while the balance stays below it.
- Rename a payee (transaction detail, Shown as): the new name appears on every transaction of that payee.
- Leave a transaction out of totals (transaction detail, Totals): it stays in the list and keeps the account balance right, but no spend, budget or report counts it.
- A message from a sender you taught DhanKosh now raises a "Spent ₹X at Y?" notification with Add and Not a payment.
- Language: all eight languages now ship inside the app as one text file each (no download); choosing one changes every screen at once, and a string without a translation yet shows in English.
- Ignore an account (account menu): its bank messages are dropped from then on and no account is created for it; the Accounts screen lists ignored accounts with Stop ignoring.
- Import a spreadsheet statement by matching its columns: a live sample, the layout remembered for the next file, and a balance check that compares the statement's closing balance with DhanKosh's.
- Statements asking for a password now show the subject line of the email they came from, and every emailed statement has a View email button that opens the mail.
- Unrecognised messages (More): payments no bank format matched wait for you with a "Looks like" line; add one in a tap and the app learns the sender. A watched payment app's notification that carries only an amount reaches it too, and "Find missed messages" looks through your inbox.
- Share text into DhanKosh (a UPI receipt, a forwarded bank message, or a note such as "450 swiggy") and Add transaction opens pre-filled.
- Watched apps screen (More, Payment-app notifications): switch any built-in app off, and add any other app that notifies your phone so its payments are tracked too.

### Fixed
- Back button: when the phone brings the app back onto an inner page (or you open a link, shortcut or notification), Back now goes to Home instead of closing the app, and Back from another tab goes to Home first.
- More names are read from messages: titles such as Mr, Mrs and M/S are dropped, "Merchant:", "Payee:" and "Beneficiary NAME" are read, "Dr. to X" and "Money Transfer" have a direction, and a UPI id is no longer glued to the reference before it.
- A clear payment-app notification is now added to Transactions at once instead of waiting in Unrecognised messages.
- Charts and donuts scale to the phone's screen, shrinking on small phones and never taking more than a third of the height.
- A bill or income you already paid is no longer shown or notified as coming up; its next due date shows instead.
- A statement no longer creates a made-up account from a payee bank or number in a transaction line (an Axis statement with "YES BANK" in a row was booked under HDFC Bank ••6810). If you already have such an account, delete it from its menu.
- More Indian senders are read and named: India Post Payments Bank (`IPBMSG`), Jio Payments Bank, Federal Bank's Fi and Scapia, Bandhan, Utkarsh, Kerala Bank, Greater Bank, OneCard, American Express, Jupiter, CRED SMS and others. Amex "a charge was made" and OneCard "fuel spend" alerts are now read, Greater Bank credits are no longer shown as debits, and a loan-recovery credit is no longer income.
- Duplicate detection is stricter and smarter: references that differ only by a prefix match, stated balances tell two same-amount payments apart, two apps reporting one payment merge, and a late email merges into its SMS.
- A payment that only produces an app notification (PhonePe and others) is now added right away, even with the app closed, instead of at the next time you open it.
- Two payments of the same amount on one day through payment apps are both recorded; the second used to be held back for review and left out of totals.
- Data sources shows whether the notification listener is connected and when it last read a payment notification.
- Payments that only produce an app notification and no bank SMS are now tracked for 12 more apps — slice, Jupiter, Fi Money, Airtel Thanks, MyJio, Bajaj Finserv, PayZapp, BHIM Baroda Pay, IDFC FIRST Bank, bob World, Canara ai1 and Fed Mobile — and for any other app you add yourself.

## [0.0.7] - 2026-10-31

### Changed
- Home no longer shows the Accounts card, the Goals card or the Income / Expenses / Saved row; the Book tag shows only for Business.

### Added
- Calendar in Transactions shows the month total, a small amount in each day and the selected day's total.

### Fixed
- Insights on Home and Analysis hide rupee figures when amounts are hidden.

## [0.0.6] - 2026-10-31

### Changed
- Every tab and page now follows the approved design: DhanKosh Mint dark theme by default, filled rounded cards, floating pill navigation bar, compact grouped lists in More, Home cards in the approved order, Transactions with a compact filter row and a filter sheet, Analysis and Portfolio with the approved charts and cards.
- Notifications keep only what needs action (new transaction with two category guesses and More…, card bill, statement password, low balance, insurance, budget used up); the rest is recorded in the Activity log.

### Added
- Change category sheet from the new-transaction notification (More…).

### Fixed
- Saved mobile number no longer loses its last two digits and gains 91 on reload; pasted +91 numbers keep all 10 digits.
- Test for the scan log no longer fails when a timestamp happens to contain the amount digits.

## [0.0.5] - 2026-10-31

### Changed
- New look across the tabs: coloured icons, mint accent, pill-style bottom bar.
- Book (Personal, Business, All books) is chosen once in More and applies to every tab; a small tag shows when it is not Personal.
- Home: eye to hide all numbers, refresh with a progress sheet for SMS and email, Upcoming with a month calendar, Credit cards card (replaces Net worth) with card detail and editable statement values, Spend by category with sub-category drill-down.
- Transactions: single dropdowns for source and view.
- Analysis: sub-tabs Spend, Trends, Cash flow, Forecast.
- Portfolio: news button, asset classes (Stocks, Mutual funds, NPS, EPFO, Sukanya Samriddhi, PPF, FD/RD, Gold) with allocation and class filter.
- More: options grouped into sections; Accounts lists all accounts, wallets and cards; heart for Support on Profile.

## [0.0.4] - 2026-10-27

### Changed
- Total expense is now on a cash basis: account spends plus credit-card bill payments, never card purchases (ADR-0011). Transactions, categories and budgets still list card purchases, tagged Card or Account, with All/Accounts/Cards filters.

### Added
- Book and period scope bars, untracked-payment gaps, split and compare, account merge and personalisation, per-account charts.
- Charts: category donut drill-down, stacked 12-month bars, forecast fan, Sankey, savings-rate series, compare bars, heatmap; Category detail screen.
- Home sections with edit mode and presets, greeting header, spent trend, upcoming, insights; Portfolio split, allocation and loans sections.
- Email: code verification, multiple mailboxes, history window, sender lists, Welcome email sign-in; profile photo crop; occupation and alternate names.
- Alert actions (paid, snooze, category), screenshot OCR add, loan merge and EMI bars, tax share as PNG/PDF, brand logos and category icons, reduce-motion and backdrop settings.

## [0.0.3] - 2026-10-26

### Added
- Feature catalogue (`docs/FEATURES.md`) covering every feature of the original DhanKosh v2.9.8 with build status, a charts catalogue and a prioritised parity backlog.

## [0.0.2] - 2026-10-26

### Added
- Encrypted full backup and restore (passphrase, AES-256-GCM), monthly/yearly and portfolio PDF reports, tax-year summary export.
- Security: auto-lock timeout, lock now, block screenshots, failed-attempt delay, erase all data.
- Share a PDF, CSV or XLSX statement from another app into DhanKosh.
- Home: net worth card, Needs attention block, Inbox bell with unread count, goals card, privacy badge.
- Insights: income by source, subscriptions, credit utilisation. Filters: source and amount range.
- SIP tracker, optional MF NAV refresh (AMFI file, off by default), investment transactions list, card cycle spend and statement history.
- Savings goals, virtual round-ups and salary split plan.
- Weekly summary notification (off by default).
- In-app update: Check for updates, release history, verified download and install, Home notice, update notification and What's new sheet.

## [0.0.1] - 2026-10-26

### Changed
- App name is DhanKosh with the original shield-and-rupee logo (launcher icon, welcome and about screens).

### Added
- Diagnostic log (More): on-device log of events and counts only, never messages or amounts; view, export as .txt, copy or clear.
- Capture: MF order mails, NPS contribution SMS, FD/RD/PPF and loan status messages are now recorded; capture coverage matrix and 77 end-to-end tests.
- Hardening: own-account transfer and card-bill pairing (no double counting), Calendar and By-merchant views, bulk actions, Rules screen, statement balances/limits/detail/email attachments, app lock no longer re-prompts around permission and file flows, Home SMS card.
- Phase 5: app lock, activity log, CSV backup/import, 22 themes and text size, language packs, home-screen widget, update check, support and about, signed-release workflow.
- Phase 5: home-screen spend widget, market news, Support (UPI hand-off), About and update check, signed release workflow.
- Phase 4: budgets, income and cash flow, bills calendar, loans, analytics, tax centre, alert notifications, manual forex rates.
- Phase 3: statement import (PDF/Excel/CSV, passwords), credit cards with due tracking, portfolio and net worth, profile; card-due and EPFO/NPS SMS recognised.
- Phase 2: payment-app notification ingestion, email ingestion over IMAP (app password), live SMS while the app is closed, nightly scan and email sync.
- Phase 1 core: bank-SMS parser (Kotlin parity, 940/940 corpus fields), encrypted ledger with dedup, accounts, categories, onboarding, Home, transactions, search, review, settings, sample data.
- Project structure: AGENTS.md, ADRs, research notes, CI (analyze, test, debug APK), memory and architecture checks.
