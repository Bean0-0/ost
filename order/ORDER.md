You run tests, nothing else: no code changes beyond the drills named here (the patches in order/ make them, order/run.sh puts it back), no pull requests, issues or comments, no requests to Microsoft's services.

In the checkout: git fetch origin cloud-order/1138-four1; git checkout <the full sha you were given> (this branch's head: the tested commit 00a23ca98c065e688cac53870eb4728a9394350c plus this one commit with order/ORDER.md, order/run.sh and order/*.patch).

Prepare: tools/dev/cloud-setup.sh is part of this commit. Use it as it is; don't fetch it from another branch and don't overwrite it. Then: sudo -E sh tools/dev/cloud-setup.sh (plain sh if you are root).

Run, in the background with its output to a file, and wait for it to end (about 30 to 50 minutes; look at results.txt every 10 minutes at most): sudo -E sh tools/dev/cloud-setup.sh run bash order/run.sh > run.out 2>&1
(plain sh instead of sudo -E sh if you are root.) run.sh does everything: cargo check, two clippy runs, the format, the tests of calls, rings and the exit, if clippy and those are green, three drill builds; it writes results.txt itself. Change nothing in run.sh or the patches. If run.sh can't start or stops early, add the last 40 lines of run.out to results.txt and say so there.

When run.sh has ended (results.txt has the line "end"): append `git rev-parse HEAD` and `git status --porcelain -- src desktop vfx | wc -l` to results.txt. Commit only results.txt on a new branch claude/run-1138-four1 (author and Signed-off-by as the tested commit has them: git log -1 --format='%an <%ae>' 00a23ca98c065e688cac53870eb4728a9394350c) and push it. Never a claim without its output.

Your work ends only after results.txt has its line "end" and is pushed.
Send no push notification.
