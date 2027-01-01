---
carried-out: 3d037e8 741db50
reviewed: 3d037e8
---

The tests of a merge that Git gives up part way stay on real Git, and do not go to `doubles-with-git`: the gain would be small beside the work. Three of the seven become part of a test that makes the same repository already, or go. That takes one short commit, and the test file gets 57 lines shorter.

## What was looked at first

epic-12-story-3-task-10b.md, "For the record keeper, and for 10c"; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/doubles.el; and the merge and its tests as of 2c10d73. Everything below ran on a copy of that revision on 2027-01-01.

**Why not the double.** The seven take 5.5 seconds of the 409 that all everyday tests take, added up. On the double they would need rows for `diff-tree` and `diff-index` of the merge, `cat-file`, `reset`, and `restore`, a `merge` that stops part way, and states for each in the comparison with Git. What these tests hold is what Git wrote, and that the user's own files are left. The double would only repeat what we told it of that, so most would have to stay on Git all the same. After this plan 3.4 seconds are left. Of these, only `leaves-what-is-written-as-it-puts-back`, 0.7, is about the order of our own looks, and it is about the user's files.

**What was tried.** The steps below, all of them, but for the whole of `elk test`; 25 breaks, each with the old tests and the new. 21 of them ran with a third folder in step 1, for `removes`, which was then left out; the four about order and about what was written during the merge ran again without it. Not tried: any of these tests on the double.

## The tests and their seconds

The middle one of three runs, the seven by themselves in one process.

| Test, `emacs-as-harness-merge-…` | Now | Then |
|---|---|---|
| `given-up-part-way-leaves-the-project-as-it-was` | 1.31 | 1.39 |
| `takes-a-tabbed-line-for-a-file-only-after-git-s-words` | 0.48 | in the one above |
| `given-up-puts-back-a-file-by-its-name-alone` | 0.51 | in the one above |
| `given-up-puts-back-what-attributes-wrote` | 1.04 | out, as agreed; what is kept of it is in the one above |
| `given-up-leaves-what-another-has-written` | 1.10 | 1.02, as it is |
| `given-up-leaves-what-is-written-as-it-puts-back` | 0.70 | 0.66, as it is |
| `given-up-before-it-writes-takes-nothing` | 0.31 | 0.31, as it is |
| **All** | **5.5** | **3.4** |

`emacs-as-harness-merge-…` as a whole goes from 12.6 to 10.6 seconds. `elk test-4x` gains about half a second.

## Steps

One commit. Only test/emacs-as-harness-review-test.el changes, and How to write tests here.

