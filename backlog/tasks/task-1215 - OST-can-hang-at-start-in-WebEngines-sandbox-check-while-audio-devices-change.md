---
id: TASK-1215
title: OST can hang at start in WebEngine's sandbox check while audio devices change
status: To Do
assignee: []
created_date: '2026-12-26T13:03:00Z'
updated_date: '2026-12-26T19:08:00Z'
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
- [x] #1 The hung start's child is read (ps --ppid, /proc/<child>/status, wchan, cmdline and a gdb stack): the cause is shown or the guess is disproved, in the notes
- [ ] #2 OST answers WebEngine's user-namespace check through glibc's fork, so no inherited malloc lock can hold the start; the sandbox in force is the same with and without it, shown by a test
- [ ] #3 N starts in a row with the same churn without a hang (N from the rate found), on the Mac VMs' private PipeWire
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-26, linuxlt, run spin1215 (Qt 6.10.2, Qt's Pulse backend, variant h: one OST while 3 loops load and unload a null sink and a remap source without a pause): 2 of 124 starts hung before the window (h rounds 25 and 124, files out-15/r47-h-a-* and out-15/r146-h-a-*). Both hung starts were read before they were ended; both look the same.

AC #1, the cause shown:
- The parent (out-15/r47-h-a-gdb.txt, r146-h-a-gdb.txt): main thread in wait4 (kernel do_wait) called from libQt6WebEngineCore, waiting for exactly one child.
- The child (out-15/r47-h-a-child2335989-gdb.txt, r146-h-a-child2569961-gdb.txt): one thread, still named ost-desktop, in futex_wait on <main_arena> (expected=2) <- __lll_lock_wait_private <- malloc(bytes=21) <- operator new <- libQt6WebEngineCore.
- The chain in Chromium's code: Credentials::CanCreateProcessInNewUserNS (sandbox/linux/services/credentials.cc) calls base::ForkWithFlags(CLONE_NEWUSER | SIGCHLD), which calls libc's clone() on a small stack and longjmps back (base/process/launch_posix.cc). clone() runs no fork handlers and does not reset malloc's locks. The child's first step is SetGidAndUidMaps -> NamespaceUtils::KernelSupportsDenySetgroups -> base::FilePath("/proc/self/setgroups"): 20 characters, so a std::string of 21 bytes, the malloc(21) in both stacks. If another thread held main_arena's lock at the clone, the child waits for it for good, and the main thread waits for the child.
- So the guess holds, with one correction: it is libc's clone() through ForkWithFlags, not a raw syscall.

What a user needs to hit it: another thread of OST allocating at the moment of that check, early in the start. Under the churn (Qt Multimedia's device list and OST's own audio and camera threads busy with every device change) it came 5 of 281 (spin1202u) and 2 of 124 (spin1215); 13,854 starts without device churn had none. For a person: audio devices changing in OST's first seconds, for example OST started at sign-in while the sound server is still bringing up devices, a headset connecting, or a dock plugged in. Then OST's window never shows and the process stays until it is killed.
<!-- SECTION:NOTES:END -->
