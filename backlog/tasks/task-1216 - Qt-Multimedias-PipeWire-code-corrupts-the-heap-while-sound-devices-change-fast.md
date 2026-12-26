---
id: TASK-1216
title: >-
  Qt Multimedia's PipeWire code corrupts the heap while sound devices change
  fast
status: To Do
assignee: []
created_date: '2026-12-26T13:04:00Z'
labels:
  - audio
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
On linuxlt (2026-12-26, run spin1202u, QT_AUDIO_BACKEND=pipewire, Qt 6.10.2, 3 loops loading and unloading null sinks through every start) 2 of 30 starts ended in "free(): chunks in smallbin corrupted" (r63, r69, exit 139), right after Qt's "spaVisitChoice: parse error" lines; r69's stack: QTimer::timeout into libQt6Multimedia. Qt's PipeWire backend is the one OST keeps (TASK-1202).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Whose bug it is: a small Qt program with QMediaDevices only, the same churn, under valgrind or ASan, on the Mac VMs' private PipeWire; the result in the notes
- [ ] #2 The churn rate it needs is measured; one device change every 30 s (what a person does) is tried on its own
- [ ] #3 Newer Qt than 6.10.2 checked for a change in that parser (the AppImage and the Flatpak carry their own Qt); nothing filed upstream before the coordinator has read it
<!-- AC:END -->
