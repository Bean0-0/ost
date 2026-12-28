---
id: TASK-1208
title: >-
  Drafts: a draft that didn't roam goes again once the connection is back, not
  only at its next change
status: In Progress
assignee:
  - '@compose-agent'
created_date: '2026-12-26T11:07:00Z'
updated_date: '2026-12-28T13:33:00Z'
labels:
  - drafts
  - chat
dependencies: []
priority: medium
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
A chat's draft roams to Teams' drafts service 400 ms after its box saves (OST's roam_draft). When that request fails (offline, a 5xx, a refusal, or the window's account not known yet), OST logs it and nothing more: the draft stays on this device and reaches the other devices only at its next change. A draft written on a train without network never reaches the phone.

How Teams 26334 does it (bundle read 2026-12-26; precompiled-shared-worker, modules 689783, 123974):
- A draft roams 60 s after the last edit (at most 120 s), or at once when the window loses focus or the compose closes (debounce 6e4, maxWait 12e4, flush on Blurred). The local save is 400 ms (composeDebounceDraftSyncDuration).
- Each request is retried at the HTTP level only: up to 4 more tries, after 1 s and doubling (at most 300 s), or as long as the answer's Retry-After says (over 300 s: no more). Offline 2 more, 502/503 together 3, 401 one, 429 and other 5xx all 4, 403 and other refusals none (maxRetryCount 4, maxRetryCountForOfflineResponse 2, maxEndpointFallbackCount 3). The 25 s between offline tries (retryIntervalForOffline) is for messages being sent only, not for a draft (corrected 2026-12-28). Then RoamMessageDraftWorkflow sets the draft's state to Error and stops: no outbox, nothing replays on reconnect, start or a timer. So Teams too sends such a draft only at its next edit.
- Drafts sync (syncDraftPrivateFeeds, last 7 days) at start, on the sync timer, and at once when the network comes back or the sign-in changes; pushes NewDraft/UpdateDraft/DeleteDraft; re-read on focus (enableDraftSyncOnFocus).
- Conflicts (routeDraftsConflicts): the same draft: the local copy wins when its edit time is newer or equal, else the higher version; a delete wins. Different drafts for one chat: both kept, the other one tagged Conflict, and the box offers "There's a draft saved from another platform" with Use this version / Discard (OST: resolve_draft_conflict). Tombstones last 24 h.

This task goes one step beyond Teams on purpose: a draft left unroamed goes again once the connection is back (Teams leaves it until the next edit).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A failed roam request is retried as Teams retries it: the counts and waits by status as in the description (403 never), each try asked again whose sign-in it has (TASK-1153's check)
- [ ] #2 A draft whose roam failed after the retries, or never went because the window's account wasn't known yet, is marked as not roamed and kept so across a restart
- [ ] #3 A draft marked not roamed goes again once the chat service answers again (the push socket's reconnect, or the next successful chat request) and at the next start's drafts sync, with its own account's sign-in only, at most once per reconnect, and not while drafts are sealed
- [ ] #4 Before it goes again, the drafts list is read: when the service has a newer version of the same draft, Teams' conflict rule decides (newer edit time or equal: ours; where theirs is newer it is offered and ours stays in the box, not sent again by itself until that is answered; where it was deleted there, ours stays here and isn't sent again until it is edited, also after a restart); another draft for the same chat is kept and offered as Teams does (resolve_draft_conflict)
- [ ] #5 Nothing is sent twice: a resend of a draft that went meanwhile (an edit, the next change) becomes a PUT on its id, never a second POST
- [ ] #6 Tests: the retry table per status; offline then back (one resend); the account not known then known; another account signed in meanwhile (nothing goes); the conflict rows; a restart in between; a drill for each
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. The retry table of Teams' chat transport in the engine (src/api/chat_retry.rs), over the outbox's, with the offline count of a draft; what a failed request may have done all the same.
2. One save of a draft with its tries (desktop/src/backend_roam_again.rs): whose sign-in it has is asked at each; a new draft whose save had no answer is looked for before it is made again.
3. A draft that is left is known by its own times, which are kept with it. It goes again only right after a drafts list was taken in (a start, the push channel connected again, a chat opened), once in a connection.
4. The list first decides between two edits of the same draft (backend_roam_step.rs, roam_step and take_in): the newer edit is told by the edit's own time.
5. Tests for each criterion and for a chat with two boxes (TASK-1112); a drill for each, predicted before the run.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Coordinator, 2026-12-26: #4 comes before #3 in the code, so a resend never overwrites a newer version from another device. One test for an offline edit here while the phone made a newer edit meanwhile.

Open question (not a criterion yet): how many roam requests one message makes while someone types with pauses. OST saves the box 400 ms after the last change (Conversation.qml draftSave) and roams 400 ms after that save; a newer save supersedes the waiting roam. So every pause in typing longer than about 0.8 s sends one request. Teams sends one 60 s after the last edit, or at once when the window loses focus. No log with roaming on exists yet (it is off unless the tenant's ECS or OST_ROAM_DRAFTS=1 turns it on). Count requests per minute of typing from one such run with a test account first. If it is more than a handful, a longer wait plus 'at once on losing focus', as Teams does, becomes a criterion of its own.

Criterion #4 reworded on 2026-12-28 (coordinator). As written it followed Teams, where the newer edit from another device replaces the text here without a word, and a delete there removes it here too. OST differs on purpose: text that was typed isn't lost to match Teams. It stays in the box; the other device's is offered, or, after a delete there, it waits for its next edit.
<!-- SECTION:NOTES:END -->
