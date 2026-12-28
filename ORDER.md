# Order: scheduled messages, each try with the sign-in as it is then

You run tests, nothing else: no code changes beyond the drills in run.sh, no pull requests, issues or
comments, no requests to Microsoft's services. This branch is thrown away
afterwards; nothing here is merged.
Send no push notification (no PushNotification tool).

1. In the checkout: `git fetch origin cloud-order/1002f`, then check out the
   full sha you were given.
2. `sudo -E sh tools/dev/cloud-setup.sh` (plain `sh` as root), as it is.
3. In the background: `sudo -E sh tools/dev/cloud-setup.sh run bash run.sh > run.out 2>&1`
   (look at results.txt every 10 minutes at most, nothing else beside it). It
   writes results.txt itself, a cargo check first: if that fails it writes the
   errors and ends. Don't look into red tests and don't start again. Change
   nothing in run.sh.
4. When its last line is "end": append `git status --porcelain -- src desktop | wc -l`
   to results.txt. If run.sh stopped early, append the last 40 lines of
   run.out and say so there. Commit only results.txt on a new branch
   `claude/run-1002f` (author and Signed-off-by as the checked-out commit has
   them) and push it. Your work ends only after results.txt has its line "end"
   and is pushed. Never a claim without its output.

The code under test is 439b2ede66a1741a56de92f0067e198a42203f68, this commit's parent.