1. `given-up-part-way-leaves-the-project-as-it-was`, its second merge, the one that meets `refs/heads/main.lock`. (**UC-116: Merge a Worktree's changes into the project**, Minimal guarantee; **BR-17: User source state changes only by a change the user approved**, Rule.)
   - The Project also has `a[1].txt` and `a1.txt`. The Worktree changes the first. The user then stages one text in `a1.txt` and writes another, after the Worktree is made.
   - It also has `p/-a.txt`, `q/-a.txt`, and `q/.gitattributes`, which sets nothing for .txt. The Worktree changes both files, and both folders get a .gitattributes with `*.txt text eol=lf`: new in `p`, changed in `q`. The repository has `core.autocrlf`, so a file put back while that is still there comes back with LF in place of CRLF. `-a.txt` stands before `.gitattributes` in Git's order, which is what makes the order count.
   - `review-test--project` names these four files too.
   - A comment above each of the two says what it is for.

2. The same test, its third merge, the one whose filter fails. (**UI-120: The reply to a merge**, cases 2 and 3.)
   - Its smudge filter becomes that of `takes-a-tabbed-line-…`, which prints a line that begins with a tab.
   - The reply is asserted, as there: it begins "Not merged: error: external filter".
   - `review-test--filter` has no other user, and goes.

3. Before the old tests go, make each break of the table below and see the new test fail. Then `takes-a-tabbed-line-…`, `by-its-name-alone`, and `what-attributes-wrote` go, and each break is made again.

   | Old test | Its assertions | Place |
   |---|---|---|
   | `part-way`, 1, 2, and 3 | the reply, the Project as before, the Buffer, for 1 and 2; the Project, for 3 | the same |
   | `takes-a-tabbed-line` | the reply begins with Git's words | step 2, the third merge |
   | | the Project as before | the same merge |
   | `by-its-name-alone` | the user's file of a like name keeps its staged and its later change | step 1, the second merge: "the files and the index are put back" |
   | `what-attributes-wrote`, `brings` | the Project as before | step 1, folder `p` |
   | `what-attributes-wrote`, `changes` | the same | step 1, folder `q` |
   | `what-attributes-wrote`, `removes` | the same | none: let go. No break was found that it alone fails |
   | the three others | | as they are |

4. How to write tests here, "Fewer tests, by less code", one lesson: *do* add a case as one more file in a repository that a test makes already, where it meets the same failure; what costs is the repository, its Conversation, and its Worktree, 0.3 to 0.5 seconds, not the file. *Do* see its own break fail there. Then `elk test` and `elk test-4x`. `elk acceptance` is not needed: nothing passed to Git changes. The message of the commit has the seconds before and after.

## The breaks

All are in emacs-as-harness-review.el, in `emacs-as-harness-review--put-back`, `--holds-p`, `--mode`, and `--fast-forward`. "Before" and "after" are what failed in the trial.

| Break | Before | After |
|---|---|---|
| nothing put back | all but `before-it-writes` | `part-way`, `leaves-what-is-written`, `leaves-what-another` |
| the files not sorted before they are put back | the same | the same |
| the index not reset | `part-way`, `attributes`, `by-its-name-alone` | `part-way` |
| `--literal-pathspecs` taken from `reset`; from `restore` | `by-its-name-alone` | `part-way` |
| .gitattributes not put back before the other files | `attributes` | `part-way` |
| new files not taken away first | `part-way`, `attributes` | `part-way` |
| the index reset after the files are put back | none | `part-way` |
| a tabbed line taken for a file wherever it stands | `takes-a-tabbed-line` | `part-way` |
| what Git says not told | `part-way`, `takes-a-tabbed-line`, `before-it-writes` | `part-way`, `before-it-writes` |
| compared with the blob without its filters | `part-way`, `attributes` | `part-way` |
| a link compared as a file; folders left empty | `part-way` | `part-way` |
| new files not deleted | `part-way`, `attributes` | `part-way` |
| a file taken away not put back | `part-way`, `takes-a-tabbed-line`, `attributes` | `part-way` |
| the contents not compared; the mode not compared; a folder reached through a link; a branch that moved not looked at; Buffers not shown anew | `leaves-what-another` | the same |
| a file not looked at again before it is put back | `leaves-what-is-written` | the same |
| neither of the two looks at whether a file was written during the merge | `before-it-writes` | the same |

- Of those two looks, either one taken out alone fails no test, before or after: each covers for the other.
- The files Git names not read fails none of these tests. It is held by `refused-changes-nothing` and `refused-keeps-what-the-user-has`.

## What is lost

- The case of a merge that takes a .gitattributes away, and the line ends under `eol=crlf` without `core.autocrlf`. The record keeper agreed on 2027-01-01 that the whole test may go; most of it is kept, since it costs nothing.
- `part-way` says less well which of its files failed: the two states are compared whole, and the output shows both.
- Nothing that holds the user's own files against real Git leaves the everyday tests.

## Where the time is now

One run of all 1062 everyday tests in two processes on 2027-01-01, other work going on beside it: 206 and 219 seconds, all passed. The seconds are of the 1044 tests whose line in the output could be read, 409 in all.

| Test file | Tests | Seconds |
|---|---|---|
| emacs-as-harness-try-test.el, bubblewrap | 52 | 90 |
| emacs-as-harness-command-test.el, bubblewrap | 33 | 87 |
| emacs-as-harness-views-test.el | 239 | 64 |
| emacs-as-harness-worktree-test.el, Git | 67 | 50 |
| emacs-as-harness-test.el | 235 | 37 |
| emacs-as-harness-review-test.el, Git | 52 | 29 |
| raw-api-request-test.el | 77 | 28 |
| raw-api-start-test.el | 194 | 19 |
| the three others | 95 | 5 |

Twenty tests are 161 of the 409 seconds. Of the tasks of epic-12.md that are left:

| Task | Seconds there now | Work |
|---|---|---|
| 9, the merge where Emacs is killed | 5, one test | S. It is the fourth acceptance test already, agreed to on 2026-12-31: it moves |
| 15, the tests that work long | 38 in its five tests; 48 with `views-show-a-long-extension-whole-with-its-escapes-and-marks`, 10.5, which is like them | S. No double, and nothing real is given up: 60 Conversations for one rule of point, a response cut at every byte and split at every length, and a text of 504 lines paged through by the key |
| 11, the double for programs, and trying an Extension | 90 | M |
| 12, commands | 87; three tests are 40 of them: `filters-run-confined`, `a-check-that-could-not-be-made-…`, `a-quit-ends-a-check-…` | M, and needs the double of 11 |
| 13, Worktrees, Snapshots, and forks | 50 and more | M, two commits |
| 14, Git, grep, and a separate Emacs | part of 37 | M |
| 7, 8, 16 | nothing, 4 or so, and little | S |

**Recommended next: 9 and 15 together**, which may take away some 35 seconds for the least work, then 11, then 12. The 35 is a guess from how many of the cases could go; which ones a record asks for is looked at in the plan. Task 11 then opens the 177 seconds of bubblewrap, 43 of 100 of all.

## For the record keeper

1. Do the four tests of a merge given up stay on real Git in the everyday tests, 3.4 seconds? Recommended: yes. They hold the user's own files, and the rest of the suite has far more to gain. Until they say otherwise, they stay.
2. Is task 15, with the long Extension added to it, taken before 11? Recommended: yes, and task 9 with it.
