# ADR-002: Flutter UI with an Android-native SMS path

Status: Accepted
Date: 2026-09-30 · Deciders: the team

## Context

Only Android lets apps read the SMS inbox, so Flutter's iOS reach is unused.
Flutter was still chosen for UI speed. The plan was to try the
`another_telephony` plugin first and fall back to a Kotlin receiver.

## Decision (as built)

No SMS plugin. `MainActivity.kt` exposes two platform channels:

- `finsight/sms` (method channel): `hasPermission`, `requestPermission`,
  `readInbox(since, limit)` returning `{address, body, date}` for messages newer
  than `since`, oldest first, paged without splitting a millisecond.
- `finsight/sms_events` (event channel): fires when the inbox changes while the
  app is open (a `ContentObserver`).

Messages from phone numbers are dropped in Kotlin before Dart can read their
text. The app reads bank messages since its checkpoint on launch, resume, and
inbox changes. The ingestion pipeline deduplicates repeat scans.

Settings > Expense alerts enables an Android receiver for SMS broadcasts and
requests SMS and notification permissions where applicable. The receiver
checks supported bank headers and completed debit wording, including multipart
messages. It posts one generic notification for pending messages. Tapping it
opens FinSight to scan the inbox through the same parser and duplicate checks.
The receiver keeps no message text, transaction details, or account data.
Deleting app data turns the alerts off.

## Options considered

| Option | For | Against |
| --- | --- | --- |
| `another_telephony` | Ready-made, background receipt | Community fork, broad access, another thing to audit |
| `telephony` | Popular | Discontinued since 2022 |
| **Own Kotlin channel (chosen)** | Small, auditable, filters personal SMS natively | We maintain it |
| Native Kotlin app | Best SMS access | Rebuild the whole UI |

## Consequences

- Ledger rows are imported when FinSight is active. Background notifications
  tell the user when a supported expense is ready to review.
- Android restricts the SMS permissions at install time. Verify the install
  method and both permissions on the test phone.
