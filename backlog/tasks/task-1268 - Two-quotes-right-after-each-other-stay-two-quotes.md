---
id: TASK-1268
title: Two quotes right after each other stay two quotes
status: To Do
assignee:
  - '@compose-agent'
created_date: '2026-12-27T03:50:00Z'
updated_date: '2026-12-27T03:56:00Z'
labels:
  - compose
  - rich-text
dependencies: []
priority: low
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The compose box has one quote mark per block and one quote level, and its export, its look and a kept draft join neighbouring quoted blocks into one <blockquote>. So a message whose HTML has two quotes right after each other (another client's message, a paste) comes back from an edit or a draft as one quote, and a quote inside a quote as one level, its lines kept. The test list QUOTES_JOINED in desktop/src/rich_text.rs (comes with TASK-1255's PR, not on main yet) pins today's behaviour (what every way gives); this task changes it there.

Keeping them apart needs a quote-group mark on each block that Enter passes on to the new block, and an export, a look and draft blocks that split at a change of group: a change to the box's model for typed text and drafts too, not only for an edit's import.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Two quotes right after each other in a message stay two after an edit, a send and a kept draft, each over several rounds
- [ ] #2 Enter, the Quote button and undo inside either quote act on that quote only, as in Teams
- [ ] #3 QUOTES_JOINED's shapes give their own quotes back, with a red drill
<!-- AC:END -->
