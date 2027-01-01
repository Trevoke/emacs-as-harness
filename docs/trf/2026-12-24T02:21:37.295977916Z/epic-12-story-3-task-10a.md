---
carried-out: 10ef1b0 b32b29c
---

Thirteen tests of the review of a Worktree's changes go from real Git to `doubles-with-git`. The table of answers is made stricter first, since in the trial two broken calls passed on it. At the end, a test of the views that fails by the order of tests is mended.

## What was looked at first

epic-12-story-3-task-10.md, "The 42 others, for the plans that follow"; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/doubles.el, test/acceptance.el, and test/emacs-as-harness-review-test.el as of a2fda3c. The trial ran on a copy of that revision on 2027-01-01.

**What was tried.** All 13 tests in a shorter form, on the double; 33 breaks of the package, each with the 13 old tests and the 13 new; four new states of the comparison with Git; and the mend of step 6. Not tried: the one old row that step 3 asks about, on the double; and `elk acceptance` as a whole. Of it, `doubles-git-answers-as-git-does` passed with the stricter table.

**What it showed.**

- A review asks Git 19 times where nothing was changed, and 25 where a file was. All 13 pass on the double.
- *Two breaks passed on the double, and failed on Git.* With `--exclude-standard` taken from the `ls-files` of the ignored files, 12 old tests failed and no new one. With `check-attr` asked for another attribute than `filter`, 1 old and no new. The rows were `("ls-files" "-o" "-i")` and `("check-attr")`: what followed was not looked at. With the rows of step 1, both fail.
- *One answer hid where a call was made.* The table says "main" to every `symbolic-ref`, also where it is asked in the Worktree and not in the Project. Real Git names the Worktree's branch there.
- *C-c C-c in a review begins a merge.* On Git the old test met a user without a name, and the merge was given up. On the double it needs a row of its own.
- After the moves every break that failed an old test failed a new one.

**Left out on purpose.** The rest of `emacs-as-harness-review-says-that-it-is-being-prepared` merges three times. What a merge asks of Git is not in the table, and comes with task 10b. That half becomes a test of its own and stays on real Git until then.

## The tests and their seconds

Each by itself in one process with the rest of the group, the middle one of three runs. "Now" is on real Git.

| Test, `emacs-as-harness-review-…` | Now | Then |
|---|---|---|
| `says-no-changes-and-is-filled-anew` | 0.71 | 0.03 |
| `keeps-no-undo-and-knows-its-text` | 0.39 | 0.02 |
| `says-where-no-commit-of-the-harness-is-left` | 0.12 | 0.03 |
| `shows-by-its-number-at-once-where-fontifying-is-deferred` | 0.25 | 0.02 |
| `shows-by-its-number-what-cannot-be-seen` | 0.26 | 0.03 |
| `names-five-ignored-files-and-says-without-a-worktree` | 0.21 | 0.02 |
| `is-left-for-the-field-to-comment` | 0.37 | 0.02 |
| `goes-to-the-file-and-loses-no-hunk` | 0.39 | 0.02 |
| `names-an-auto-save-file-whatever-the-user-ignores` | 0.59 | 0.04 |
| `names-the-large-files-it-leaves-out` | 0.36 | 0.02 |
| `asks-git-once-for-each-filter` | 0.42 | 0.02 |
| `names-only-the-ignored-files-written-since-the-copying` | 0.23 | 0.04 |
| `says-that-it-is-being-prepared` | 1.75 | 0.02, and 1.48 for the half that merges |
| **The 13** | **6.0** | **0.3, and 1.5** |

The group, `emacs-as-harness-review-…` and `review-fork-and-remove-from-an-artifact`, takes 10.9 seconds now and is to take 6.7. `elk acceptance` takes about 2 seconds more.

## Steps

Three commits: steps 1 and 2; steps 3 to 5; step 6. No file of the package changes.

