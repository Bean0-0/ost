---
id: TASK-1222
title: >-
  Privacy: the meeting-masks file, what stays after sign-out, in what form, and
  for how long
status: In Progress
assignee:
  - '@coverage-agent'
created_date: '2026-12-26T16:49:00Z'
updated_date: '2026-12-27T01:16:00Z'
labels:
  - privacy
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The kept meeting masks (desktop/src/backend_identity_mask.rs, state file meeting-masks, per profile, each account's under its identity, written with write_private) hold the real names of the people a meeting hides (Mask.hidden_names, and the real names given you while you were a presenter, which a joined call's masking and, in #803, not on main yet, a pre-join's learn). They are what keeps a masked meeting's chat masked after a restart: the chat's text comes from the server, so without them the names would be readable again.

Not settled (coordinator, 2026-12-26, for the joined call as much as the pre-join):
- meeting-masks isn't in PROFILE_STATE_STEMS (desktop/src/backend.rs), so after sign-out the real names of hidden people stay on the disk. Removing the file there would show them again at the next sign-in. What's right, and does the scrubbing need the names in clear text, or would a keyed hash per word sequence do?
- It has no end on main: nothing drops a meeting's masks by age or count. #803, not on main yet, adds only a bound per chat (KEPT_POSTS_PER_THREAD posts by post; the oldest are folded into the chat's own entry, never dropped); there is no bound on the number of chats, nor any age.
- PRIVACY.md's table of OST's files (~/.local/state/ost/) doesn't name meeting-masks.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A decision, written down: what happens to meeting-masks at sign-out, and whether the names are kept in clear text or as keyed hashes that still let the text be scrubbed (with the reason)
- [ ] #2 An end for what's kept (by age or count, or why none is needed), written in the task and the code
- [ ] #3 PRIVACY.md names meeting-masks with what it holds and when it goes
- [ ] #4 Tests for whatever is decided (sign-out, the end), each red-drilled
- [ ] #5 A mask lifted for a presenter's pre-join (in #803, not on main yet: State::lifted, memory only, at most PREJOIN_ASKED_KEPT = 64) survives a restart, or a demotion afterwards hides at least as much as before
- [ ] #6 One list of the files OST keeps per profile, in the engine crate, used by both sign-outs (the desktop's and teams-cli logout); a test fails when a file is written per profile and is neither on it nor on a named list of exceptions
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. The list in the engine crate (src/profile_state.rs): outbox, drafts, chat-requests, account, scheduled-cancels, meeting-masks; user-actions (TASK-1179) and held (TASK-1083 part 2) join it as they land.
2. The desktop's sign-out and teams-cli logout both use it; the desktop's forgets the meetings' masking first and doesn't take the signed-out account again.
3. A test that finds every per-profile file name the code builds and fails for one on neither the list nor the named exceptions; red-drilled.
4. Built on #803's head; the PR opens after #803 is merged.
5. Then AC #1-#3 with the coordinator.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
In #803, not on main yet, the file holds every participant's names (Mask.names_by_id), not only the hidden people's: that makes the sign-out and end questions weightier (priority high).

State::lifted, also in #803 and not on main yet (from its table of where names leave a masking): when a presenter's pre-join lifts a meeting's kept mask, it moves off the file into memory, at most 64. A restart, or a 65th lift, loses it; a later demotion in that meeting then starts from its roster alone, so the names seen as a presenter and the people who had left are not known. No test yet.

Built so far on task-1222-profile-files (on #803's head, not pushed; its PR after #803): the list, both sign-outs on it, meeting-masks removed at sign-out, the source scan, PRIVACY.md's row; red drills P1-P4.

Widened (coordinator, 2026-12-27): the command line's sign-out had the same fault. On main, src/auth/oauth.rs remove_desktop_account_files removes only outbox, drafts and chat-requests; the desktop's own list (desktop/src/backend.rs) also has account and scheduled-cancels; neither has meeting-masks.

Decided (coordinator, 2026-12-27): meeting-masks goes at sign-out. A sign-out takes other people's names off the disk; afterwards OST is where it is on any second computer, signed in new with nothing kept. Knowing from the service whether a meeting hides names when its chat is opened is the cure for both; it is a leg of the live look at what the chat service gives an attendee.
<!-- SECTION:NOTES:END -->
