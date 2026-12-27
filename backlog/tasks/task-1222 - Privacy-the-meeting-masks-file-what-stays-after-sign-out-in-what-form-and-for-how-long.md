---
id: TASK-1222
title: >-
  Privacy: the meeting-masks file, what stays after sign-out, in what form, and
  for how long
status: To Do
assignee:
  - '@coverage-agent'
created_date: '2026-12-26T16:49:00Z'
updated_date: '2026-12-27T00:46:00Z'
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
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
In #803, not on main yet, the file holds every participant's names (Mask.names_by_id), not only the hidden people's: that makes the sign-out and end questions weightier (priority high).

State::lifted, also in #803 and not on main yet (from its table of where names leave a masking): when a presenter's pre-join lifts a meeting's kept mask, it moves off the file into memory, at most 64. A restart, or a 65th lift, loses it; a later demotion in that meeting then starts from its roster alone, so the names seen as a presenter and the people who had left are not known. No test yet.
<!-- SECTION:NOTES:END -->
