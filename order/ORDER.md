# Order: the quick checks of 1 commit(s), nothing else (thrown away afterwards)

You run checks only: no code changes, no pull requests, issues or comments. Nothing in `order/` is changed.
Send no push notification.

1. In the checkout: `git fetch origin cloud-order/qc-1228-141135`, then check out the full sha you were given. If
   `git rev-parse --is-shallow-repository` says `true`: `git fetch --unshallow origin cloud-order/qc-1228-141135` first.
2. `sudo -E sh tools/dev/cloud-setup.sh` (plain `sh` as root). Note its start and end time.
3. In the background: `sudo -E sh tools/dev/cloud-setup.sh run bash order/run.sh > run.out 2>&1` (plain `sh` as
   root). About 4 minutes. It checks the commits listed in `order/heads.txt` (2 at a time) and
   writes results.txt by itself.
4. Commit results.txt as run.sh left it, and only that file, on a new branch `claude/run-qc-1228-141135` (author and
   Signed-off-by as the checked-out commit has them) and push it. The set-up's two times and run.sh's exit code go
   into the commit message, not into the file. A RED or NOT RUN in it is a result like any other: don't look into it.
   If run.sh stops early, push results.txt as it is, with the last 40 lines of run.out in the commit message.
5. Your work ends only after results.txt has its last line "end" and is pushed.
