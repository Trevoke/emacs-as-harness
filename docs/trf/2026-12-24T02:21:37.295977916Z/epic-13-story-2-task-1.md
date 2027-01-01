---
carried-out: false
---

The model that builds an Extension reads the guide of the version installed, and a guide the user changed stays theirs.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Run in GNU Emacs 31.1 on commit 3ca501c, in a clone, with a throwaway HOME and a real Git:

- `emacs-as-harness--extensions-project` is the one place where the harness makes or opens the Project of the Extensions. It is called as the user has an Extension built, and before an Extension is committed.
- `emacs-as-harness--commit-extension` has what it takes to commit one path alone: it stops where a merge or the like is under way, and commits nothing where nothing differs. It needs only to be given the path and the message.
- package.el cannot do this: it replaces the package's own files, and the guide is a file of the user's.
- A first form of the steps, tried: an upgrade with quelpa to a version with another guide, then the Project opened, gave one commit "guide" of AGENTS.md alone. With another file staged it did the same, and that file stayed staged. With no name in Git, with a merge under way, and with the index locked, the guide and `given` stayed as they were and nothing of the guide was staged; once all that was over, the next time replaced it.
- Where the commit fails, `git add` has staged the new text already. `git reset -q -- AGENTS.md` takes that back. Where the index is locked nothing was staged, and that call fails too, which does no harm.
- The tests that are there passed with it. Not tried: C-g while it is committed.

## Steps

1. `emacs-as-harness--extensions-project` keeps the text it gives. Where there is no guide, it writes the one the harness brings, and the same text to `given`. (**IO-154: Where the user's Extensions are kept**, Format and Each field: guide and given.)

2. It then makes the repository and its first commit, where there is none, as today. Only after that is the guide looked at, so that its own commit holds it alone.

3. The guide is replaced where `given` is there, the guide is the same text, and the harness brings another. (**IO-154**, Each field: guide and given; **UC-113: Install the harness**, Extension 1a.)
   - In this order: the new text is written to the guide, committed alone with the message "guide", and written to `given`.
   - Where the commit fails, or C-g ends it, the guide gets its old text again, and the index what HEAD has for that path. `given` stays, so the next time tries again. After a commit that failed, the command the user ran goes on, and they are not told; C-g ends the command, as today.
   - Texts are compared and written as utf-8-unix, by `emacs-as-harness--file-text`. A guide or a `given` that cannot be read counts as changed by the user.
   - Where `given` is missing beside a guide, nothing is written, `given` included.

4. The commit of one path is taken out of `emacs-as-harness--commit-extension` into a function that is given the path and the message, and both use it. (**ADR-10: Let the harness, not a model's command, write to Git**, Decision.)

5. Tests, each row seen failing first; where today's code passes a row, by breaking the line that guards it. They use no real Git. Where `doubles-with-git` of epic-12-story-3-task-10.md is there, they use it; otherwise `with-fake` for `emacs-as-harness--run-git`, in the test file. `emacs-as-harness--directory` is bound to a small folder with a guide of the test's own, and the files are in the test's home folder.
   - In `test/emacs-as-harness-try-test.el`, outside what needs bubblewrap, one table. Each row has the guide, `given`, and what the harness brings before; and the guide, `given`, and the calls of Git that write after (**IO-154**, Each field: guide and given):
     - no guide;
     - the guide as given, and the harness brings the same: nothing is written, and Git commits nothing;
     - the guide as given, and the harness brings another: both files are the new text, and one commit names AGENTS.md alone;
     - the guide changed by the user;
     - no `given`, with the guide the old text, and with it the very text the harness brings;
     - the commit fails: both files are as they were, the index is put back, and the root is returned all the same; and the commit is ended by C-g: the same, but the quit goes on;
     - the same once more with a commit that succeeds: the new text.
   - The tests that are there stay as they are.

6. The heading "Committing one file of a repository that has other changes" in docs/knowledge-base/git-snapshots.org gets what a commit that fails leaves in the index, and what takes it back, with the code and its output.

7. Cite the records over what reifies them. Run `elk test` and `elk test-4x`.

8. Try it with a real Git and a throwaway HOME, by changing extensions-guide.md in a clone: each row of step 5, a merge under way, another file staged, and a locked index. Look at `git log --stat` and `git status` after each.

## Known, and left

- A Project of Extensions made before this has no `given`: its guide is not replaced. Deleting AGENTS.md there has the harness write its own the next time. (**IO-154**, Each field: given.)
- That guide, written where the repository has commits already, is not committed by itself, as today. The next one that replaces it is.
- Where Emacs is killed between the commit and the writing of `given`, the guide counts as changed from then on.
- A Conversation that is open goes on with the guide it was sent.
- Where the user's own Git settings ignore AGENTS.md, as by core.excludesFile, the Project of the Extensions cannot be made: its first commit holds nothing, and M-x emacs-as-harness-build-extension says "Cannot make a Worktree: " with what Git says, "nothing to commit". Not in this task.
