---
id: TASK-1213
title: 'Calendar: saving a new meeting again after a timeout doesn''t make a second one'
status: To Do
assignee:
  - '@calendar-agent'
created_date: '2026-12-26T12:49:00Z'
updated_date: '2026-12-26T21:17:00Z'
labels:
  - calendar
  - reliability
dependencies: []
priority: medium
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
When a new meeting's create times out or is cut off after it was sent, the meeting may exist. OST's create can't be repeated safely: the middle tier's create (api::calendar mt_event_with) sends a new random TransactionId on every call, so the form's second Save is a new request; a channel meeting's create and Graph's create into another of your calendars send none. TASK-1174 therefore keeps today's words ("The connection timed out") for that case rather than Teams' "We could not schedule this meeting. Please try again.".

Teams 26334 (bundle, precompiled shared worker): Teams sends a new clientOptimisticEventId with every Save and repeats it only in its own automatic retries (createEventWithRetries), so a second Save by hand after a timeout can make a second meeting there. OST keeps one id per form on purpose. The create/update mutation takes the service's ErrorDuplicateTransactionId as done (returns true) rather than as an error. ErrorDuplicateTransactionId is among Teams' expected calendar error codes.

A gateway's 502 or 504 and a connection cut after the request was sent belong here as well: there too OST can't know whether the meeting was made, so TASK-1174 keeps today's words for them. Once the same TransactionId goes with every try, those cases can be retried safely.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A new meeting's TransactionId is made once, when the form opens, and every Save of that form sends the same one on the middle tier's path (own and channel meetings), until the form has said the meeting may already exist: then the next Save gets a new one. (On purpose not as Teams, which makes a new id for every Save.)
- [ ] #2 The service's ErrorDuplicateTransactionId is taken as made. A work account's own meeting is read back and only what changed since the first Save is sent (an update, and a patch for categories, reminder and Private); then the form closes and the meeting is shown. Where it can't be read back or changed that way (a personal account, a channel meeting, not found, a failed read, the Teams meeting switch changed), the form stays open and says the meeting may already have been scheduled.
- [ ] #3 Graph's create into another of your calendars carries Graph's transactionId by the same rule
- [ ] #4 A create that timed out, was cut off after sending or got a gateway's 502 or 504 shows Teams' words, as a refusal does; a test sends the same form twice against a mock that answers the second with ErrorDuplicateTransactionId and finds one meeting.
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Description corrected (2026-12-26, the coordinator's wording) after reading Teams' createUpdateEvent: Teams makes a new clientOptimisticEventId on every Save. The old wording was: "Teams 26334 (bundle, precompiled shared worker): the create sends calendarEvent.clientOptimisticEventId as TransactionId (one per new event, the same on each try); createEventWithRetries repeats it, and the create/update mutation takes the service's ErrorDuplicateTransactionId as done (returns true) rather than as an error."

Title and criteria #1, #2 and #4 reworded (2026-12-26, the coordinator's wording): Teams makes a new id for every Save, so OST's per-form id is on purpose not as Teams; and a meeting made already is now compared with the form, changed where it differs, or the form stays open. Old title: "Calendar: a new meeting's create sends the same TransactionId on every try, as Teams', so a Save after a timeout can't make a second meeting". Old #1: "A new meeting's TransactionId is made once per new meeting (when the form opens) and sent again unchanged by every Save of that form, on the middle tier's path (own and channel meetings), as Teams' clientOptimisticEventId". Old #2: "The service's ErrorDuplicateTransactionId is taken as made: the form closes, and the meeting is read back and shown, as Teams". Old #4: "With the three above in place, a create that timed out, was cut off after sending or got a gateway's 502 or 504 shows Teams' words, as a refusal does; a test sends the same form twice against a mock that answers the second with ErrorDuplicateTransactionId".
<!-- SECTION:NOTES:END -->
