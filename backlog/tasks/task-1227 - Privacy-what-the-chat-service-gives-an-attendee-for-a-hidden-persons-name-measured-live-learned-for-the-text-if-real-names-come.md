---
id: TASK-1227
title: >-
  Privacy: what the chat service gives an attendee for a hidden person's name,
  measured live; learned for the text if real names come
status: To Do
assignee:
  - '@coverage-agent'
created_date: '2026-12-26T22:06:00Z'
updated_date: '2026-12-27T00:46:00Z'
labels:
  - privacy
dependencies: []
priority: high
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
A meeting that hides attendees' identities is masked in OST by its roster: whoever the roster hides gets the shown name beside their identity, and the names the roster gave them are taken out of the text. In #803, not on main yet, so is every name a participant list or an update gave them (names_by_id, the pre-join's names, note_call_names). The chat side is not a source of names: the meeting chat's members (memberNames, the members' answer), the message list's and pushes' sender names (imdisplayname) and a recap's speakers are shown to an attendee only where the roster shows that name, and a name beside a hidden identity is replaced by the shown one, but a name only the chat service gives for a hidden person is never learned, so another person's message saying it would stay readable. Whether the service gives an attendee real names there at all is a question to Teams, not to OST's code (also #803's open part of its #1, whether the service masks it itself). Wanted before the next feature release.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Measured live, with the date and Teams' version: what the chat's members, the message list and the pushes give an attendee for a hidden person's name, in the meeting and in its chat afterwards
- [ ] #2 If real names come: identity_mask learns them for the meeting's masking (the call's or the kept one) through note_name (in #803, not on main yet), as a participant list's names are there (learn_chat_names), and the views are masked again when one is new; a test and a red drill each way (learned, and published)
- [ ] #3 If none come: the reading recorded here, and a test that keeps OST from showing a name the roster hides in each of those places
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Needs a meeting with hidden attendee names (Teams Premium trial, ends 2027-01-12). Runner proposal (organizer test1, attendees test3 and test5, OST as attendee; what it reads, which policy or meeting option it sets and its put-back) to the coordinator by 2026-12-27 20:00 UTC.
<!-- SECTION:NOTES:END -->
