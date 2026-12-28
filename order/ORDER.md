# Order: the emoji names' cache rule (thrown away afterwards)

You build and run tests, nothing else: no code changes, no pull requests,
issues or comments, no requests to Microsoft's services. Send no push
notification (no PushNotification tool). Nothing of this branch is merged.

The code under test is this commit's parent (TASK-1387, #1280): the file kept
for a language holds what Teams answered for that language; offline, or with
the server at fault, nothing is kept. order/run.sh runs the engine's tests, then
the emoji tests twice more with a fault put in, and CI's clippy.

Expected, not known: everything compiles, no red test, clippy without an error.
Drill "before" (the code before the change) and drill "any-refusal" each turn
a_failed_catalogue_is_asked_for_again red; "before" may turn
the_catalogue_is_in_the_app_language_else_the_default_one red too. If something
comes out differently, it is written down as it is.

1. In the checkout: `git fetch origin cloud-order/emoji-cache-1`, then check out
   the full sha you were given and make the branch `claude/run-emoji-cache-1`.
2. `sudo -E sh tools/dev/cloud-setup.sh` (plain `sh` as root). Note its start and
   end time and its exit code.
3. Start order/run.sh detached, so that it lives on whatever happens to your
   shell: `nohup setsid sudo -E sh tools/dev/cloud-setup.sh run bash order/run.sh > run.out 2>&1 < /dev/null &`
   (without `sudo -E` as root). Nothing else beside it, and change nothing in
   order/ or tools/. It writes results.txt itself and ends it with a line "end".
   Expect about 25 minutes.
4. After "end": add the set-up's two times and exit code, `git rev-parse HEAD`
   and `git --no-optional-locks status --porcelain -- src desktop tools | wc -l`,
   commit results.txt alone and push `claude/run-emoji-cache-1`. Author and
   Signed-off-by as this commit has them (`git log -1 --format='%an <%ae>'`); no
   other trailer lines. If run.sh can't start or stops before "end", add the last
   40 lines of run.out and say so. Never a claim without its output. Your work
   ends only after results.txt has its line "end" and is pushed.
