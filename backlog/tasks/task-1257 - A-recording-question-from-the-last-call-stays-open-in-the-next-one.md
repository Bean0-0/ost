---
id: TASK-1257
title: A recording question from the last call stays open in the next one
status: To Do
assignee:
  - '@callbar-agent'
created_date: '2026-12-27T03:02:00Z'
labels:
  - bug
  - calling
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
When a call ends, or another call takes its place, OST's recording consent question ("Do you agree to the use of your audio and video?") and what waited on its answer stay open. Its Yes and No answer the call that is current when pressed, so a question left over from the last meeting, answered with Yes in the next one, agrees to a recording there that nobody asked about. Teams asks again in the call that needs it.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The question, the starter's question and what waited on them close when the call ends or another call takes its place, and closing sends no answer
- [ ] #2 A question left over from call A can't be answered for call B: no answer reaches the backend, whichever of the call's state and its thread changes first
- [ ] #3 A test fails without the change (red drill: the thread change not handled)
<!-- AC:END -->
