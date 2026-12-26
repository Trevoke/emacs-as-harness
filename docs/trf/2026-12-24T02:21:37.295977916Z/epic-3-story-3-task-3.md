---
carried-out: cb74201
---

A new Worktree, a fork's too, is given copies of the ignored files `.worktreeinclude` names, and the user is told which were not copied. It comes after epic-4-story-1-task-1.md, which changes the review's lines and `emacs-as-harness--prepare-tree`; nothing here rests on how. The tests follow `docs/knowledge-base/writing-tests.org`.

What was looked at first, as ADR-15 asks:
- Git names the files: `ls-files -o -i` takes a file of patterns. It has nothing that copies them, but by way of commits, which would put a `.env` into the repository.
- `copy-file` keeps modes and times, never writes over a file, and stops at C-g. `copy-directory` takes whole directories, so also what the list does not name.
- Of our own: `emacs-as-harness--new-files`, `--own-files`, `--password-files`, `--password-file-p`, and `--say-left-out`.

Tried on 30,001 files of 544 MB on ext4: naming them 0.2 s, copying 3.5 s, with the folder looked at anew for each file. Asking `--password-file-p` of 3000 files took 0.1 s.

1. In `emacs-as-harness.el`, name the files to copy. The list is the Project's own `.worktreeinclude`, never a Worktree's, whose model may have changed it. Where it is not a regular file there is nothing to copy, since Git gives an error for one that is missing. Take what `ls-files -z -o -i --exclude-from=.worktreeinclude` and `ls-files -z -o -i --exclude-standard` both name: the first alone names new files too that Git does not ignore. Leave out what `emacs-as-harness--own-files` gives, and say nothing of it. (**IO-101: The ignored files a Worktree is given**, Each field: pattern; **IO-93: Where a Worktree and its branch are**, the paragraph on the writer.)

2. Copy each into the Worktree, with `file-name-handler-alist` nil, and keep the names of those not copied: (**IO-101**, the paragraph on the writer; **UC-90: Change a project in a Worktree**, Minimal guarantee.)
   - none that `emacs-as-harness--password-file-p` is true of in the Project, with `--password-files` asked once for all. A link to such a file is one too. (**ADR-18: Keep the harness's Tools out of password files and encrypted files**, Decision.)
   - a file with `copy-file`, its time kept, so that `make` does not build anew. One that is there already stays, and counts as copied;
   - a symbolic link as the same link, since `copy-file` would bring in what it leads to, from outside the Project;
   - nothing where the true name of its folder in the Worktree is not that folder: in a fork's older Snapshot `config` can be a link that leads out, and the copy would be written there. Look at each folder once;
   - no name that ends in a slash: a repository of its own, which Git does not look into.
   An error for one file does not keep the others from being copied. A quit is not caught.

3. Then take back each copy that Git does not ignore in the Worktree, those that `emacs-as-harness--new-files` names there; they count as not copied. A Snapshot from before `.env` was put into .gitignore has the older .gitignore, and the fork's `.env` would go into its Snapshots, its review, and the Project's branch. It is looked at after copying and not before, since a folder such as `.venv` often holds the .gitignore that ignores it. Delete only what step 2 has copied. (**IO-101**, Each field: pattern, "matched against ignored files only".)

4. Do steps 1 to 3 in `emacs-as-harness--make-worktree`, once the files of the commit or the Snapshot are there and before it counts as made, so that a fork and a Conversation that edits both have it, and C-g leaves no Worktree, branch, or copy; tried with a quit at the 500th file. Where there is something to copy, give the notice with `message` just before, and clear it once the copying ends, or it stays over a fork's view. (**UI-123: The notice while the ignored files are copied**; **UC-90**, Main success scenario step 1, and Extensions 1a and 2a; **UC-97: Fork a conversation with its files**, Main success scenario step 2 and Extension 2a.)

5. Tell what was not copied. The names come out of `emacs-as-harness--make-worktree` as those over 50 MB do. (**UI-124: The reply where an ignored file is not copied**; **UI-117: The reply where files are left out of a new Worktree**.)
   - Where the user is asked for the first message, `emacs-as-harness--say-left-out` says both, as one message with a line break: two messages would leave only the second. It is already called from a timer of the minibuffer, as `docs/knowledge-base/emacs-windows-and-messages.org`, "A message given before a question is not seen", has it. Tried in a terminal of 80 columns: both lines stood beside the question, in full, until a key was typed.
   - For a fork, a plain `message` once it is open; nothing is asked there.
   - Five files, then "and [number] more", as `emacs-as-harness-review--left` words it, with the period of UI-124 after it. Share what is the same; UI-117 still names all of its files.

6. In `emacs-as-harness-review.el`, name under "Left out, since Git ignores them" only what was written since: the copies are the user's, not the model's, and 30,000 of them would hide the one the model wrote. As the last thing of step 3, where something was copied, write an empty file `emacs-as-harness-given` into the Worktree's own Git directory, which `rev-parse --absolute-git-dir` gives there and `git worktree remove` takes away. The review names an ignored file only where its status change time is later than that file's. The status change time, since the modification time is the original's. Without that file all are named, as now. Tried: of the 30,001, one changed and one new file were named, in 0.4 s. (**UI-142: The review of a Worktree's changes**, cases 3 and 4.)

7. Write these tests, and no more, in `test/emacs-as-harness-worktree-test.el`, and the last in `test/emacs-as-harness-review-test.el`.
   - One table, for a Conversation that edits, from a file in the Project to what the Worktree has and whether the reply names it: named and ignored, with mode 600, the same text, mode, and time; ignored and not named, none, and not told; a link that leads out, the same link; a folder that ignores itself, whole; one auth-sources names, a link to it, one named .gpg, and one that cannot be read, none, and told. Without `.worktreeinclude`, no ignored file and no notice. (**IO-101**; **UI-124**.)
   - One table from the names not copied and those over 50 MB to the words beside the question: one, seven, and both kinds. (**UI-124**, its words and cases 1 and 2.)
   - A fork at an answer from before `.env` was ignored, tracked `b.env` was taken out of Git, and the link `config` became a folder: `.env` is not there and is told of, `b.env` is the Snapshot's, and nothing is written where `config` leads. The model of the source has changed its Worktree's `.worktreeinclude`, and the Project's own is followed. (**IO-101**; **UC-97**, Success guarantee.)
   - A quit while files are copied, for a Conversation that edits and for a fork: the notice was given, no Worktree, branch, or transcript is left, and the Project's files are as they were. (**UI-123**; **UC-90**, Extension 2a; **UC-97**, Extension 2a.)
   - The review after the model has changed one copied file and written one new ignored file: these two are named, and no other. (**UI-142**, case 3.)

8. Try it once in a terminal Emacs with a HOME of its own, in a throwaway repository whose copying takes some seconds: read the notice, press C-g, and look that nothing is left; then let it end and read the reply beside the question. (**UI-123**; **UI-124**.)

9. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**IO-101: The ignored files a Worktree is given**.)
