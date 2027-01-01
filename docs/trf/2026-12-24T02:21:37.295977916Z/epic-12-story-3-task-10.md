---
carried-out: 58d6200 8269721 84b4725 24f99c1 1cbf9f0
---

test/doubles.el gets a double for Git, whose answers are compared with Git's own in `elk acceptance`, and the removal of a Worktree is tested on it. The seven tests with the real model go first, in a commit of their own.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/doubles.el; and the package and its tests as of 3ca501c. What follows was run on 2027-01-01 on a copy of 9754658. Nothing that this task touches differs between the two but citations.

**What the 48 tests of the review and the merge ask of Git.** They take 52 seconds in one process, 39 of them in Git: 11,113 calls through `emacs-as-harness--run-git`, and 1,559 by the tests themselves, 3.8 seconds. Ten commands are 89 of 100 of the calls: `rev-parse` 3,692, `ls-files` 1,986, `config` 1,099, `rev-list` 723, `diff` 486, `write-tree` 481, `add` 410, `symbolic-ref` 407, `diff-tree` 301, and `commit-tree` 293. 843 fail, as they should.

| Group | Tests | Seconds | Calls |
|---|---|---|---|
| removing a Worktree | 6 | 26.4 | 6,270 |
| the review | 21 | 6.7 | 1,540 |
| the merge | 20 | 19.1 | 3,303 |
| no Git: `emacs-as-harness-git-writes-its-words-untranslated` | 1 | 0 | 0 |

`emacs-as-harness-remove-asks-before-work-is-lost` alone takes 21 seconds: 46 rows, each with a repository, a Conversation, and a Worktree of its own, 110 calls a row.

**The kinds of double.**

| Kind | What the trial or the count gave |
|---|---|
| a recording of each call in order, as epic-12.md has it, "Git, by recorded answers" | 11,113 entries, 1.6 MB, before the files Git wrote; 4,965 entries for the one test. Nobody can read that, and one call more in the package changes them all |
| a small Git in memory | 25 commands, among them `merge-tree`, `diff`, and `rev-list` with what it leaves out. epic-12.md keeps it out, "The shared file" |
| one real repository, copied | 6.3 ms a copy, and 9.1 to make it: 0.4 seconds for all 142. What costs is the package's own calls |
| fewer, broader real tests | 30 of the 46 rows in two Worktrees: 2.8 seconds |
| **answers by command** | 35 lines or so, and a table of 25 answers; a removal takes 10 to 25 ms in place of 450 |

This plan takes the last for what our code asks and does, and the one before it for what only Git knows. It puts a table in place of the recordings that epic-12.md names, and the foreman agreed to that.

**How its answers are held true.** The same removal runs on Git and on the double, and the two lists of calls with their answers are compared. In the trial 74 calls stood against 74. The table had been written by hand, and three of its answers were wrong: `check-attr` names a filter `unspecified` for a plain file, after which three more calls come; `diff-index --cached` is not empty for a change that is not staged; and the reflog of HEAD has two entries. The tests on the double had passed with all three.

**What it cannot hold.** That Git does what it is asked; that an option is still passed, unless a test looks at the call: with `--tags` taken out, only a test on real Git failed, and the comparison would not see it either, since both its runs use the same package; what Git writes, but where a test's answer writes it; the environment and the settings Git is given, which lie beneath the seam; and hooks, filters, and the index.

**What was tried** is the double in a shorter form, steps 5 to 7, and the breaks of step 8. Not tried: step 1; the tests of step 3 as a whole; and the comparison of step 4 for other than one state, a changed file with a file left out. The trial printed the differences, and asserted nothing. The six tests took 26.2 seconds, and after the move 0.6 on the double and 3.0 on real Git.

## Settled on 2027-01-01

