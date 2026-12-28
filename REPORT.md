# TASK-0909: the start reads no 48: stream it needn't

Branch `claude/task-0909` (2 commits, from main 7e87ceffa). start-fresh was on main.

**The start's stream reads, before → after** (a second start of a profile, mock services): 48:saved 1 → 0 when its row is unchanged, 1 when its version moved; 48:threads, 48:mentions, 48:reminders 1 → 1 each. A first start: 1 each, as before.

**Criteria.** #2: done for 48:saved (flow `start-again`; `chat_listed_stream_tests.rs`), open for the other three (not measured). #3: the counts show before anything answers (flow; `tst_kept_quick_counts.qml`; `backend_kept_counts_tests.rs`); the side-by-side look is open. #4: met by `start-again` (four starts: first, list unanswered, row unchanged, version moved).

**Drills** (one hunk each, put back from a copy), red at:
- chat_listed_stream_tests.rs: only measured streams :136, same version :56, a push :175, a write here :170, the row from before the read :161, a list read first :111, slices a day old :107, this sign-in's :118, this account's :115, a version needed :96, slices that disagree :103.
- backend_kept_counts_tests.rs: owner :83, an ended sign-in's read :94, sign-out :102, teams awaited :117, the file never over this run's counts :60, own answer name :163, an old file :69.
- tst_kept_quick_counts.qml: kept counts shown (list, mentions, reminders) :79, nothing announced :82, nameless mentions not listed :81, "unless it stands" asked :102, a push always reads :106, waiting for the teams (followed, mentions) :132, the teams before the read :143, no teams at all :153, accountGone :162, sign-out :165, a mention read here :177, a new mention :185.
- start-again/steps.txt: the rule never holds :21, it holds but reads anyway: 3 reads of 48:saved instead of 2 (:34), a moved version ignored :28, counts not told at the start :16, the row or the reminders not kept :11, a reminder announced on the first read :31 (nolog).

**Checks**: on the final code: fmt; both clippy runs; 5142 engine and 1639 desktop tests; qmllint, js, spdx, qmltext, changelog, cov; 876 JavaScript tests; the flows start-again, start-fresh, sign-in-again, feed-push, account-switch-start. Just before a last small change in Rust (a rename; a later load tells this run's own counts): all 21 flows and all 284 QML test files. It merges cleanly with main at 00304dc2f, whose newer QML lints pass on the result; the merged tree wasn't built. Not run: ost-vfx's tests (untouched), CI's other app steps (start-up guard, a11y, no-account modes).

**Decisions**
- The list needn't be asked: `listed_stream` in chat.rs reads the row from the slices in memory, only once this sign-in read a whole list. Two slices with different versions: read.
- The rule applies to the sign-in's asks (and their retry). A push, a quick view opened and the Saved view read as before; a save or un-save here makes the kept read invalid, so the ask after it reads.
- A standing count is answered as `quick-kept`, not `quick-saved`: an open Saved view would take it for its items. The start tells the kept counts by the same answer, so no new property and no counted list moved.
- The counts go by account, not by session: a silent renewal is a new session of the same account and would have dropped them.
- Followed threads and mentions are counted when the file is written, with the teams known then; kept counts with channels in them wait for the teams, so they don't jump.
- Before 48:mentions is read, the kept number wins over what the kept feed's mentions would count, until one is read here or a new one arrives.
- Outside the list of files: one line in `quick_views_net_tests.rs` (its test pushes 48:saved for the whole process; it now takes the list tests' turn).

**Doubts**
- After a push in a run the kept version is the list's older one unless the list was read again: the next start then reads 48:saved once, needlessly but rightly.
- A list of more than 20 older slices never counts as whole, so 48:saved is always read there.
- A change made while closed that fell off the first page (50 newer chats) is missed until the slices are a day old: TASK-0908's limit, now for this count too.
- The file is written at most every 30 s: quitting earlier keeps the counts from before.
- `docs/security/data-flows.md` and `PRIVACY.md` describe chat-list.json without the counts (not mine to change). Nothing ran against the live service.

**To measure for the other three** (test accounts A and B; after each step note the push, and the row's id, `/version` and last message in A's whole list; first wait 5 minutes with nothing done: nothing may move):
1. 48:threads: A follows a thread; B replies; A reads it; B edits, then deletes the reply; A unfollows; the root post is deleted.
2. 48:mentions: B mentions A; A marks it read, then unread; B edits the mention out; B deletes the message.
3. 48:reminders: does a row appear once A sets a reminder? Then edit, come due, complete, remove. No row: it can't join.
4. Each once more with A's OST closed. If every step moves the version: the name into `ROW_TELLS`, its row kept beside its count, a test.

**Other faults**: MentionsView never asks again after a refused read (ChatList does, three times a run).
