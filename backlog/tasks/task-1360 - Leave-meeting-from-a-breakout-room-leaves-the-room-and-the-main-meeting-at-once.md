---
id: TASK-1360
title: >-
  Leave meeting from a breakout room leaves the room and the main meeting at
  once
status: In Progress
assignee:
  - '@calls-agent'
created_date: '2026-12-27T23:46:00Z'
labels:
  - calls
  - meetings
dependencies: []
priority: medium
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
When an organizer joins a breakout room, OST keeps the main meeting on hold behind it. Leave meeting there leaves both. CallBackend::leave_room (desktop/src/backend_calling.rs) hung up the room's call first, waited for the answer, and only then hung up the main meeting's.

If the room's hang-up is slow to answer and OST is quit meanwhile, the main meeting's leave is never sent: you stay in the meeting for the others until the service notices. With TASK-1153 the exit waits for calls still being left, but at most three seconds, so a slow room can still cost it.

Found by compose while fixing the same pattern in TASK-1153's exit (#1170).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Leave meeting sends the main meeting's hang-up without waiting for the answer to the room's, and the window closes once both are answered
- [ ] #2 Leave room and Resume work as before: the room is left first, then the main meeting comes back
- [ ] #3 A test where the room's hang-up isn't answered, red when the two go one after the other
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. The two hang-ups in one function of call_handover_logic.rs, sent together.
2. leave_room calls it for Leave meeting; the way back to the main meeting keeps its order.
3. A test over the local test server, with a drill.
<!-- SECTION:PLAN:END -->
