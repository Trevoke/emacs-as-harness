---
carried-out: false
---

A new Worktree, a fork's too, is given copies of the ignored files `.worktreeinclude` names. It can be built as the records stand; where questions 51 to 53 of epic-3-story-3.md have an answer, step 5 follows it. The tests follow `docs/knowledge-base/writing-tests.org`.

What was looked at first, as ADR-15 asks:
- Git names the files: `ls-files -o -i` takes a file of patterns. It has nothing that copies them, but by way of commits, which would put a `.env` into the repository.
- `copy-file` keeps modes and times, never writes over a file, and stops at C-g. `copy-directory` takes whole directories, so also what the list does not name.
- `emacs-as-harness--new-files` is for files Git does not ignore. `--own-files` is used as it is.

Tried on 30,001 files of 544 MB on ext4: naming them 0.2 s, copying 3.5 s, with the folder looked at anew for each file; `cp` took 2.0 s.

1. In `emacs-as-harness.el`, name the files to copy. The list is the Project's own `.worktreeinclude`, never a Worktree's, whose model may have changed it. Where it is not a regular file there is nothing to copy, since Git gives an error for one that is missing. Take what `ls-files -z -o -i --exclude-from=.worktreeinclude` and `ls-files -z -o -i --exclude-standard` both name: the first alone names new files too that Git does not ignore. Leave out names that end in a slash, repositories of their own, which Git does not look into, and what `emacs-as-harness--own-files` gives. (**IO-90: The ignored files a Worktree is given**, Each field: pattern; **IO-88: Where a Worktree and its branch are**, the paragraph on the writer.)

2. Copy each into the Worktree, with `file-name-handler-alist` nil: (**IO-90**, the paragraph on the writer; **UC-79: Change a project in a Worktree**, Minimal guarantee.)
   - a file with `copy-file`, its time kept, so that `make` does not build anew; never over one that is there;
   - a symbolic link as the same link, not what it leads to, since `copy-file` would bring in a file from outside the Project;
   - nothing where the true name of its folder in the Worktree is not that folder: in a fork's older Snapshot `config` can be a link that leads out, and the copy would be written there. Look at each folder once.
   A file that cannot be copied is passed over, and the others are copied.

3. Then take back each copy that Git does not ignore in the Worktree, those that `emacs-as-harness--new-files` names there. A Snapshot from before `.env` was put into .gitignore has the older .gitignore, and the fork's `.env` would go into its Snapshots, its review, and the Project's branch. It is looked at after copying and not before, since a folder such as `.venv` often holds the .gitignore that ignores it. Delete only what step 2 has copied. (**IO-90**, Each field: pattern, "matched against ignored files only".)

4. Do steps 1 to 3 in `emacs-as-harness--make-worktree`, once the files of the commit or the Snapshot are there and before it counts as made. So a fork and a Conversation that edits both have it, and where the user presses C-g meanwhile, the Worktree, its branch, and the copies go, as they do now; tried with C-g after 500 files. (**UC-79**, Main success scenario step 1 and Extension 1a; **UC-80: Fork a conversation with its files**, Main success scenario step 2 and Extension 2a.)

5. What questions 51 to 53 settle: until then nothing is said while files are copied or of a file that was not, and a file of passwords is copied like any other. (**UI-117: The reply where files are left out of a new Worktree**, or its successor.)

6. In `emacs-as-harness-review.el`, name under "Left out, since Git ignores them" only what was written since: the copies are the user's, not the model's, and 30,000 of them would hide the one the model wrote. As the last thing of step 4, where something was copied, write an empty file `emacs-as-harness-given` into the Worktree's own Git directory, which `rev-parse --absolute-git-dir` gives there and `git worktree remove` takes away. The review names an ignored file only where its status change time is later than that file's. The status change time, since the modification time is the original's. Without that file all are named, as now. Tried: of the 30,001, one changed and one new file were named, in 0.4 s. (**UI-121: The review of a Worktree's changes**, cases 3 and 4.)

7. Write these tests, and no more, in `test/emacs-as-harness-worktree-test.el`, and the last in `test/emacs-as-harness-review-test.el`.
   - One table, for a Conversation that edits, from a file in the Project to what the Worktree has: named and ignored, with mode 600, the same text, mode, and time; ignored and not named, none; named and new, but not ignored, as `git worktree add` gives it; a link that leads out, the same link; a folder that ignores itself, whole. Without `.worktreeinclude`, no ignored file. (**IO-90**.)
   - A fork at an answer from before `.env` was ignored, tracked `b.env` was taken out of Git, and the link `config` became a folder: `.env` is not there, `b.env` is the Snapshot's, and nothing is written where `config` leads. The model of the source has changed its Worktree's `.worktreeinclude`, and the Project's own is followed. (**IO-90**; **UC-80**, Success guarantee.)
   - A quit while files are copied, for a Conversation that edits and for a fork: no Worktree, branch, or transcript is left, and the Project's files are as they were. (**UC-79**, Minimal guarantee; **UC-80**, Extension 2a.)
   - The review after the model has changed one copied file and written one new ignored file: these two are named, and no other. (**UI-121**, case 3.)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**IO-90: The ignored files a Worktree is given**.)