- The record keeper: the three broad tests of step 5 go to test/acceptance.el, and run with `elk acceptance` alone. Wherever a step below says that they stay in the everyday tests, this holds instead. They are written there from the start, and the seconds of the everyday tests are counted without them.
- The record keeper: the five tests of the merge listed under "The 42 others" go, each with the merge's own plan, the one of the renamed file only once the double compares the whole `merge-tree` call.
- The foreman: answers by command take the place of the recordings. Before step 1, step 3 of the acceptance test of one Conversation also asserts that the server's count of tokens is kept; what else the seven tests with the real model held goes.

## Steps

Three commits: step 1; steps 2 to 4; steps 5 to 9.

1. test/provider-end-to-end-test.el goes, once `elk acceptance` has passed three times as it now stands. (epic-12.md, "User story 3", and "What is given up", "A real model's answers are understood".)
   - Its clause in the Elkfile goes too, in `emacs-as-harness-elk--test-names`.
   - Local Emacs test tool notes, "A real server for the end-to-end tests", and How to write tests here, "A real model gives what the mock does not", name `elk acceptance` in its place. The heading stays.
   - What holds it from now on is under "The tests with the real model", below.

2. test/doubles.el, the double. (Test doubles in Emacs Lisp, "What follows for our tests".)
   - `(doubles-with-git ROWS BODY)` stands in for `emacs-as-harness--run-git`. A row is `(ARGUMENTS . ANSWER)`. The first row whose ARGUMENTS begin the call's answers it; the settings by `-c` before the command are passed over in this, and kept in the list of calls. ANSWER is what Git says, with status 0; or a list of status, output, and errors; or a function of the folder and the arguments that gives either, for what Git would write, or what differs between the Project and the Worktree.
   - A call that no row answers signals an error that names its arguments, and the block fails with it as it ends, also where the package caught it. The package wraps many calls in `ignore-errors`.
   - `vc-git-program` is bound in the block to a name that is no program, so that no call past the seam reaches Git. `emacs-as-harness--refuse-pipes` does nothing in the block.
   - `(doubles-git-calls)` gives the calls so far, in order, each with its folder. `(doubles-git-answer ROW)` puts a row before the others, in the middle of a test. `(doubles-git-id NAME)` gives an object id for a name.
   - `(doubles-call-with-worktree ROWS FUNCTION)` starts a Conversation that is answered, makes the folder and the `.git` of its Worktree and the folder of Git's that belongs to it, and calls FUNCTION with the session_id, the Project, and the Worktree. ROWS stand before `doubles-git-worktree`, the answers for a Worktree in which nothing was changed. Beside that one stand the rows for a changed file, a file left out, a commit on no branch, and a staged file.
   - Nothing else. A command comes into the table with the test that needs it.

3. test/doubles-test.el, five tests, each seen to fail first: the first row that fits answers, and one put before it later; a failure has its status and its words, and `emacs-as-harness--git` signals them; a call without a row fails the block, also within `ignore-errors`; the calls are kept whole, in order; and `vc-git` starts no program.

4. test/acceptance.el, `doubles-git-answers-as-git-does`. (epic-12.md, "The acceptance tests", "the recordings of Git, made anew and compared".)
   - For each of the four kinds of rows of step 2, the same state is made in a real repository. The review and the removal run there and on the double, and each call and its answer is kept.
   - Object ids are numbered in the order they come; the folder and the session_id are given names. The question for the names of filters, `config --get-regexp`, is asked beneath the seam and left out. Nothing else is.
   - The two lists are equal. Where they are not, the table is mended, not the comparison. After the trial these differences were left, and they are the table's: the ids of .gitignore, the text of the diff, the second entry of HEAD's reflog, and what Git says to the second `worktree remove` and to `branch -D`.
   - See it fail with one answer of the table changed. Where a state cannot be made equal without giving the double a mind of its own, stop and tell the foreman.

