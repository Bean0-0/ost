---
id: TASK-1262
title: An urgent message its sender deleted stops reminding you
status: To Do
assignee: []
created_date: '2026-12-27T03:41:00Z'
labels:
  - notifications
  - chat
dependencies: []
priority: medium
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Found while TASK-1069 was built (2026-12-27), seen in a test. Each reminder round reads the message again to see whether its sender withdrew it (urgent_withdrawn, desktop/src/backend_chat.rs). For someone else's deleted message api::messages::read_message (src/api/messages.rs:2364) returns an error, "not a message Teams shows", not a view with deleted set. The round takes every error as "couldn't be asked", so the deletion is never seen and the reminders go on every 2 minutes, up to ten, for a message that is no longer in the chat. Only that answer means withdrawn: with no network, a refused token or a busy service the message may still be there, and the reminders go on as today.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 After its sender deletes an urgent message, the next round neither notifies nor asks again
- [ ] #2 No network, a 401 and a 5xx answer don't end the reminders
- [ ] #3 Tests for both, the first red without the fix
<!-- AC:END -->
