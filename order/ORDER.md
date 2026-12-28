# Order: texts and hints in a right-to-left window (thrown away afterwards)

You build and run one program, nothing else: no code changes, no pull requests,
issues or comments, no requests to Microsoft's services. Send no push
notification (no PushNotification tool). Nothing of this branch is merged.

The code under test is this commit's parent (TASK-1401): in a right-to-left
language an empty field's hint, and what is typed, start at the right.
order/run.sh compiles it and main's version of the one C++ file, runs the
app's own right-to-left test with both, takes pictures of fields without a
screen, measures what a start costs with both, and then runs CI's lints and the
desktop's tests. The Arabic texts in the pictures are made up from the English
ones, letter by letter; they are nobody's translation.

Expected, not known: everything compiles, no clippy error, no red test, the QML
lint ends with 0. The right-to-left test: new code 33 ok and 0 failed on both
systems, old code with failures on both. Left to right: every picture the SAME.
If something comes out differently, it is written down as it is.

1. In the checkout: `git fetch origin cloud-order/rtl-hints-1`, then check out the
   full sha you were given and make the branch `claude/run-rtl-hints-1` there.
2. `sudo -E sh tools/dev/cloud-setup.sh` (plain `sh` as root). Note its start and
   end time and its exit code.
3. Start order/run.sh detached, so that it lives on whatever happens to your
   shell: `nohup setsid sudo -E sh tools/dev/cloud-setup.sh run bash order/run.sh > run.out 2>&1 < /dev/null &`
   (without `sudo -E` as root). Nothing else beside it, and change nothing in
   order/ or tools/. It writes results.txt itself and ends it with a line "end",
   and it makes pics.tgz. It stops early only when the code doesn't compile.
   Expect about 70 minutes.
4. After "end": add the set-up's two times and exit code, `git rev-parse HEAD`
   and `git --no-optional-locks status --porcelain -- src desktop tools | wc -l`,
   commit results.txt and pics.tgz alone (`git add -f` for pics.tgz if it is
   ignored) and push `claude/run-rtl-hints-1`. Author and Signed-off-by as this
   commit has them (`git log -1 --format='%an <%ae>'`); no other trailer lines.
   If run.sh can't start or stops before "end", add the last 40 lines of run.out
   and say so. Never a claim without its output. Your work ends only after
   results.txt has its line "end" and is pushed.
