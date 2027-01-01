---
carried-out: cb60ebc
---

`emacs-as-harness-merge-is-whole-where-emacs-is-killed` goes from the everyday tests to test/acceptance.el. It is the same test, by the same name, and not a new one. What only it held of our own code, a merge that is made already, gets a small test on the double in its place.

## What was looked at first

epic-12.md, "The acceptance tests"; epic-12-story-1-task-6.md, step 3, which moved eight others; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; test/doubles.el and the helpers of test/acceptance.el. The record keeper agreed on 2026-12-31 that this test is one of the acceptance tests.

It takes 4.5 seconds. Three are the filter's `sleep 1`, once for each of three files: that is the time in which Emacs is killed. It stays as it is, since `elk acceptance` is not in a hurry.

**What was tried**, on a copy of 8c875d1 on 2027-01-01: the steps below, and both breaks. The moved test ran by itself, with the folders `elk acceptance` would give it, not by `elk acceptance`, which needs the real model.

## Steps

One commit.

1. test/acceptance.el, at its end: the test, with `:tags (acceptance)` and its citations. (**UC-116: Merge a Worktree's changes into the project**, Minimal guarantee and Success guarantee; Git snapshots of a working tree, "A merge goes on where Emacs is killed".)
   - It is made on `acceptance-call-with-worktree`, `acceptance-write`, `acceptance-wait`, `acceptance-review`, and `acceptance-merge`, which are there. No helper is copied or added.
   - The same stay: the three files, the slow filter, the separate Emacs that merges, SIGTERM once a.txt is written, and both assertions with all they compare.
   - *Do* read each of the three files by its name, and take one that is not there for nil. Git takes a file away before it writes it, so a list of the files made first and read after fails now and then: it did in the trial.
   - *Do* let the wait for the commit pass without an error where none comes, so that the assertion after it says what was left.

2. test/emacs-as-harness-review-test.el: the test goes. `review-test--wait` and `review-test--head` have other users, and stay. In its place, on the double, `emacs-as-harness-merge-makes-no-second-commit`, ten lines. (**UC-116: Merge a Worktree's changes into the project**, Success guarantee.)
   - `review-test--merge-on-double`, with one row before the others: `doubles-git-names-row` for "project" and "merged" and no file, since the branch has the changes already.
   - It asserts the reply "Merged into main." and that `review-test--writes` are "update-ref" and "read-tree": the Worktree is told, and nothing is committed or merged in the Project.

3. See both fail, each break taken out again. (How to write tests here, "Seeing a test fail".)

   | Break | Before | After |
   |---|---|---|
   | `emacs-as-harness--run-git` has both outputs of Git go to a Buffer | the old one alone, of 22 tests of a merge | the moved one: its first assertion |
   | `emacs-as-harness-review--put` commits also where `written` is nil | the old one alone, of 22 tests of a merge | the moved one, its second assertion, and the new one |

4. Run `elk test`, `elk test-4x`, and `elk acceptance`, which then says one test more. In epic-12.md nothing changes.

## What is lost

No everyday test notices any more if Git's output goes to a Buffer, so that Git dies with Emacs. No double can show it. The next run of `elk acceptance` does; epic-12.md says who runs it, and a task that changes `emacs-as-harness--run-git` is one of those.
