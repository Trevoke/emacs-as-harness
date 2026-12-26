---
carried-out: d9ce129
---

A fork keeps the files of a lock or auto-save file's name that Git tracks in its source: they are in its review and its merge. It mends finding 1 of the review of d6f696e, and moves two comments. It comes after epic-2-story-4-task-2.md, and rests on `docs/knowledge-base/writing-tests.org`.

## Steps

1. `emacs-as-harness--add-back` also restores to a fork's index the names that `emacs-as-harness--auto-save-file-p` or `emacs-as-harness--lock-file-p` holds for: the Snapshot has them only where its source tracked them, and the `git reset -q` that ends the making of a fork left them untracked. (**BR-82: Emacs's lock and auto-save files stay out of commits, reviews, and merges**, Rule and Example 6; **UL-18: Snapshot**, definition; **UC-97: Fork a conversation with its files**, step 2.)
   - Test, seen failing first: a Worktree with a staged #notes# and a staged symbolic link .#link, an answer, and a fork at it. The fork's review shows both as new, and after its merge the Project's commit has both; an auto-save file written in the fork itself is named as left out, and is not merged.

2. In `test/emacs-as-harness-test.el`, the test 467882e added stands between the comments of `emacs-as-harness-start-takes-no-library-of-the-extensions-project` and that test. Put it above them, with the citations it needs and no others twice.

3. Run `elk test-4x`.

## Known, and left

- A lock or auto-save file written while a Snapshot is being saved, after the harness listed the files, is in that Snapshot. The time is milliseconds, and up to ten seconds with a slow filter. A fork at that answer shows it in its diff.
- A Snapshot saved before epic-3-story-3-task-5.md may hold such files; a fork of it shows them in its diff.
- Where a tracked folder was deleted and a lock or auto-save file, or a new file over 50 MB, has its name, the review does not show that the folder's files were deleted.
- An auto-save file with a line break in its name is as any other file: Emacs's own pattern does not match it.
- The first commit of the Project of the Extensions takes a lock or auto-save file that is there at that moment; **BR-82** speaks of Worktrees, not of it.
