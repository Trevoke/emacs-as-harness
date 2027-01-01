---
carried-out: 56349e7 bfba0bb 1d58b97
reviewed: bfba0bb
---

The tests of a merge that is made, refused, or shown again go from real Git to `doubles-with-git`, and four of the five that the record keeper let go are taken out. The tests of a merge that Git gives up part way stay as they are, and are the next plan's, 10c. What the user has in the Project is held against real Git in the everyday tests after this task as before it, but for a conflict and for a revert, am, or rebase begun there: those go to the comparison in `elk acceptance`.

## What was looked at first

epic-12-story-3-task-10.md, "Settled on 2027-01-01" and "The 42 others, for the plans that follow"; epic-12-story-3-task-10a.md; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/doubles.el, test/acceptance.el, and the tests of the merge as of 1866737. The trial ran on a copy of that revision on 2027-01-01.

**What was tried.** The table of step 1; 14 states of step 2, each merged on Git and on the double; every test of step 3 and the test of step 4, in a shorter form; and 40 breaks, each with the old tests and the new. Most breaks ran before the last changes to the double, a folder refused and the faults for a wrong folder or name made narrower; those these touch ran again. Not tried: the test and the faults that step 1 adds to test/doubles-test.el, the states as part of `doubles-git-answers-as-git-does`, `elk acceptance` as a whole, and anything of 10c.

**What it showed.**

- A review and a merge ask Git 76 things, in one order on both. In all 14 states the calls, the answers, the reply, and the files the merge wrote were the same, once two faults were mended, both below.
- *One answer was wrong in the table.* `rev-parse -q --verify` gave the Worktree's commit in the Project too. Nothing had asked there before.
- *The double wrote over nothing, but did not know a folder.* Where the user has a folder in place of a new file, Git refuses with words of its own, and the table had none.
- **Of the refusals that name the user's files, three are Git's own and not ours:** a file Git ignores, one marked assume-unchanged, and a folder in place of a new file. `status` names none of these as a file of the merge. The plan of task 10 counted the folder among those for the double.
- `vc-git--cmds-in-progress` asks Git past the seam, through `vc-git--run-command-string`. Without step 1 a merge on the double ends with "Searching for program".
- Every break that failed an old test failed a new one, or one that stays. Five failed none of the old and fail the new.

**Why it is split.** A merge given up part way asks seven things more, and puts files back by their times, modes, and links. That is a table of its own, and its tests are about the user's files. It was not tried.

## How the double changes files in the Project

The Project on the double is a real folder with a few small files. The test says what each file of the merge holds before and after, and the row of `merge` does what Git does with that, and no more:

- where a file in the folder has another text than "before", or a folder is in its place, it writes nothing, and refuses with Git's status and words, naming each;
- otherwise it writes or deletes the files named, and nothing else.

It works out no merge, knows no index, and does not know what is staged, ignored, or marked. So it shows that our code asks for the merge only when it should, and reads the answer rightly. That Git keeps what the user has, it cannot show: step 4 and the tests that stay do.

## The tests and their seconds

The middle one of three runs, the group by itself in one process.

| Test, `emacs-as-harness-merge-…` | Now, on Git | Then |
|---|---|---|
| `refused-changes-nothing` | 4.01 | 0.44 on the double |
| `refused-keeps-what-the-user-has`, new, from ten rows of the one above | | 0.54 on Git, in one repository |
| `shows-again-what-is-not-as-shown` | 1.31 | 0.08 |
| `tells-its-reply-last` | 0.88 | 0.06 |
| `takes-nothing-from-another-branch` | 0.86 | 0.07 |
| `is-finished-before-a-quit` | 0.40 | 0.08 |
| `takes-a-first-line-longer-than-an-argument` | 0.34 | 0.04 |
| `shows-again-where-it-is-against-another-commit` | 0.25 | 0.02 |
| **The 7 that move** | **8.0** | **1.3, of which 0.5 on Git** |
| `takes-nothing-from-outside-a-sparse-checkout` | 0.64 | out |
| `leaves-a-submodule-s-files` | 0.39 | out |
| `keeps-all-after-a-conflict` | 0.31 | out |
| `follows-no-file-the-user-renamed` | 0.24 | out |

The group takes 20.6 seconds now, and is to take 12.3. Of these, 4.4 are the killed Emacs, task 9, and 5.5 the merges given up, 10c. `elk acceptance` takes about 4 seconds more.

## Steps

Two commits: steps 1 and 2; steps 3 to 6. No file of the package changes.

