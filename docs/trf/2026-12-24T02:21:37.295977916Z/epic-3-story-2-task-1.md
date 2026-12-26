---
carried-out: 6d8d302
---

It is begun once user story 1 is carried out, epic-3-story-1-task-4.md with it: its step 1 keeps a model from making a repository whose commands would run once the user goes from the review to a file there. It rests on `docs/knowledge-base/git-snapshots.org`, "A diff can leave out what a model wrote", "Keys and commands in a review", and "Finding what a Worktree was last merged at". The tests follow `docs/knowledge-base/writing-tests.org`.

1. Take out of `emacs-as-harness--commit-files` the part that writes a tree of a directory's files through a copy of the index, as a function of its own, used by both. Leave its `add -A --sparse` and what `emacs-as-harness--call-with-git` puts in the environment as they are; every call here goes through `emacs-as-harness--git`. (**UC-82: Merge a Worktree's changes into the project**, Minimal guarantee; **ADR-10: Let the harness, not a model's command, write to Git**, Decision.)

2. In a new file, `emacs-as-harness-review.el`, loaded as the other files are, write the command `emacs-as-harness-review`, with C-c C-r in the view's keymap. Outside a view it signals an error as the view's other commands do. Without a Worktree it says 'This Conversation has no Worktree.' in the echo area. It can be run while the model works, and shows the files as they are at that time. `emacs-as-harness-diff.el` compares two texts, and does not serve here. (**UI-105: The command that reviews a Worktree's changes**; **UI-132: The review of a Worktree's changes**, case 2.)

3. Ask Git, in the Worktree, for the diff between the harness's own last commit there and that tree: `rev-list -1 --committer='^emacs-as-harness <emacs-as-harness>' HEAD`. It is not always the last commit, since the user may commit in the Worktree too, and those changes belong in the review. The merge will add one such commit each time. (**UI-132**, "uncommitted changes included, against the files as they were when the Worktree was made".)
   - With `--text --no-ext-diff --no-textconv --no-color --no-renames --src-prefix=a/ --dst-prefix=b/`, and `core.quotePath` false, so that neither the user's settings nor a file the model wrote changes what is shown.
   - Read it as `utf-8-unix`: a carriage return is seen, and a byte that is no UTF-8 is shown as its number.
   - Count the files with `--name-only -z`, not in the text.

4. Show it in one Buffer for each Conversation, `*review of [session_id]*`, which a later review fills anew, in a window beside the view. (**UI-132**, its words, the header, and Examples, and cases 1, 3, and 4.)
   - The header is the Buffer's first line, then the line of ignored files where there are any, from `git ls-files -o -i --exclude-standard -z`, then the diff. Files that were ignored and there when the Worktree was made are none: a Worktree begins without them. Without changes 'No changes.' stands in place of the header and the diff.
   - The branch is what `symbolic-ref -q --short HEAD` says in the Project's root; where none is checked out, the short id of the commit.
   - `default-directory` is the Worktree, so that RET goes to the file there.
   - Make the Buffer read-only before `diff-mode` is begun; only then are `n`, `q`, and RET its keys.
   - Keep the session_id, the id of the tree, and the branch named in the header in the Buffer, for the merge.

5. A minor mode over diff-mode. (**UI-132**, "with C-c C-k goes to the field of the Conversation's view, to comment instead, with the diff still beside it"; **UC-82**, Extension 2a.)
   - C-c C-k selects the view with `emacs-as-harness-views-open` and puts point at the end of its field. What is typed there is sent as any message is; nothing more is needed for 2a1.
   - C-c C-c says 'Merging is not built yet.' until task 2. Unbound, it would be diff-mode's own `diff-goto-source`.
   - `g` and C-c C-r review again.
   - `diff-hunk-kill` and `diff-file-kill` do nothing here. They take a hunk out of the text though the Buffer is read-only, and the merge would still have it.

6. Write these tests, and no more, in `test/emacs-as-harness-review-test.el`:
   - One Worktree with a file changed, one deleted, a new one, a new one with "ü" and a space in its name, one that .gitattributes calls binary, and one that is ignored, in a Project with an uncommitted change of the user's: the whole text of the review with its header. The user's change is not in it, and the Worktree's index and the Project are as before. (**UI-132**, Example; **UC-82**, Main success scenario step 1 and Minimal guarantee; **UI-132**, cases 1 and 3.)
   - 'No changes.', and in the same Buffer the diff after an edit and a second review. (**UI-132**, its words.)
   - A commit of the user's own in the Worktree is in the review. (**UI-132**, "against the files as they were when the Worktree was made".)
   - Six ignored files, and a Conversation without a Worktree. (**UI-132**, cases 2 and 4.)
   - By keys, through the view with a mock provider: C-c C-r, C-c C-k, a comment, C-c C-c. The comment is the Conversation's next message, the review is still in a window, and the Project is as before. (**UI-105**; **UC-82**, Extension 2a.)
   - In the review RET opens the Worktree's file at the line, and `k` leaves the text as it is. (**UI-132**, "in a diff buffer".)

7. Try it in a terminal Emacs of 80 by 24 with a HOME of its own, in a throwaway repository: whether the diff and the field are both to be seen after C-c C-k. (**UI-132**, "with the diff still beside it".)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-82: Merge a Worktree's changes into the project**.)
