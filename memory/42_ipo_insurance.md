# IPO & Insurance Tracker

| Field | Value |
|---|---|
| Feature ID | F-42 |
| Status | In Progress |
| Priority | P2 |
| Phase | 5 |
| Last Updated | 2026-12-24 |

## 1. Description
Follows IPO applications and insurance policies from the user's own SMS and email. No bank or insurer APIs.

## 2. What This Feature Will Do
- Reads IPO block, release, allotment and non-allotment messages.
- Reads insurer messages: insurer, policy number (last 4), cover, premium, due date.
- Shows both under More > IPO and insurance.

### 2.1 Inputs
Bank, insurer and registrar SMS and email.

### 2.2 Processing
1. Parse the message (pure, `parser_core`).
2. Merge into the stored application or policy.

### 2.3 Outputs
Two lists on the tracker screen.

### 2.4 Out of Scope
Policy PDFs, claims, IPO price or listing gain, reminders, ledger entries, backup.

## 3. Behaviour in Existing App
N/A - new feature.

## 4. User Stories
- US-42-01: As an investor I see whether my IPO amount is blocked, released or allotted.
- US-42-02: As a policy holder I see cover, premium and due date in one place.

## 5. Functional Requirements
- FR-42-01: Read IPO stages; ignore adverts and future-tense messages.
- FR-42-02: Read a policy only with a known insurer, a policy number and a premium, cover or date.
- FR-42-03: One application per company; a release without a company joins by amount; the stage never goes back.
- FR-42-04: One policy per insurer and last 4; newer messages win field by field.
- FR-42-05: Capture from SMS and email bodies; repeats change nothing.
- FR-42-06: Insurer and registrar mail domains are read; their attachments are not imported as statements.
- FR-42-07: Erasing data also erases both lists.

## 6. Non-Functional Requirements
On-device only; stored in the encrypted database.

## 7. UI / Screens & User Flow
More > IPO and insurance (`/tracker`). Each card can be removed. Amounts follow Hide amounts. GIF pending.

## 8. Data Models
`IpoApplication(company, stage, updatedAt, amountMinor?, shares?)`; `InsurancePolicy(insurer, policyLast4, kind, updatedAt, sumInsuredMinor?, premiumMinor?, dueEpochDay?)`.

## 9. Database Tables / Changes
No schema change: settings keys `ipo_applications`, `insurance_policies` (JSON).

## 10. Business Rules & Logic
Patterns in `parser_core/lib/src/rules/ipo_insurance.dart`. Sender lists in `parser_registry.dart`.

## 11. Platform / Native Requirements
N/A - uses existing SMS and email capture.

## 12. Dependencies
[02](02_sms_ingestion.md), [03](03_email_ingestion.md), [06](06_transaction_parsing_engine.md).

## 13. Folder Location
`lib/features/ipo_insurance/`; wiring `lib/app/di/tracker_providers.dart`.

## 14. Edge Cases & Error Handling
Unreadable stored JSON reads as empty. A removed entry returns if its message is scanned again.

## 15. Test Cases
`parser_core/test/ipo_insurance_test.dart`, `test/features/ipo_insurance/tracker_test.dart`.

## 16. Acceptance Criteria
- AC-42-01: Block, release and allotment messages give one allotted application.
- AC-42-02: Two messages of one policy give one policy with all fields.

## 17. Open Questions
Patterns and insurer sender ids are from made-up samples; verify against real masked messages.

## 18. Implementation Notes
Settings-table storage avoids a migration.

## 19. Change Log (date | change | reason)

| Date | Change | Reason |
|---|---|---|
| 2026-12-24 | Created: FR-42-01..07 | Owner request |
