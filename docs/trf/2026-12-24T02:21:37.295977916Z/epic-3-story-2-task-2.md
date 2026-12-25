---
carried-out: 5da5955
---

Questions 21 to 27 are settled as recommended, in TRF-74. It is begun once epic-3-story-2-task-4.md is carried out; the review it merges is in `emacs-as-harness-review.el`, where `emacs-as-harness-review-merge` now says 'Merging is not built yet.'; the steps are written for the answers recommended there. It rests on `docs/knowledge-base/git-snapshots.org`, "Merging only what changed since a commit the Worktree began with", "What a fast-forward keeps of the user's", and "A merge goes on where Emacs is killed". The tests follow `docs/knowledge-base/writing-tests.org`.

Up to step 6 nothing of the user's is touched: what Git makes until then is objects no branch names. Step 6 is one command of Git's, which looks at everything before it writes. Step 7 is in the Worktree.

1. C-c C-c in the review. Where `emacs-as-harness-review--tree` is nil, as where no commit of the harness is found, or the review says 'No changes.', it does nothing. It shows the review again and merges nothing where one of these is another than the review keeps; a branch that has only moved on is no reason. (**UC-78: Merge a Worktree's changes into the project**, Extension 2b, and interest i1; question 23.)
   - `buffer-chars-modified-tick` and `emacs-as-harness-review--tick`: undo and some keys of diff-mode change the text though the Buffer is read-only.
   - `emacs-as-harness--write-tree` of the Worktree and `emacs-as-harness-review--tree`.
   - The Project's branch and `emacs-as-harness-review--branch`.
   - What the review is against is found as `emacs-as-harness-review` finds it; let both ask one function.

2. Stop, with question 22's words, where the Project has no branch checked out, has no commit, or `vc-git--cmds-in-progress` names something begun: Git itself stops for a merge and a cherry-pick, but goes on in the middle of a revert or `git am`. (Question 22; **UI-120: The reply to a merge**.)

3. Stop where the user has changes of their own to a file the review names. (**UC-78**, Extension 3b; **UI-120**, case 2; **BR-17: User source state changes only by a change the user approved**, Example 3.)
   - The files are `diff --name-only -z --no-renames --ignore-submodules=none`, with `diff.orderFile=/dev/null`, as the review counts them, between what the review is against and the tree shown.
   - Uncommitted: those that `status --porcelain -z --no-renames --untracked-files=all` in the Project names. A file the user has deleted is among them; Git alone would put it back.
   - Unsaved: those that a modified Buffer visits, as `emacs-as-harness--edit` finds one.
   - This comes before the conflicts, since a new file of the user's that the model changed is a conflict for Git too.

4. Make the merged tree: `merge-tree --write-tree --name-only --no-messages -z --merge-base=[what the review is against] [the branch's commit] [a commit of the tree shown]`. Status 1 gives the files in conflict. (**UC-78**, Extension 3a; **UI-120**, case 1.)
   - Status 1 is an answer here, and `emacs-as-harness--git` signals an error for it with no more than Git's first line. Have it give the caller what it needs, here and in step 6, without a second way to call Git.
   - The commit of the tree shown is by emacs-as-harness, its parent the Worktree's HEAD, and no branch names it yet.
   - Where the merged tree is the one the branch has already, go to step 7: a merge that was cut off before it is made good so.

5. Make the user's commit with `commit-tree`, its one parent the branch's commit, its message the first line of the Conversation's first message, with `-m`, which `emacs-as-harness--git` encodes as UTF-8. The name is the user's, as Git has it. It runs no hook and does not sign. Where Git refuses, for want of a name for one, its words. (**UC-78**, Main success scenario step 3; **UI-120**, case 3; **ADR-10: Let the harness, not a model's command, write to Git**, Decision; question 24.)

6. Put it on the branch, in the Project: `merge -q --ff-only --commit --no-squash --no-autostash --no-verify-signatures --no-overwrite-ignore --no-stat [commit]`. (**UC-78**, step 3 and Minimal guarantee; **BR-17**, Rule.)
   - Each option is there against a setting of the user's, `branch.NAME.mergeOptions` among them. With `core.quotePath` false before it, names are given as they are. `--no-overwrite-ignore` keeps a file of the user's that Git ignores; without it the merge writes over it, without a word.
   - Add `hook.post-merge.enabled=false`, `submodule.recurse=false`, and `maintenance.auto=false` to what `emacs-as-harness--call-with-git` sets, and raise its GIT_CONFIG_COUNT.
   - `emacs-as-harness--git` sends its output to files already, so Git goes on to the end where Emacs is killed. Keep it so.
   - Where the branch has moved since step 4, Git refuses, since the commit no longer follows it.
   - Where Git refuses and names files, on lines that begin with a tab, they are the user's: UI-120, case 2. The error of `emacs-as-harness--git` leaves these lines out now. Otherwise its words, case 3.

7. In the Worktree, `update-ref HEAD` to the commit of step 4, with the old one given, and `read-tree` of it. Now the next review has only what comes after. (**UI-121: The review of a Worktree's changes**, "or last merged"; question 25.)

8. Revert the Project's Buffers that visit a merged file, with what `emacs-as-harness--revert` does; one whose file is gone stays. Then say 'Merged into [branch].', and fill the review anew. (Question 26; **UI-120**, its words.)

9. Hold quitting off from step 1 to step 8, as task 4 of user story 1 does over a write. (**UC-78**, Minimal guarantee.)

10. Write these tests, and no more, in `test/emacs-as-harness-review-test.el`, each through C-c C-c in the review. Look at the same state each time: the Project's branch, its commits, `git status`, the bytes of its files, its Buffers, and `git stash list`.
    - A file changed, one deleted, and one new are merged, while the user has another file changed, one staged, one untracked, and one unsaved in a Buffer, and has committed since the Worktree was made. One commit, its parent, name, and message; the user's own as before; a Buffer of a merged file shows the new text. Then an edit, a second review with that alone, and a second merge. (**UC-78**, Main success scenario; **BR-17**, Example 3; **UI-121**, "or last merged".)
    - One table of merges refused, each with its reply and nothing changed, the review as before: a file changed, staged, deleted, untracked, ignored, marked assume-unchanged, and unsaved in a Buffer; a conflict; no name for the user; no branch; no commit; a revert begun; a `git am` begun; an `index.lock`. (**UC-78**, Extensions 3a and 3b; **UI-120**, cases 1 to 3; question 22.)
    - After a conflict the model's next edit and the same review: all of it is still there. (Question 25.)
    - Shown again and not merged: a file changed since, another branch checked out since. Text of the review changed by undo or a key of diff-mode. Merged: the same branch with a commit more. Nothing at all: 'No changes.', and no commit of the harness left. (**UC-78**, Extension 2b; question 23.)
    - The user's settings: `merge.ff` false, `branch.main.mergeOptions` "--squash --no-commit", `merge.autostash`, `commit.gpgsign` with a program that fails, and a hook of each kind, by folder and by configuration, that leaves a file. One plain commit, and no file. (**ADR-10**, Decision; question 24.)
    - Emacs killed by its process id while Git writes, with a slow filter: the merge is whole. In the next Emacs the review shows the changes still, and C-c C-c makes no second commit, says 'Merged into main.', and then there are none. (**UC-78**, Minimal guarantee.)

11. Try it in a terminal Emacs with a HOME of its own, in a throwaway repository, from the first message to a second merge, once with a conflict that the model is then told of by C-c C-k. (**UC-78**, Main success scenario and Extension 2a.)

12. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-78**.)

Known, and left:
- Where Git itself is killed, or the machine stops, while it writes, the branch has not moved, some of the reviewed files are written, and `.git/index.lock` stays. Nothing of the user's is lost, since step 3 let no file of theirs be among them. The next merge names the files as uncommitted; once the lock is taken away and those files are restored with Git, it goes through.
- Between Git's own look at a file and its writing it, another program can still change it.
- Where Emacs is killed between steps 6 and 7 and the user then changes the merged lines, the next merge can give a conflict with what is already there.
- Emacs killed during a call of Git leaves a directory of mode 700 in the temporary one.
- A filter or merge driver the user configured runs, as at a merge of their own.