1. test/doubles.el, the table. (Test doubles in Emacs Lisp, "What follows for our tests", point 5.)
   - `("ls-files" "-o")` becomes two rows, each with the whole call: `"--exclude-standard" "-z"`, and `"-i" "--exclude-standard" "-z"`. The first still begins the call that has `--with-tree=` after it. `doubles-git-left-out` has the whole call too.
   - `("check-attr")` becomes `("check-attr" "-z" "filter" "--")`.
   - `("symbolic-ref")` becomes `("symbolic-ref" "-q" "--short" "HEAD")`, whose answer is "main" in the Project and the Worktree's own branch in the Worktree. There is no row for another `symbolic-ref`.
   - New, each before `doubles-git-worktree`: `doubles-git-amended`, where `rev-list -1` finds no commit of the harness; `doubles-git-no-commit`, where `rev-parse -q --verify` fails with status 1 and no words, and `branch -D` fails since there is no such branch; `doubles-git-detached`, where `symbolic-ref` fails in the same way and `rev-parse --short HEAD` gives an abbreviated id; `doubles-git-auto-save`, where `ls-files -o --exclude-standard` names `#a.txt#`.
   - `(doubles-git-diff-row TEXT)`, the row that answers the diff shown. `(doubles-git-add-row FUNCTION)`, the row of `add`: it calls FUNCTION with the arguments and with the names in the file of `--pathspec-from-file=`, which the package deletes soon after.
   - The tests of the removal pass as before. The rows they write themselves with a shorter `ls-files` are made whole too.

2. test/acceptance.el, four states more in `doubles-git-answers-as-git-does`, for the four new tables. No new test. (epic-12.md, "The acceptance tests".)
   - "the harness's commit amended": a.txt changed, and `commit -a --amend`. "no commit on the branch": `update-ref -d HEAD`. "no branch checked out in the Project": `checkout --detach` there. "an auto-save file": `#a.txt#` written. They took 0.2, 0.2, 0.5, and 0.7 seconds on Git, with 11, 8, 56, and 84 entries on either side, the reply among them.
   - CHANGE is given the Project as well, for the third.
   - `acceptance-named` names two things more: the temporary folder of the index, in `--pathspec-from-file=`; and an abbreviated id whose whole id never comes, as in the third.
   - See it fail with one answer of each new table changed, naming the state and the call.

3. The 13 tests move, under their names, with their citations and assertions. Their fixture is `review-test--on-double`. Where a file is opened or its size or time is looked at, the test writes it. The places of all old assertions are in the table below; what differs from the old test is this:
   - `says-no-changes-…`: the answers change by `doubles-git-answer` between the keys. The commit named with no branch checked out is the one the double gives.
   - `says-where-no-commit-…`: two blocks, `doubles-git-amended` and `doubles-git-no-commit`. In the first the whole call of `rev-list` is asserted: `"-1" "--first-parent" "--committer=^emacs-as-harness <emacs-as-harness>" "HEAD" "--"`.
   - `names-five-ignored-…`: the Conversation without a Worktree is made by `doubles-start-conversation` in the same block.
   - `is-left-for-the-field-…`: the view is opened by `emacs-as-harness-views-open`, with `emacs-as-harness-views--follow` among the event functions, and `emacs-as-harness--buffers-line` ignored as `worktree-test--call` has it. In place of the Project's state, Git is asked nothing from C-c C-k on, and the files of the Project are as before.
   - `goes-to-the-file-…`: before C-c C-c, a row `("symbolic-ref" "-q" "HEAD")` says that the Worktree is on another branch. The merge is then refused at once, and the test is of the key alone.
   - `names-an-auto-save-file-…`: two rows, the file ignored and not. Both assert the line, and what `add` is told: where it is not ignored, `"."` and `":(exclude,top,literal)#a.txt#"`; where it is, no list of names.
   - `names-the-large-files-…`: what `add` is told to leave out is asserted for both reviews, one file and then six. Without this, a large file that is added passes.
   - `asks-git-once-…`: `check-attr` answers `up` for the .png and `out` for the .out. In place of the calls of `emacs-as-harness-review--filter-p`, the names asked for by `config --get` are asserted whole: `filter.up.clean`, and then `clean`, `smudge`, and `process` of `filter.out`. `config --list` names no filter here, so that nothing is run confined; say so in a comment.
   - `names-only-the-ignored-…`: the test writes the list of what was copied to the file `emacs-as-harness--given-mark` names, once the copies are there. The wait until the clock of the file system has moved by 0.02 seconds stays: no one can set that time.
   - `says-that-it-is-being-prepared`: the notice, the writing of the tree, and the notice taken away, for a review that succeeds, fails, and is quit.
   - New name, same words: `emacs-as-harness-merge-tells-its-reply-last`, the three assertions with a merge, on real Git until task 10b.

   **Before the old `names-an-auto-save-file-…` goes:** its third row, a .gitignore of `*`, `!\#*#`, `!a.txt`, and `!.gitignore`, has no place on the double. To our code it is the file not ignored, the first row. The record keeper says whether it goes. Until then the old test stays with that row alone, 0.2 seconds.

