---
id: TASK-1215
title: OST can hang at start in WebEngine's sandbox check while audio devices change
status: To Do
assignee: []
created_date: '2026-12-26T13:03:00Z'
labels:
  - start
  - webengine
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
On linuxlt (2026-12-26, run spin1202u, Qt 6.10.2, Qt's Pulse backend, 3 loops loading and unloading null sinks through every start) 5 of 281 starts hung before the window: the main thread in wait4 inside libQt6WebEngineCore (r38, r61, r225, r264, r321; gdb stacks in out-u/r*-h-a-gdb.txt), sandbox_ipc_thr already up, OST's ost-hfp-pw and ost-cameras threads the busiest. 13,854 starts without device churn had none.

Guess (not proven): Chromium's Credentials::CanCreateProcessInNewUserNS makes a raw clone() whose child writes its uid/gid maps; a raw clone runs no fork handlers, so a malloc lock another thread held at that moment is never freed in the child, and main waits for that child for good.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The hung start's child is read (ps --ppid, /proc/<child>/status, wchan, cmdline and a gdb stack): the cause is shown or the guess is disproved, in the notes
- [ ] #2 If shown: OST starts no thread that allocates (ost-hfp-pw, ost-cameras) before WebEngine's processes are up, and the start time is measured before and after
- [ ] #3 N starts in a row with the same churn without a hang (N from the rate found), on the Mac VMs' private PipeWire
<!-- AC:END -->
