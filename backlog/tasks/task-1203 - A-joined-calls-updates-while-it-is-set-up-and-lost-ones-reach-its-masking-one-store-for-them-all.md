---
id: TASK-1203
title: >-
  A joined call's updates while it is set up, and lost ones, reach its masking:
  one store for them all
status: To Do
assignee:
  - '@coverage-agent'
created_date: '2026-12-26T08:11:00Z'
labels:
  - desktop
  - calling
  - privacy
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Found while fixing the pre-join's masking on #803 (TASK-0901, Codex): the joined call lacks two steps the pre-join now takes. (1) A capability update tagged for a call that comes before the call is stored in the slot is lost: the early store (keep_early_roster, replay_early_rosters) keeps rosterUpdates only, so a meeting that says it hides names in such an update isn't masked until the next word. TASK-1200 adds a second such store (early_consent) for the same reason; there should be one. (2) A lagged event hub (RecvError::Lagged) or lost pushes (MessageLoss) don't read the call's roster and masking anew, so a missed demotion or capability change stays missed.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Every update tagged for a call being set up (between its answer and the slot) is kept in one store, in order, bounded, and replayed through the normal call-event handler once the call is stored; the separate rosterUpdate and consent stores are gone
- [ ] #2 A capability update that arrives before the joined call is stored masks the meeting as a live one would (test, and a drill that drops the store turns it red)
- [ ] #3 After Lagged or MessageLoss during a call, its roster and participant list are read anew and its masking is recomputed; a masking not yet known takes the strict side (tests for both, each with a drill)
- [ ] #4 Agreed with @calls-agent before building (their consent store moves into the one store)
<!-- AC:END -->
