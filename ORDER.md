You run tests, nothing else: no code changes beyond the drills named here, no pull requests, issues or comments, no requests to Microsoft's services.

In the checkout: git fetch origin cloud-order/echo-1352; git checkout <the full sha you were given> (this branch's head: the tested commit b71ec179e4c311f6732cc25f297bbdaa66ae2c9b (TASK-1410, on main 4e6fc3a1b8 with TASK-1360's two commits and TASK-1361's) plus this one commit with ORDER.md, run.sh and drills.py).

Prepare: if tools/dev/cloud-setup.sh isn't there: mkdir -p tools/dev; git fetch origin claude/cloud-setup; git show FETCH_HEAD:tools/dev/cloud-setup.sh > tools/dev/cloud-setup.sh (it must lie in the checkout: it finds the source by its own place; never commit it). Then: sudo -E sh tools/dev/cloud-setup.sh (plain sh if you are root).

Run, in the background with its output to a file, and wait for it to end (look at results.txt every 10 minutes at most): sudo -E sh tools/dev/cloud-setup.sh run bash run.sh > run.out 2>&1
(plain sh instead of sudo -E sh if you are root.) run.sh does everything: a cargo check first (if it fails: its errors, "end", nothing else), the format check and clippy as CI, the calling library's unit tests once, the three new tests five times over, then one build with three drills in it, run once without any and once with each. It writes results.txt itself and ends it with the line "== ... end". Change nothing in run.sh or drills.py. If run.sh can't start or stops early, add the last 40 lines of run.out to results.txt and say so there.

When run.sh has ended: append `git rev-parse HEAD` and `git status --porcelain -- src desktop | wc -l` to results.txt. Commit only results.txt on a new branch claude/run-echo-1352 (author and Signed-off-by as the tested commit has them: git log -1 --format='%an <%ae>' b71ec179e4c311f6732cc25f297bbdaa66ae2c9b) and push it. Never a claim without its output.