4. The places. (**UI-182: The review of a Worktree's changes**; **UC-93: Merge a Worktree's changes into the project**; **UI-105: The command that reviews a Worktree's changes**; **UL-18: Snapshot**.) Compare them with the code one by one before the old tests go, and tell the foreman any that has none.

   | Old test | Its assertions, in order | Place |
   |---|---|---|
   | `says-no-changes` | nothing changed; g, the same Buffer and window, "1 file changed"; C-c C-r, filled anew; a commit for a branch | the same test, all four |
   | `keeps-no-undo` | undo brings nothing back, and the tick; a command that changes the text | the same, both |
   | `says-where-no-commit` | amended; taken away by a reset; no commit at all | the first and the third. The second is the first to our code: `rev-list` finds nothing. Git's side of the first and the third is in step 2 |
   | `…-at-once-where-fontifying-is-deferred` | the number is there at once | the same |
   | `…-what-cannot-be-seen` | four parts drawn; the text and count as Git gave them; RET to a.txt, line 2; RET to a name with U+200B, line 2 | the same, all four |
   | `names-five-ignored` | five of six, one with a line break; without a Worktree | the same, both |
   | `is-left-for-the-field` | C-c C-r beside the view; C-c C-k to the field; the comment sent, and the Project as before | the same, all three |
   | `goes-to-the-file` | no hunk taken out; C-c C-c stays; RET to the file and line | the same, all three |
   | `names-an-auto-save-file` | no .gitignore; `\#*#` ignored; all but it ignored | the first two; the third is asked about in step 3 |
   | `names-the-large-files` | one alone; five of six, after the ignored | the same, both |
   | `asks-git-once` | the files in order; each filter once | the same, both |
   | `names-only-the-ignored` | the copy written to, and the new file; not the copy whose own time is in 2099 | the same |
   | `says-that-it-is-being-prepared` | a review; an error; a quit; then a merge; one whose showing fails; one that is quit | the first three in the same test; the last three in `merge-tells-its-reply-last` |

5. The breaks. Each is made before the old tests go and again after, and fails the test named both times, but for those under the table. All are in emacs-as-harness-review.el, but those marked.

   | Break | Fails |
   |---|---|
   | undo kept on; the tick not set | `keeps-no-undo` |
   | g, or C-c C-r, not bound in the review; the branch asked for in the Worktree; the commit not abbreviated | `says-no-changes` |
   | "files" also for one | `says-no-changes`, `names-the-large-files` |
   | `--committer=` taken out, in emacs-as-harness.el; HEAD not looked for first | `says-where-no-commit` |
   | `jit-lock-defer-time` left as it is | `…-where-fontifying-is-deferred` |
   | `emacs-as-harness-review--show-unseen` not registered | both of `shows-by-its-number` |
   | `default-directory` another | `…-what-cannot-be-seen`, `goes-to-the-file` |
   | the keys that take out a hunk left; C-c C-c not bound | `goes-to-the-file` |
   | all names in place of five | `names-five-ignored`, `names-the-large-files` |
   | nothing said without a Worktree | `names-five-ignored` |
   | C-c C-r not bound in the view; point left where it was by C-c C-k | `is-left-for-the-field` |
   | auto-save files not looked for among the new; named as ignored too; given to `add`, in emacs-as-harness.el | `names-an-auto-save-file` |
   | large files given to `add`, in emacs-as-harness.el; not named | `names-the-large-files` |
   | each filter asked about for each file; never | `asks-git-once` |
   | copies named though left alone; the time of the contents taken; a copy written to not named | `names-only-the-ignored` |
   | the notice not said; not taken away | `says-that-it-is-being-prepared` |
   | `--exclude-standard` taken from the `ls-files` of the ignored; another attribute asked for | nearly all, by "no row answers git" |

   - `literal` taken out of `:(exclude,top,literal)`, in emacs-as-harness.el, failed no old test, and fails `names-an-auto-save-file` and `names-the-large-files`.
   - A break that leaves a question open waits for an answer on standard input: run each Emacs with `</dev/null`. `default-directory` another did so.

   Then How to write tests here, "The doubles of the provider and the clock": the new names in its table, and this lesson with its two breaks: *do* give a row the whole call, but for what the test is to leave open. Then `elk test`, `elk test-4x`, and `elk acceptance`. The message of the second commit has the seconds of the group before and after. Where more than 7.5 are left of the 10.9, stop and tell the foreman.

6. `views-open-an-artifact-beside-the-view-and-nowhere-else` fails by the order of tests. (How to write tests here, "Leaving nothing for the next test".)
   - **What is left behind.** `emacs-as-harness-a-search-by-git-in-a-worktree-asks-its-own-repository`, in test/emacs-as-harness-worktree-test.el, searches with `vc-git-grep`, which shows its Buffer in a second window. The Buffer is killed, and the window stays. Of the 1044 tests it is the only one after which there are two.
   - **Why that matters.** Two windows need four lines each, so a frame set to 60 by 8 keeps 8 lines for them in place of 7. The test of the views then deletes the other window, and the one left has 8 lines, which Emacs splits. e-unit shuffles the files and the tests, so it fails where the file of the Worktrees comes first: in 2 of 2 such runs of `elk test`, and in none of 6 others.
   - See it fail first: the two tests alone in one Emacs, the search before the views. That takes a second.
   - **The mend:** in `worktree-test--call-noting`, the call of FUNCTION stands in `save-window-excursion`. One line, and the two then pass in that order. The test of the views stays as it is.
   - Tried: a whole run of `elk test` in which the test of the views had failed, run again with the same seed and the line added, had it pass. `(e-unit-configure :seed NUMBER)` in a file named Eunit beside the Elkfile repeats an order; the run names its number. That file is not committed.
   - Add to "Leaving nothing for the next test": *do* put back the windows after a test of a command that shows a Buffer; a second window changes how small a frame can be made.

## What no everyday test checks any more

Once these 13 are moved. Nothing else of theirs is lost.

| What | Held from now on by |
|---|---|
| that Git finds no commit of the harness after an amend, or on a branch without one | step 2, in `elk acceptance` |
| that Git names the commit where no branch is checked out | step 2 |
| that Git leaves out of a tree the large files it is told to | `emacs-as-harness-a-new-large-file-is-left-out`, on real Git until task 13. The record keeper let the real test go on 2026-12-31 (epic-12.md, "What is given up") |
| the same for an auto-save file | step 2 for the call; `emacs-as-harness-review-leaves-out-emacs-s-lock-and-auto-save-files` for what `add` then does |
| that a .gitignore that ignores all but the auto-save file changes nothing | nothing, where the record keeper agrees; step 3 |
| that the list of copies the harness writes is the one the review reads | `emacs-as-harness-review-names-the-ignored-files-that-are-no-copy-left-alone`, until task 13. *Do* keep one such row there |

## The 8 others

They stay on real Git in this task, 4.9 seconds. The next plan, 10a's second half, is for the first six, 2.9 seconds. A test in `elk acceptance` needs the record keeper's agreement, so they are asked first. Recommended: two tests there, and our own words on the double.

| Test, `emacs-as-harness-review-…` | Seconds | Recommended | Lost for the everyday tests |
|---|---|---|---|
| `shows-every-change-as-one-diff` | 0.32 | `elk acceptance`, one broad test of what can change a diff. The line of the count and the calls' options whole: the double | that the user's settings do not change the diff, and that a review changes nothing |
| `names-a-binary-file-and-goes-by-its-contents` | 0.24 | the same broad test | that attributes do not hide lines |
| `has-what-the-user-commits-in-the-worktree` | 0.44 | the same broad test, its repository inside apart | which commit is taken for the first |
| `leaves-out-emacs-s-lock-and-auto-save-files` | 0.61 | the same broad test for what `add` leaves out. Its lines and what a merge takes: the double | that Git leaves these out |
| `names-the-files-a-filter-rewrites` | 1.10 | `elk acceptance`, by itself, since filters run confined. Five of seven, and a link passed over: the double | which attributes count |
| `takes-no-warning-of-git-for-an-answer` | 0.23 | stays an everyday test, with `process-file` stood in for: a program that warns and succeeds, and one that fails | that Git warns so |
| `names-the-ignored-files-that-are-no-copy-left-alone` | 1.17 | with the forks, task 13 | |
| `review-fork-and-remove-from-an-artifact` | 0.79 | with the forks, task 13 | |
