---
id: TASK-1263
title: Read by N of M isn't asked for while your own read receipts are off, as Teams
status: To Do
assignee: []
created_date: '2026-12-27T03:41:00Z'
labels:
  - chat
dependencies:
  - TASK-1177
priority: low
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Found while TASK-1177 was built (2026-12-27), from the code. With your own read receipts switched off, a message's menu still shows "Read by N of M": msgactions::readers (src/api/msgactions.rs:630) asks for the others' read horizons without the rule Seen follows (reads_horizons, src/api/messages.rs:6689, TASK-0916). And a Seen in a chat's kept copy stays after the switch is turned off.
Teams 26334 (shared worker, resolver membersConsumptionHorizon) takes both from one place and decides before it asks: the policy isn't "None", the chat isn't your notes, a new chat, a preview or a channel, it has 2 to 20 members, and the policy says "Everyone" or your own switch isn't off. Otherwise it asks nothing and the menu shows "No receipt info available".
After TASK-1177 is on main, which adds the policy to the rule: readers follows the whole rule, and the open chat's Seen follows your own switch as it follows the policy there.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 With your own read receipts off, Read by asks no read horizons and shows what Teams shows; the same in a chat of more than 20 members and a chat with a bot
- [ ] #2 With the policy at Everyone, Read by works whatever your own switch says
- [ ] #3 Turning the switch off takes a Seen in the open chat and in a kept copy back without a reload
- [ ] #4 Tests for each, red without the fix
<!-- AC:END -->