1. test/doubles.el. (Test doubles in Emacs Lisp, "What follows for our tests", point 5; Git snapshots of a working tree, "What a fast-forward keeps of the user's".)
   - A row that begins with `"-c"` is compared with the whole call, settings included. Others pass over the settings, as now.
   - In the block, `emacs-as-harness--call-with-git` calls its function in the folder given and asks for no filters, and `vc-git--run-command-string` is answered by the rows. Both are seen to start no program.
   - It faults, beside what it does now: `read-tree`, `update-index`, or `update-ref HEAD` outside a Worktree; `status`, `merge-tree`, or `merge` in one; and a `commit-tree` with the message "The files as they were" that is not in the harness's name, or any other that is. Each of the three is seen to fail a block in `doubles-fail-the-block-where-git-would-refuse-a-call`. (**ADR-10: Let the harness, not a model's command, write to Git**, Decision.)
   - In `doubles-git-worktree`: the commit checked out is "base" in the Worktree and "project" in the Project, for `rev-parse -q --verify` with any name, since the removal asks for a branch so, and for `rev-parse --verify HEAD`. New rows: `rev-parse --git-dir`, and `symbolic-ref -q HEAD` by folder.
   - `(doubles-git-merge-row FILE...)`, as under "How the double changes files in the Project". A FILE is a name, its text before, and its text after, nil for none. Its ARGUMENTS are the whole call, `core.quotePath=false` and every option with it.
   - `(doubles-git-commit-row FUNCTION)`, the user's commit: it calls FUNCTION with the message in the file of `-F`, read as UTF-8.
   - `doubles-git-mergeable`, before `doubles-git-worktree`: `doubles-git-changed`, and what merging it asks, the Project having one commit more. The merged tree is a name of its own, neither the Worktree's nor the Project's. `merge-tree` is the whole call, `merge.renames=false` and the three commits with it. `update-ref` moves the Worktree's branch: from then on the rows are those of a Worktree just merged.
   - `doubles-call-with-worktree` takes the first message as a third argument, and so does `review-test--on-double`.
   - test/doubles-test.el, one test more: the row of the merge writes, deletes, and refuses for a changed file, a new one, and a folder, and then has written nothing.

2. test/acceptance.el, 14 states in `doubles-git-answers-as-git-does`. No new test. (epic-12.md, "The acceptance tests".)
   - The comparison takes what is done after the review: the removal, or the merge. What `vc-git--run-command-string` is asked is kept as a call too. `acceptance-named` names the file of the message. The `user.` settings are taken out of the answer to `config --list`, since the table has none: the trial passed over that one answer, in the Worktree, altogether.
   - After the calls, the files of the Project that the merge changed are compared, with their texts. In every state but the first there are none.
   - The states: merged, where the Project gets its commit between the review and the merge; a conflict; a.txt changed and new.txt untracked; a.txt staged; a.txt deleted, b.txt changed and c.txt untracked; a.txt marked assume-unchanged and new.txt ignored; a folder new.txt with a file in it; no name for the user; no commit in the Project; no branch checked out there; a revert, an am, and a rebase begun there; the Worktree on another branch. They took 0.20 to 0.42 seconds each, 3.9 in all.
   - .gitignore in the Project is the place to ignore new.txt: .git/info/exclude holds in the Worktree too, and the file is then not in the merge.
   - See it fail for the first state, the conflict, and the folder, with one answer of each changed.

3. The seven tests move to the double, under their names, with their citations. Their fixture is `review-test--on-double` with `doubles-git-mergeable`, and the files a.txt and b.txt in the Project. "As before" is the files and the Buffers of the Project, and that Git was not asked for the user's commit, `merge`, `update-ref`, `read-tree`, `reset`, or `restore`. (**UC-93: Merge a Worktree's changes into the project**; **UI-120: The reply to a merge**; **UI-182: The review of a Worktree's changes**.)
   - `refused-changes-nothing`: rows `changed`, `staged`, `deleted`, `untracked`, `unsaved`, `unsaved-new`, `conflict` with two files, `no-name`, `no-branch`, `no-commit`, `revert`, `am`, `rebase`; new, `merge`, `cherry-pick`, and `bisect`, which UI-120, case 5, names and no test had. Row `git`: `status` names nothing, and Git refuses for a.txt and new.txt; row `folder` the same for a folder. In these two the user's commit and `merge` were asked for, and no more. Row `others`: the user has other files changed and untracked. It is merged, a Buffer of a.txt shows the new text, and the four calls that write come in their order. (**BR-73: A Buffer that visits a file the model edits shows the new text**, Example 3.)
   - `shows-again-what-is-not-as-shown`: the first case in a block of its own, since a third tree comes with it.
   - `takes-a-first-line-…`: the message, by `doubles-git-commit-row`, is the whole line and a line end.
   - `is-finished-before-a-quit`, `shows-again-where-it-is-against-another-commit`: as they are.
   - `takes-nothing-from-another-branch`: the four branches, and the first again where the merged tree is the Project's. "fresh" and "try-again" are one answer to our code: one of them goes.
   - `tells-its-reply-last`: a block for each of the three.
   - No test here asserts the words where a merge would make a Git repository. They are still open, and stand in `emacs-as-harness-nothing-is-merged-that-would-make-a-repository` alone.

