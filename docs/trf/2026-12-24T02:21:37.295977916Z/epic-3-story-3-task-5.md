---
carried-out: false
---

Emacs's lock files and auto-save files stay out of a Worktree's first commit, its Snapshots, the diff of a review, and a merge; and a merge says 'Merged into [branch].' and nothing else. The records are drafted in `docs/proposals/lock-files-draft.org` and are not accepted: the handles below (`?own`, `?review`, `?copied`, `?answer`, `?change`, `?fork`, `?merge`, `?remove`, `?editing`) stand for the identifiers they get. Do not build it before they are accepted.

It comes after all other tasks of epic 3, and rests on `docs/knowledge-base/git-snapshots.org`, headings "The files Git does not ignore", "What leaving a new file out of a tree takes", "What a Snapshot costs", and "A snapshot's files as uncommitted changes of a new Worktree", and on `docs/knowledge-base/writing-tests.org`. Steps 2 to 6 were tried on a copy of e2e67de.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- An exclude given to Git for the harness's calls alone, by `core.excludesFile`: it takes the place of the user's own file of that setting, it is the weakest of the ignore files, so that a `!` in the user's .gitignore takes the file back in, and it cannot tell a link from a file. Not used.
- `git add` with patterns to leave out: it leaves out changes to tracked files of such names too. Not used.
- `auto-save-file-name-p` of Emacs tells an auto-save file by its name. Used. Emacs has nothing that tells a lock file from its name alone.
- `emacs-as-harness--new-files` already gives the files neither tracked nor ignored, and `emacs-as-harness--prepare-tree` already leaves some of them out by exact name. The first commit, the Snapshot, the review, the merge, and the commit after a merge all go through it. This is the one place.

## Steps

1. Once the draft is accepted, move the citations of the records it supersedes to their successors in the comments of `*.el` and `test/*.el`, some 530 places, by one `sed` each on "ID: ": UI-132 to ?review, IO-86 to ?editing, IO-90 to ?copied, UC-85 to ?change, UC-81 to ?answer, UC-83 to ?fork, UC-82 to ?merge, UC-87 to ?remove. The titles are the same, and the sections cited are still there. Do it first, alone.

2. In `emacs-as-harness.el`, tell the files by name, a lock file by one small function. (**?own**, Rule.)
   - An auto-save file: `auto-save-file-name-p` of the last part of its path, which begins and ends with `#`.
   - A lock file, given its directory too: the last part begins with `.#`, and it is a symbolic link. Look with no file name handler. A file of such a name that is no link is as any other.
   - A folder of such a name is no such file, and what is in it is as any other. Git's list ends the name of a repository with a slash, so it is not taken for one either.

3. `emacs-as-harness--prepare-tree` counts both kinds among the files of its own (`own`), which are left out of the tree and are not named as over 50 MB. The list that finds repositories stays the whole one. Nothing else changes: only files Git does not track are in that list, so that a tracked #notes# is as any other. (**?own**, Rule and Examples 1, 5, and 6; **?change**, step 1; **?answer**, step 4; **?merge**, step 3.)

4. The copying of ignored files gives no Worktree either kind, a fork's included. (**?copied**, the paragraph on the writer; **?fork**, step 2.)
   - `emacs-as-harness--included-files` passes over lock files. Nothing is said of them.
   - `emacs-as-harness--copy-files` counts an auto-save file as not copied, beside the password files. So the reply names it: 'Not copied into the Worktree: #a.el#.' (**UI-124: The reply where an ignored file is not copied**.)

5. `emacs-as-harness-review--text` names the auto-save files. (**?review**, cases 18 and 19; **?own**, Examples 2 to 4.)
   - They are those among `emacs-as-harness--new-files` of the Worktree and among the ignored files it lists already. No call or argument between the functions changes.
   - Take both kinds out of the ignored files before `emacs-as-harness-review--written-since`, so that a file the user's .gitignore names too is on one line only.
   - Say 'Left out, being auto-save files of Emacs: …' by `emacs-as-harness-review--left`, after the line on ignored files.
   - Add them to the files left out with their stamps. The question of a removal follows from that, and is asked again where Emacs wrote one while it was open. Lock files are in no list, so nothing is asked for them. (**?remove**, Extension 1a; **BR-81: No Worktree with unmerged work is removed without the user's agreement**, Rule.)

6. `emacs-as-harness-review--commit` makes its file empty, and then writes the message with `write-region`, `'silent` as its fifth argument, with the same coding system. `make-temp-file` given a text writes "Wrote …" where Emacs is not in batch mode. (**UI-120: The reply to a merge**; **?merge**, step 3.)

7. Write these tests, and no more. Make the lock file with `make-symbolic-link` to a target that is not there; the helpers bind `create-lockfiles` to nil. In a .gitignore the pattern is `\#*#`: a line that begins with # is a comment.
   - In `test/emacs-as-harness-review-test.el`, one of a Project with #notes# committed, and #a.txt# and a lock file not. The Worktree has the first alone of the three. Then in the Worktree: #notes# changed, a lock file, an auto-save file in a folder, one in an ignored folder, an ignored file, a.txt~, a file .#plain that is no link, and a file in a folder named #dir#. Compare the lines over the diff, the files of the diff, and after a merge the files of the Project's commit. (**?own**, Examples 1, 2, 5, 6, and 7; **?review**, case 18.)
   - A table of the user's .gitignore: none, `\#*#`, `*` with `!\#*#`. In each the auto-save file is on its own line alone. (**?review**, case 18.)
   - Two rows in the table of `emacs-as-harness-remove-asks-before-work-is-lost`: a lock file only, nothing asked; an auto-save file only, 'This loses the files left out. Remove it? '. (**?own**, Examples 3 and 4.)
   - In `emacs-as-harness-a-worktree-is-given-the-ignored-files-named`, an auto-save file and a lock file in `kept/` or another named folder: neither is there, and the reply names the first alone. (**?copied**; **UI-124**.)
   - The message of step 6 has no test: in batch mode Emacs does not write it. Look at *Messages* after one merge in an Emacs with a terminal.

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- The line on auto-save files stands after that on ignored files.
- An auto-save file over 50 MB is named on the line of auto-save files alone.
- An auto-save file a Project has is not told of when a Worktree is made, unless .worktreeinclude names it; no ignored file is.

## Known, and left

- A file of such a name that is staged is tracked, and is in the review and the merge.
- A Worktree made before this step may have such files in its first commit. They are tracked there: once Emacs deletes them the review shows them as deleted, and the merge is refused while the Project still has files of these names.
- A Snapshot saved before it may hold them, and a fork of it gets them. The review of the fork names the auto-save file as left out, and says nothing of the lock file.
- Where a file system has no symbolic links, Emacs writes the lock as an ordinary file, and it is as any other.
- A link the user or a model names .#something is taken for a lock file: no review shows it, and it goes with the Worktree unasked.
- The Tools that list and search files still see both kinds. **IO-55: Arguments and results of the inspection Tools** has them see every file Git does not ignore.
