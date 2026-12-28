# TASK-1204: a waiting edit, delete, undelete or reaction goes at the next start

Branch `claude/task-1204` (0df84d586, one commit) on main a08a08e36. TASK-1179's commit is there (62754748e). Order: f0e91059b.

**As built.** One store, user_actions.rs in user-actions.json; scheduled cancels are entries of it (`"kind":"cancel_scheduled"`), scheduled_cancels.rs keeps only what their rows say. One set of runner rules for both (account asked at each try, a client per try, stopped = kept). Cancels keep their own try loop (`cancel_waiting`) and start after the drafts list is read. The outbox stays out: it has files, a row of its own with Retry, and an order per chat; an entry here is a change to a message the service has, judged by reading it (module header).
At the start (`run_left`): per message, in the order of the presses: read, `judge`, send or drop. `go` first sends what was left on its message, so a new press never overtakes it. The rest is told as before.

**Criteria** (tests in desktop/src/user_actions_left_tests.rs unless named)
1. Met: an_earlier_versions_cancels_are_taken_over_once, a_cancel_is_kept_until_it_is_answered; the tests of scheduled_cancels.rs.
2. Met: a_waiting_action_is_kept… (0600), what_a_run_holds…, teams_cli_logout… Bound by MRI as before, which holds the object id.
3. Met: different_kinds_on_a_message_all_go_in_order, an_edit_takes_a_waiting_edits_place, an_edit_on_its_way_isnt_replaced, a_new_press_goes_after….
4. Met: what_changed_elsewhere_is_never_overwritten, our_own_edit_isnt_taken_for_somebody_elses, one_sent_without_an_answer_is_read_first, what_cant_be_read….
5. Met in tests: an_action_expires_after_48_hours, a_clock_set_back…, the_tenth_failure_is_the_last; the rows: tst_delete_failed_notice.qml. Only the QObject's own hunks (below) are unproven.
6. Met: a_kept_action_is_sent_once_at_the_next_start, an_edit_cut_off_in_a_hold…, another_account_in_between…. They are named like their neighbours, not OST_*.

**Drills: 46, all red at the test's own assert** (line in user_actions_left_tests.rs when run). The 45 Rust ones were built into one binary, each hunk behind a switch read at run time, one on at a time; file put back from a copy. Drill 24 was green at first: the test was too weak and was rewritten.
Kinds sent 277, pin not sent 1095, account filter 444, sign-in gone 445, changed elsewhere 513, no time kept 513, already as wanted 567, unreadable 606, reads aren't tries 610, 48 h 646, sent and expired is read 648, clock back 677, ten tries 702, rest 713, tries kept on disk 710, no eleventh 727, refused for good 750, 404 on a delete 775, gone message's delete 775, merge 808, `Replaced` 808, not while out 851, not with a file 879, not if unanswered 886, delete in between 928, order 929, base handed on 966, base only if ours 966, kept one first 1004, new one fails with it 1004, sign-out 1050, extras 406, old tone off 279, tone gone 279, told before the hold 1096, Recent 1141, one reaction at a time 1169, second look 1201, row waits 1238, nothing written at open 1276, taken over once 1290, cancel on disk first 1328, stopped cancel kept 1340, failed row 532, failed row cleared 536. QML `editFailed`: tst_delete_failed_notice.qml 255.

**Checks.** fmt; clippy (workspace, and ost-desktop with test-harness): clean. cargo test ost-desktop: 1774 passed, 4 ignored. QML: all 318 files. node --test: 884. lint.sh qml js spdx qmltext changelog cov: clean. CI's build, qmltypes check and start-up guard: pass. teams-cli and ost-vfx tests not run (nothing of theirs changed). Main moved by 45 commits meanwhile: the branch merges without conflict, and the merged tree passes text_ids.py; the merge itself wasn't built.

**Decided.** Reactions are read first too. A message the service no longer shows you (403/404): a delete is sent and its 404 counts as done, the rest is dropped. A try is a failed write, not a failed read; after one an action rests 1 min, doubling to 1 h. Clock found before the press: the 48 h begin then. Cancels have no 48 h: an uncancelled message goes out. An edit with a file isn't replaced by a later one. The later edit takes the earlier one's place (not its text), same result. What can't go is looked at again after 1 min, up to every 15.
Changed tests: a_second_edit… expects the second edit to be sent; what_a_run_holds… counts 19, not 20 (one file); `failed_actions_json` is in IDS_ONLY; two source-text tests follow the moved code.

**Doubts.** No Rust test runs the QObject hunks: `Replaced` returning early in message_action_kept, the edit time and tone at the press, publishing the failed rows. Own edit that went, and a delete pressed before the chat reloaded: its time is the old one, so if kept it is dropped and said. Two OST processes of one profile can still overwrite each other's file (as before). While a kept edit waits offline its message says "Retrying..." and offers no Edit or Delete. "Failed to edit." and "Edit failed" have no Teams id at hand: English, in untranslated.txt.

**Live check.** Does an edit's read-back give the edit time sent (else a second edit counts as changed, unless the print matches)? Does a delete or undelete leave it alone? Quit in a hold for each kind, start again: one request; the same with an edit made on another client in between; the rows' words in a chat and a channel.

**Other fault.** banner_react doesn't take the one-reaction-at-a-time lock.