4. New, on real Git in the everyday tests: `emacs-as-harness-merge-refused-keeps-what-the-user-has`, in test/emacs-as-harness-review-test.el. One repository and one Worktree, which changes nine files. Each time the reply is asserted, and that `review-test--user-state` is as before. (**BR-17: User source state changes only by a change the user approved**, Rule; **UC-93**, Extension 3b and Minimal guarantee; **UI-120**, cases 2 and 3.)
   - First: a file changed, one staged, one deleted, one untracked, and two with unsaved text, of which one is not on the disk. All six are named.
   - Then those are put right, and left are a file marked assume-unchanged, one ignored, and a folder in place of a new file. Git itself refuses, and all three are named.
   - Then .git/index.lock is there beside them: "Not merged: error: Unable to create …". The state is taken with the lock away.

5. Compare the places below with the code, one by one, and tell the foreman any that has none. Then the old tests go, and with them the four that the record keeper agreed to on 2027-01-01. The one of the renamed file goes only once step 2 has passed, since that compares the whole `merge-tree` call.

   | Old test | Its assertions | Place |
   |---|---|---|
   | `refused`: `changed`, `staged`, `deleted`, `untracked`, `unsaved`, `unsaved-new` | the reply; the Project, Buffers, and review as before | the same rows on the double; the Project and Buffers on Git, step 4 |
   | `refused`: `ignored`, `assumed`, `folder`, `locked` | the same | step 4; the first three also as rows `git` and `folder`, and in step 2 |
   | `refused`: `conflict` | the same | the same row; on Git, step 2, and step 7 of the first acceptance test |
   | `refused`: the seven others | the same | the same rows; on Git, step 2 |
   | `shows-again-what` | a file changed; another branch; the text changed; the branch moved on; nothing to merge; no commit of the harness | the same test, all six. The fourth is also the first state of step 2 |
   | `shows-again-where` | nothing told, the Project as before, "No changes." | the same |
   | `takes-a-first-line` | told; the whole line | the same, both |
   | `is-finished-before-a-quit` | the quit, the file, the review | the same, all three |
   | `takes-nothing-from-another-branch` | the branch named; nothing merged or committed | the same, both |
   | `tells-its-reply-last` | the order, three times; the commit made | the same. The commit by the calls that write |
   | `keeps-all-after-a-conflict` | all of it is still there | row `conflict`: no `update-ref` and no `read-tree` |
   | `follows-no-file` | the conflict named, the Project as before | the row of `merge-tree`, for the setting |
   | sparse checkout, submodule | | let go |

6. The breaks, each before the old tests go and again after. All are in emacs-as-harness-review.el. "Any merge" is every new test on the double that merges: `refused`, `shows-again-what`, `takes-a-first-line`, `is-finished`, `tells-its-reply-last`.

   | Break | Before | After |
   |---|---|---|
   | `merge.renames=false` taken out | `follows-no-file` | any merge |
   | `--merge-base=` of another commit | `refused`, `keeps-all`, `follows-no-file` | any merge |
   | `--no-overwrite-ignore` taken out | `refused` | any merge, and step 4 |
   | `--ff-only`, `--no-autostash`, `--no-squash`, `--no-verify-signatures`, each taken out | `is-one-plain-commit` | the same, and any merge |
   | what is begun, no branch, no commit, each not looked for | `refused` | `refused` |
   | `status` not heeded; Buffers not looked at | `refused` | `refused`, step 4 |
   | every file of `status` refused for | `refused`, `makes-one-commit`, two more | `refused`, step 4, `makes-one-commit` |
   | Git's words for files not read; those for a folder not read | `refused` | `refused`, step 4 |
   | a conflict told as an error | `refused`, `follows-no-file` | `refused` |
   | the Worktree's branch not looked at | `takes-nothing-from-another-branch` | the same |
   | the tree, the branch, or the tick not compared | `shows-again-what` | the same |
   | the commit the review is against not compared | `shows-again-where` | the same |
   | nothing shown again | both of `shows-again` | the same |
   | another message; the message given by `-m` | `takes-a-first-line` | the same |
   | the harness's last commit looked for in the Project | nearly all | any merge, step 4 |
   | the user's commit in the harness's name; over another parent | `makes-one-commit`, `shows-again-what` | the same, and any merge |
   | `update-ref` left out, or asked in the Project | `makes-one-commit`, `shows-again-what`, `is-finished`, `tells-its-reply-last` | the same |
   | `read-tree` left out | the sparse checkout alone | `refused`, `is-finished`, `tells-its-reply-last` |
   | Buffers not shown anew | `makes-one-commit` | the same, and `refused` |
   | a quit let in | `is-finished` | the same |
   | the reply before the review; an error of the review not caught | `tells-its-reply-last` | the same |
   | the refusal for a repository not called | `nothing-is-merged-that-would-make-a-repository` | the same |

   Five failed no old test, and fail the new: `--untracked-files=all` taken out; the message not written in UTF-8; the files to write taken against the base; the Worktree's tree committed in place of the merged one; `core.quotePath=false` taken from `merge`. Run each Emacs with `</dev/null`.

   Then How to write tests here, "The doubles of the provider and the clock": the new names in its table, and two lessons. *Do* begin a row with `-c` where a setting changes what Git does. *Do* ask of a refusal whether it is ours or Git's: on the double Git's is only our reading of its words. Then `elk test`, `elk test-4x`, and `elk acceptance`. The message of the second commit has the seconds of the group before and after. Where more than 13.5 are left of the 20.6, stop and tell the foreman.

