You run tests, nothing else: no code changes beyond the drills named here (drills.py makes each one, run.sh puts it back), no pull requests, issues or comments, no requests to Microsoft's services.

In the checkout: git fetch origin cloud-order/1132r; git checkout <the full sha you were given> (this branch's head: the tested commit 0adc7346a2f2 plus this one commit with ORDER.md and run.sh and drills.py).

Prepare: if tools/dev/cloud-setup.sh isn't there: mkdir -p tools/dev; git fetch origin claude/cloud-setup; git show FETCH_HEAD:tools/dev/cloud-setup.sh > tools/dev/cloud-setup.sh (it must lie in the checkout: it finds the source by its own place; never commit it). Then: sudo -E sh tools/dev/cloud-setup.sh (plain sh if you are root).

Run, in the background with its output to a file, and wait for it to end (it can take 1 to 2 hours; look at results.txt every 10 minutes at most): sudo -E sh tools/dev/cloud-setup.sh run bash run.sh > run.out 2>&1
(plain sh instead of sudo -E sh if you are root.) run.sh does everything: cargo check first (it stops there when that fails), clippy, the named tests, then one build with every drill in it and the named tests once for each; it writes results.txt itself. Change nothing in run.sh. If run.sh can't start or stops early, add the last 40 lines of run.out to results.txt and say so there.

When run.sh has ended: append `git rev-parse HEAD` and `git status --porcelain -- src desktop | wc -l` to results.txt. Commit only results.txt on a new branch claude/run-1132r (author and Signed-off-by as the tested commit has them: git log -1 --format='%an <%ae>' 0adc7346a2f2) and push it. Never a claim without its output.
