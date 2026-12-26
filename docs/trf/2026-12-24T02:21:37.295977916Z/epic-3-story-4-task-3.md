---
carried-out: 9906b8d
---

What the second review of removing a Worktree found (37bbb1a and 372987f). It is given to the user once steps 1, 2 and 3 are in. The reviewer's trials: `rev-e3s4b/lab` under the scratchpad (a5.el and b5.el for 1, a2.el for 2, b4.el for 3, tty.el for 6, mutants.py and m3.py for 7). Line numbers are of emacs-as-harness-review.el at 372987f. Each step begins with its row in a table of tests there is, seen to fail.

1. Work Git put aside for a rebase or a merge counts: the commits that rebase-merge/autostash, rebase-apply/autostash and MERGE_AUTOSTASH name, each by `git rev-parse --git-path`, are among the tips of the commits that may be lost (354-361). (**UC-94: Remove a Worktree**, Minimal guarantee; **BR-81: No Worktree with unmerged work is removed without the user's agreement**, Rule.)
2. The harness's own commits are known by their committer, as `--last-own-commit` does it, and not by their message (371). Rows: a merge, then `git commit --amend --no-edit` and `git reset --hard HEAD@{1}`; and a Worktree with the harness's own commits alone, which raises no question. (**BR-81**, Rule and Example 5.)
3. A merge from the review leaves the staged version of a file in the Worktree's index where neither the present file nor what is merged holds it (920, `read-tree --reset`), so that the removal names it. Look first for the least way; if it takes more than a few lines, stop and report. (**BR-17: User source state changes only by a change the user approved**, Rule; **BR-81**, Rule.)
4. A file marked with `git add -N` is no staged work: `--ita-invisible-in-index` (401). (**BR-81**, Rule.)
5. The review's diff gets `GIT_ATTR_NOSYSTEM=1` and `core.bigFileThreshold=512m`. (**UI-137: The review of a Worktree's changes**, case 13.)
6. `jit-lock-defer-time` is nil in the review's Buffer (290). (**UI-137**, first paragraph.)
7. Rows for the guards no test holds, those that would lose work first: merges made by the user (`--diff-merges=first-parent`), commits without a parent (`--root`), a staged version changed while the question is open; a commit held by another branch, a remote branch, a Snapshot; staged deletions; a file both changed and staged counted once; a commit's version that the base or the present files hold; a deletion alone; a staged version equal to the present file; the own branch's reflog. (**BR-81**, Rule; **UI-133: The question before unmerged work is removed**, cases 7 and 9.)

## Known, and left

- A fork that deletes an ignored file its source had added by `git add -f` is asked about, though a Snapshot holds the file. It errs on the safe side.
- A file marked skip-worktree and then deleted is not seen, as it cannot be told from a sparse checkout; nothing of the user's text is lost.
- Where it cannot be told what is lost, what changes while the question is open is not asked about again.
- `info/attributes` in the user's own repository can have a text file named as binary in the review.
- A staged version a merge left in the index is asked about at each removal until it is unstaged there. (**BR-81**, Rule.)
- After a merge where a file marked assume-unchanged or skip-worktree was changed in the Worktree, the index is not brought up to date, and a removal asks though all is merged. Nothing is lost; it takes a mark set by hand. (**BR-81**, Example 1.)