5. The rows of `emacs-as-harness-remove-asks-before-work-is-lost` that need Git become three tests on real Git. They are written beside the old test, which stays until step 7. (**BR-81: No Worktree with unmerged work is removed without the user's agreement**, Rule and Examples 1 and 4 to 8; **UI-142: The review of a Worktree's changes**, cases 14 and 16; **BR-69: A Worktree's branch goes with it once merged**, Rule.) Each gives the test's own commits a time of their own, a second apart: the review names them by time.
   - `emacs-as-harness-remove-names-what-nothing-else-holds`, one Worktree, not merged. Dropped commits held by a tag, a branch, a remote branch, a Snapshot, and a stash that is not the newest are not named. Named are one that nothing holds, one made on a detached HEAD, one on the reflog of the Worktree's branch alone, a merge of the user's, and one without a parent. Five is the most the review names. Not named either: a deletion committed and taken back, a commit reset with its file kept, a deletion staged with the file there, a file marked to be added, and a file as it was staged. Staged and named: a file changed back, and two deleted. Files marked assume-unchanged, one edited and one deleted, and one marked skip-worktree and edited, are counted: no other test holds this. A copied .env is not left out. Then the branch and the Worktree are gone.
   - `emacs-as-harness-remove-counts-from-the-last-merge`, one Worktree, merged four times. Not named: two commits of one file, then merged, and a commit of the harness's own, dropped. Named: the harness's commit amended and then taken back, a file committed and then removed by a second commit, and a change put back by a commit, the file changed since. Staged before the last two merges and still named: a file, and one where a folder now is.
   - `emacs-as-harness-remove-finds-what-git-put-aside`: `emacs-as-harness-review--put-aside` gives the commit that a `rebase --apply`, a `rebase`, and a `merge`, each with `--autostash`, put aside at a conflict. It runs in a linked worktree of the test's own, without a Conversation. The trial had it in the repository itself.

6. The words of the question, on the double, under the name `emacs-as-harness-remove-asks-before-work-is-lost`. (**UI-133: The question before unmerged work is removed**, its words and cases 1 to 9; **BR-81**, Examples 1 to 3; **BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges**, Examples 3 and 4; **UC-94: Remove a Worktree**, Main success scenario and Success guarantee.)
   - Rows: nothing; one file changed, and two; one and a file left out; a file left out alone; a commit, without and with a file left out; a staged file; no commit of the harness; an `add` that fails, with no review beside the question; a file over the limit; a repository made there; an auto-save file; and a lock file, which is not asked about.
   - Each row asserts the question, whether the review is shown, the reply, and that `worktree remove` and `branch -D` were asked for, in this order.
   - One row more: with a commit in the file `rebase-merge/autostash`, the `rev-list` that looks for lost commits is given that commit. Step 5 shows that it is found; this shows that it is used.

7. Compare the 46 rows of the old test with steps 5 and 6, one by one, and tell the foreman any that has no place. Then the old test goes, and these five move to the double with all their rows and assertions:
   - `emacs-as-harness-remove-keeps-the-worktree`. Where nothing is removed, neither `worktree remove` nor `branch -D` was asked for; where Git fails, `branch -D` was not. (**UC-94**, Extensions 1a to 1c and 2a; **UI-131: The reply once a Worktree is removed, or not**, cases 1 to 4.)
   - `emacs-as-harness-remove-asks-again-where-a-file-changed`: the answers change as the question is open, by `doubles-git-answer`. (**UC-94**, Minimal guarantee.)
   - `emacs-as-harness-remove-takes-folders-that-cannot-be-written`: the answer to `worktree remove` looks at the folders' modes before it deletes them. `find` is the real one until task 14. (**UC-94**, Success guarantee.)
   - `emacs-as-harness-remove-leaves-a-worktree-the-user-locked`: the file `locked` is there, and the calls have one `--force` or two. (**UC-94**, Extension 2a.)
   - `emacs-as-harness-remove-leaves-the-view-in-the-project`. (**UI-173: The view of one Conversation**, "while it has one".)

   That real Git refuses a locked worktree, and removes one whose folders could not be written, was let go by the record keeper on 2026-12-31 (epic-12.md, "What is given up").

8. The breaks, each made before the old tests go and again after. Each fails the tests named. In the trial all did, but for what stands below the table. `asks-before` stands for the test of that name, and so on. All are in emacs-as-harness-review.el, but the two marked.

   | Break | Before | After |
   |---|---|---|
   | `--tags`, `--branches`, `--remotes`, the Snapshots, and the stashes each not looked at, five breaks | asks-before | names-what-nothing-else-holds |
   | the Worktree's own branch not looked at | asks-before | names-what-nothing-else-holds |
   | `--root`, and `--diff-merges=first-parent`, each taken out | asks-before | names-what-nothing-else-holds |
   | `--ita-invisible-in-index` taken out | asks-before | names-what-nothing-else-holds |
   | a staged file named also where the present one is the same | asks-before | names-what-nothing-else-holds |
   | `emacs-as-harness--unmark` not called, in emacs-as-harness.el | asks-before | names-what-nothing-else-holds |
   | the reflogs not read | asks-before, asks-again | names-what-nothing-else-holds, counts-from-the-last-merge |
   | the harness's own commits not passed over | asks-before | counts-from-the-last-merge |
   | a commit named also where the base has its text | asks-before | counts-from-the-last-merge |
   | staged files not put back after a merge | asks-before | counts-from-the-last-merge |
   | what Git put aside not looked at | asks-before | asks-before |
   | staged files never looked for | asks-before, asks-again | asks-before, asks-again, and both on Git |
   | "and the files left out" not said; no base taken for nothing lost; auto-save files not counted | asks-before | asks-before |
   | nothing asked | asks-before, asks-again, keeps, takes-folders | asks-before, asks-again, keeps, and both on Git |
   | asked only once, whatever changed | asks-again | asks-again |
   | `branch -D` not called, in emacs-as-harness.el | asks-before, leaves-a-worktree-the-user-locked | both on Git, and asks-before |
   | a running Conversation not looked for; what is mounted not looked for | keeps | keeps |
   | folders not opened | takes-folders | takes-folders |
   | the lock of a Worktree half made not seen | leaves-a-worktree-the-user-locked | the same, or keeps |
   | the view's folder not set | leaves-the-view | leaves-the-view |

   Not tried: `asks-before` with `branch -D` not called, since the trial did not assert that call there. And each of the three names in `emacs-as-harness-review--put-aside` taken out, which is to fail finds-what-git-put-aside.

9. How to write tests here, "The doubles of the provider and the clock": the names of step 2 in its table, and one example, run. Test doubles in Emacs Lisp, "What follows for our tests", point 5, and "What our code offers to stand in for": answers by command in place of recordings, why, and the three wrong answers that only the comparison showed. Then `elk test`, `elk test-4x`, and `elk acceptance`. Put into the message of the third commit the seconds of the group before and after, run by itself in one process. Where more than 5 are left of the 26, stop and tell the foreman.

## The tests with the real model

| Test | Held from now on by | Lost |
|---|---|---|
| `provider-answers-in-the-transcript` | steps 2 and 3 of the first acceptance test | that the server's count of tokens is read, and a letter beyond ASCII |
| `provider-answers-a-further-message` | step 5; thinking kept, step 3, where the model thinks; never sent, `raw-api-start-keeps-thinking-and-never-sends-it` | that the model is seen to know the earlier message |
| `provider-reads-a-file-and-answers` | step 2 | nothing |
| `provider-answers-two-requests-at-once`, `provider-chosen-from-the-list-answers`, `provider-draws-a-chart-of-given-numbers`, `provider-reads-a-buffer-and-answers` | the doubles, for our own code | let go on 2026-12-31: that a real model calls these Tools as they are described, an answer not in pieces, and two at once |

## The 42 others, for the plans that follow

Each group is a task of its own, 10a and 10b, planned once this one is carried out.

**10a, the review**, 21 tests, 6.7 seconds.
- To the double, 13 tests, 3.6 seconds: `emacs-as-harness-review-` `says-no-changes-and-is-filled-anew`, `keeps-no-undo-…`, `says-where-no-commit-…`, both of `shows-by-its-number-…`, `names-five-ignored-files-…`, `is-left-for-the-field-to-comment`, `goes-to-the-file-…`, `names-an-auto-save-file-…`, `names-the-large-files-…`, `asks-git-once-…`, `names-only-the-ignored-files-…`, and `says-that-it-is-being-prepared`.
- On real Git for now, 8 tests, 3.1 seconds. `shows-every-change-as-one-diff` and `names-a-binary-file-…`: which settings and attributes change a diff. `has-what-the-user-commits-…`: which commit Git finds. `names-the-files-a-filter-rewrites`: which attributes count. `leaves-out-emacs-s-lock-and-auto-save-files`: what `add` leaves out. `takes-no-warning-of-git-…`: what lies beneath the seam. `names-the-ignored-files-that-are-no-copy-…` and `review-fork-and-remove-from-an-artifact`: with the forks, task 13.

**10b, the merge**, 20 tests, 19.1 seconds.
- To the double, 10 tests, 5.9 seconds: `emacs-as-harness-merge-` `shows-again-what-is-not-as-shown`, `shows-again-where-it-is-against-another-commit`, `takes-a-first-line-…`, `is-finished-before-a-quit`, `takes-nothing-from-another-branch`, `takes-a-tabbed-line-…`, and, of a merge given up, `leaves-what-is-written-…`, `puts-back-a-file-by-its-name-alone`, `leaves-what-another-has-written`, and `before-it-writes-…`. The arguments of `merge-tree` and of `merge` are compared whole there.
- `emacs-as-harness-merge-refused-changes-nothing`, 4.0 seconds: 14 of its 17 rows to the double. `ignored`, `assumed`, and `locked` stay on real Git: there Git itself refuses to write over what the user has, and no acceptance test touches that.
- On real Git for now, 3 tests, 2.3 seconds: `makes-one-commit-and-keeps-what-the-user-has`, for the user's staged change and new file; `is-one-plain-commit-whatever-the-user-set`; and `given-up-part-way-…`, for what a merge that stops has written. `is-whole-where-emacs-is-killed`, 4.4 seconds, is task 9's.
- To take out, 5 tests, 2.7 seconds, which the record keeper agreed to on 2027-01-01:

| Test, `emacs-as-harness-merge-…` | Seconds | Reason | Lost |
|---|---|---|---|
| `keeps-all-after-a-conflict` | 0.3 | the conflict and the merge after it are in step 7 of the first acceptance test; on the double the row `conflict` holds that no branch is written | nothing known |
| `takes-nothing-from-outside-a-sparse-checkout` | 0.6 | let go on 2026-12-31 | that a merge takes no file away that a sparse checkout does not show |
| `leaves-a-submodule-s-files` | 0.4 | let go on 2026-12-31 | that `submodule.recurse` does not reach the submodule's files |
| `follows-no-file-the-user-renamed` | 0.3 | let go on 2026-12-31; that `merge.renames=false` is passed is held on the double | that Git then follows no rename |
| `given-up-puts-back-what-attributes-wrote` | 1.0 | let go on 2026-12-31; that .gitattributes is put back first is held on the double | that the line ends come out as they were |

Expected for the 48, in one process: 52 seconds today, 29 after this task, 26 after 10a, and 15 after 10b; 10 once task 9 has the killed Emacs.

## Known, and left

- No everyday test is taken out by this task: the rows of one are divided among four.
- epic-12.md expects task 10 to save 88 of 93 seconds. The 93 were measured on 2026-12-31; today it is 52.
- `find` still runs in each removal, 1 ms, until task 14.