## What the user has in the Project, and where each stands

| What a merge is not to lose | Held against real Git today by | After this task |
|---|---|---|
| a change, a staged change, a deletion, and a new file, to a file of the merge | `refused` | step 4, everyday |
| a file ignored, one marked assume-unchanged, a folder in place of a file | `refused` | step 4, everyday |
| unsaved text | `refused` | step 4, everyday |
| a change, a staged change, a new file, and unsaved text, to other files | `makes-one-commit-and-keeps-what-the-user-has` | the same, everyday |
| a staged change, whatever the user's settings | `is-one-plain-commit-whatever-the-user-set` | the same, everyday |
| a file of a like name, staged and changed, as a merge is put back | `given-up-puts-back-a-file-by-its-name-alone` | the same, everyday; 10c |
| what another writes while Git merges or puts back | `given-up-leaves-what-another-has-written`, `given-up-leaves-what-is-written-as-it-puts-back` | the same, everyday; 10c |
| files that hold the very text of the merge | `given-up-before-it-writes-takes-nothing` | the same, everyday; 10c |
| a conflict, or a revert, am, or rebase begun | `refused` | step 2, and for the conflict also the first acceptance test: `elk acceptance` alone |

The last row is the one that leaves the everyday tests. There our code refuses before it asks Git to write anything, and the double shows that it does.

## What no everyday test checks any more

| What | Held from now on by |
|---|---|
| that Git names a conflict, and then has written nothing | step 2, and the first acceptance test |
| that Git refuses a commit without a name, in these words | step 2 |
| that Git leaves the files Emacs looks for where a revert, an am, or a rebase is begun | step 2. For a merge, a cherry-pick, and a bisect nothing did, and nothing does |
| that Git takes a message of 140,000 characters from a file | nothing. That it is given in a file, and whole, is held on the double |
| that Git follows no rename with the setting given; that a merge takes away no file outside a sparse checkout, nor changes a submodule's files | nothing: let go on 2026-12-31 |

## For the record keeper, and for 10c

Nothing below is done in this task.

**10c, the merges given up**, 7 tests, 5.5 seconds. It can come down to about 2 on Git without loss, but for what is named. Not tried.
- `given-up-part-way-leaves-the-project-as-it-was`, 1.4 seconds, stays on Git, and takes in the file of a like name, 0.6, what another writes during the merge, 0.9, and the file that holds the merge's text, 0.3: each is another file in a repository it makes already, or one more try there.
- To the double: `takes-a-tabbed-line-…`, 0.5, and `leaves-what-is-written-as-it-puts-back`, 0.7, which is about the order of our own looks. The second is about the user's files: it is shown to the record keeper first.
- Out, as agreed: `given-up-puts-back-what-attributes-wrote`, 1.1, once the order of putting back is held on the double.

**What could go to `elk acceptance`.** Recommended, once 10c is carried out: all four that are then left on Git.

| Test, `emacs-as-harness-merge-…` | Seconds | Lost for the everyday tests |
|---|---|---|
| `makes-one-commit-and-keeps-what-the-user-has` | 0.75 | that Git keeps the user's other changes, and that its commit is theirs by name |
| `refused-keeps-what-the-user-has` | 0.54 | that Git refuses for an ignored or marked file, and a folder |
| `is-one-plain-commit-whatever-the-user-set` | 0.36 | that the options do what they are passed for, and no hook runs |
| `given-up-part-way-leaves-the-project-as-it-was` | 1.4 or more | that what Git wrote is put back, and the user's files left |

For it: our calls are held whole on the double, so a change to one fails an everyday test at once, and its builder runs `elk acceptance`. Against it: a mistake in a changed call would then be seen only there, and the record keeper was told that these stay on real Git. Until they say otherwise, all four stay in the everyday tests.
