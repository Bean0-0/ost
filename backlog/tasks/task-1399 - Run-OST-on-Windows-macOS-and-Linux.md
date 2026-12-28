---
id: TASK-1399
title: Run OST on Windows, macOS and Linux
status: In Progress
assignee:
  - '@codex'
created_date: '2026-12-28T17:07:47Z'
updated_date: '2026-12-28T17:08:52Z'
field_updated_at:
  status: '2026-12-28T17:07:57.292Z'
  assignee: '2026-12-28T17:07:57.292Z'
  content: '2026-12-28T17:08:52.056Z'
labels: []
dependencies: []
workflow_history:
  - at: '2026-12-28T17:07:48Z'
    status: To Do
  - at: '2026-12-28T17:07:57Z'
    from: To Do
    status: In Progress
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Bring OST to all three desktop platforms while retaining the existing Linux client.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A standalone checkout builds a usable OST client on all three platforms
- [ ] #2 Platform build checks and instructions cover Windows, macOS and Linux
- [ ] #3 The existing Qt desktop and calling UI are used on every target
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Port the existing Qt desktop, including its calling UI, on Windows and macOS. Preserve the Linux desktop. Adapt native build, storage, desktop services and call media. Test available targets and add native CI and build instructions.
<!-- SECTION:PLAN:END -->
