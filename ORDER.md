You run tests, nothing else: no code changes, no pull requests, issues or comments, no requests to Microsoft's services. This branch is thrown away afterwards; nothing in it is merged.

1. In the checkout: `git fetch origin cloud-order/joint-1228j`, then `git checkout <the full sha you were given>`. Everything below runs at that commit.
2. `sudo -E sh tools/dev/cloud-setup.sh` (plain `sh` if you are root). Use this checkout's script as it is.
3. In the background, and never a second build beside it: `sudo -E sh tools/dev/cloud-setup.sh run bash run.sh > run.out 2>&1` (about 90 minutes; look at results.txt every 5 minutes at most). run.sh does everything and writes results.txt itself. Change nothing in it. If it can't start or stops early, add the last 40 lines of run.out to results.txt and say so there.
4. As soon as results.txt has the line "rust-tests-exit": commit only results.txt on a new branch claude/run-joint-1228j (author and Signed-off-by as the checked-out commit has them) and push it once as an interim result; go on waiting.
5. When run.sh has ended (results.txt has a line "== <time> end"): append `git rev-parse HEAD^{tree}` of the checked-out commit and `git status --porcelain -- src desktop | wc -l`, commit results.txt again on the same branch and push it. Never a claim without its output. Your work ends only after results.txt has its line "end" and is pushed.
