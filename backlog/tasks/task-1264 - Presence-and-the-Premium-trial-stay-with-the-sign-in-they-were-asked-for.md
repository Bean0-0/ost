---
id: TASK-1264
title: Presence and the Premium trial stay with the sign-in they were asked for
status: To Do
assignee: []
created_date: '2026-12-27T03:42:00Z'
labels:
  - accounts
dependencies:
  - TASK-1069
priority: low
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Found while TASK-1069 was built (2026-12-27), from reading: two loops of the kind it fixed for urgent reminders.
- start_presence (desktop/src/backend_chat.rs): the minute's poll applies its answer to whoever is signed in when it arrives, also when the account was switched while it was on its way. The priority and Notify when available lists read beside it (load_presence_lists) do the same.
- start_premium_trial (desktop/src/backend_qobject.rs:6176): after the trial is asked for it asks for its state for up to 90 seconds, then renews the licence and fills the Premium dialog, each time for whoever is signed in then.
auth::sign_in() (TASK-1069) tells whether it is still the same sign-in; the daily silent renewal doesn't change it.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A presence or list answer asked for before a sign-out or a switch isn't applied after it
- [ ] #2 After a sign-out or a switch the trial's loop asks nothing more, renews no licence and leaves the Premium dialog alone
- [ ] #3 The silent renewal of the same account's sign-in stops neither
- [ ] #4 Tests for each, red without the fix
<!-- AC:END -->
