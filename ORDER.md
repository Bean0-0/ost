You run tests, nothing else: no code changes beyond the drills named here, no pull requests, issues or comments, no requests to Microsoft's services. Send no push notification (no PushNotification tool).

In the checkout: git fetch origin cloud-order/t1208; git checkout <the full sha you were given> (this branch's head: the tested commit 7a3d14d3f2dc4d884fb5c637e9733f7409fa216a (TASK-1208) plus this one commit with ORDER.md, run.sh and drills.py).

Prepare: if tools/dev/cloud-setup.sh isn't there: mkdir -p tools/dev; git fetch origin claude/cloud-setup; git show FETCH_HEAD:tools/dev/cloud-setup.sh > tools/dev/cloud-setup.sh (it must lie in the checkout: it finds the source by its own place; never commit it). Then: sudo -E sh tools/dev/cloud-setup.sh (plain sh if you are root).

Run, in the background with its output to a file, and wait for it to end (about 75 minutes; look at results.txt every 10 minutes at most): sudo -E sh tools/dev/cloud-setup.sh run bash run.sh > run.out 2>&1
(plain sh instead of sudo -E sh if you are root.) run.sh does everything: a cargo check first (if it fails: its errors, "end", nothing else), clippy as CI, every unit test of the engine and the desktop, then one build with sixteen drills in it, each switched on by itself for one run of the drafts' tests. It writes results.txt itself and ends it with the line "== ... end". Change nothing in run.sh or drills.py. If run.sh can't start or stops early, add the last 40 lines of run.out to results.txt and say so there.

When run.sh has ended: append `git rev-parse HEAD` and `git status --porcelain -- src desktop | wc -l` to results.txt. Commit only results.txt on a new branch claude/run-t1208 (author and Signed-off-by as the tested commit has them: git log -1 --format='%an <%ae>' 7a3d14d3f2dc4d884fb5c637e9733f7409fa216a) and push it. Never a claim without its output.
