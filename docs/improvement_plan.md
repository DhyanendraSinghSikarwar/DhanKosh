# Improvement plan (from the 2026-12-23 audit)

The app stays free: no paid tier, ads or paid services. Nothing is released until the owner approves screenshots of the tabs.

## Phase A: fixes

| # | Fix | Status |
|---|---|---|
| 1 | Notification actions cannot be run by links or other apps | Done |
| 2 | Email sync no longer skips mail past 300 | Done |
| 3 | Statement mail from unknown senders is not imported unasked | Done |
| 4 | Statement import keeps rows that carry user data | Done |
| 5 | Notification queue cleared only after save | Done |
| 6 | Merge keeps tags, splits, groups, receipt | Done |
| 7 | Encrypt queued messages; widgets and lock screen respect app lock | Done |
| 8 | Release fails without the signing key | Done |
| 9 | Database WAL and busy timeout | Done |
| 10 | IST month boundaries everywhere; CSV formula escaping | Done |

## Phase B: features (all free, on-device)

Already in the app: Safe to spend (hidden by default, under Customise), price-change alerts.

| # | Feature | For |
|---|---|---|
| 2 | Balance check against bank SMS (extend untracked gaps) | everyone |
| 3 | Alerts for double charges and spending spikes (done); fees are in the monthly review | everyone |
| 4 | Monthly review with bank fees (done) | everyone |
| 5 | GPay, PhonePe, Paytm statement import | UPI-only users |
| 6 | Copy a masked unrecognised message (done) | users of unsupported banks |
| 7 | Plain-language search (done, English) | everyone |
| 8 | Simple mode (fewer tabs and terms) | first-time, older users |
| 9 | Cash wallet quick entry | cash users |
| 10 | Business / personal book summaries | freelancers, shop owners |

## Phase C: before release
- Run on a real phone (Kotlin code has never run on a device).
- Screenshots of every tab for approval.
