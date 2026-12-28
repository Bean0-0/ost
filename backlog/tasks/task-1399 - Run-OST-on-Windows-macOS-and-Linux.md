---
id: TASK-1399
title: Run OST on Windows, macOS and Linux
status: In Progress
assignee:
  - '@codex'
created_date: '2026-12-28T17:07:47Z'
updated_date: '2026-12-28T17:30:06Z'
field_updated_at:
  status: '2026-12-28T17:07:57.292Z'
  assignee: '2026-12-28T17:07:57.292Z'
  content: '2026-12-28T17:30:06.835Z'
labels: []
dependencies: []
workflow_history:
  - at: '2026-12-28T17:07:48Z'
    status: To Do
  - at: '2026-12-28T17:07:57Z'
    from: To Do
    status: In Progress
  - at: '2026-12-28T17:30:06Z'
    checked: {ac: [2, 3]}
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Bring OST to all three desktop platforms while retaining the existing Linux client.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A standalone checkout builds a usable OST client on all three platforms
- [x] #2 Platform build checks and instructions cover Windows, macOS and Linux
- [x] #3 The existing Qt desktop and calling UI are used on every target
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Port the existing Qt desktop, including its calling UI, on Windows and macOS. Preserve the Linux desktop. Adapt native build, storage, desktop services and call media. Test available targets and add native CI and build instructions.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Retained the original desktop and call controls. Windows x64 built and loaded Microsoft sign-in, Chat, Calendar and Calls from the deployed folder. The local Qt WebEngine check and two camera selection tests passed. Linux CI built and ran --version. macOS native verification is pending.
<!-- SECTION:NOTES:END -->
