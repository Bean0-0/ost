---
id: TASK-1399
title: Run OST on Windows, macOS and Linux
status: Done
assignee:
  - '@codex'
created_date: '2026-12-28T17:07:47Z'
updated_date: '2026-12-28T18:53:03Z'
field_updated_at:
  status: '2026-12-28T18:53:03.531Z'
  assignee: '2026-12-28T17:07:57.292Z'
  content: '2026-12-28T18:52:38.055Z'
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
  - at: '2026-12-28T18:52:38Z'
    checked: {ac: [1]}
  - at: '2026-12-28T18:53:03Z'
    from: In Progress
    status: Done
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Bring OST to all three desktop platforms while retaining the existing Linux client.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A standalone checkout builds a usable OST client on all three platforms
- [x] #2 Platform build checks and instructions cover Windows, macOS and Linux
- [x] #3 The existing Qt desktop and calling UI are used on every target
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Port the existing Qt desktop, including its calling UI, on Windows and macOS. Preserve the Linux desktop. Adapt native build, storage, desktop services and call media. Test available targets and add native CI and build instructions.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Built the existing Qt desktop and calling UI from a standalone checkout on Windows x64, macOS arm64 and Ubuntu. Windows deployment and the native M1 app both passed WebEngine and signed-out launch checks. On the M1, OST.app was ad hoc signed and passed 12 device-free checks. Intel macOS also built the bundle and ran the share picker checks. Verified synthetic audio, camera enumeration, explicit sharing and the Windows FFmpeg frame pipeline. See docs/platforms.md for limitations. No account sign-in, real device capture or live call was attempted.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Ported OST desktop and its call UI to Windows and macOS, retained the Linux backend, and added native packaging, CI and build instructions. Windows and Apple Silicon startup checks passed. Live calls and hardware remain unverified.
<!-- SECTION:FINAL_SUMMARY:END -->
