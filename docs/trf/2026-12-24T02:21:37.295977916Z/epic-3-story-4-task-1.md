---
carried-out: 87af263, but for what stands at the end
---

The user removes a Conversation's Worktree with one command, and is asked first where work would be lost. A fork made afterwards still shows, and can merge, what its source had not merged. It is the whole of the user story. It comes after epic-4-story-1-task-1e.md, which changes the review's calls of Git, and after epic-3-story-3-task-4.md, for `:worktree` and the citations. It rests on `docs/knowledge-base/git-snapshots.org`, "A folder without write permission keeps a Worktree from being removed", and uses the review, `yes-or-no-p`, and `git worktree remove`; `vc-git-delete-working-tree` looks for no unmerged work, so it is not used. The tests follow `docs/knowledge-base/writing-tests.org`. Steps 1 to 4 were tried on a copy of 078451f.

1. Split `emacs-as-harness-review` in `emacs-as-harness-review.el`: one function brings the review's Buffer up to date and returns it, nil where there is no Worktree; the command calls it and shows the Buffer. The review also keeps in the Buffer whether it named files as left out: ignored and written since, over 50 MB, or Git repositories of their own. "Not shown as they are, since Git filters them" is not among these: those files are in the diff. (**UI-125: The review of a Worktree's changes**; **BR-79: No Worktree with unmerged work is removed without the user's agreement**, Rule and Example 4.)

2. Say what would be lost, as the question of UI-126 or nil. (**UI-126: The question before unmerged work is removed**, its words and cases 1 to 4; **BR-79**, Examples 1 to 4.)
   - Make the folders in the Worktree that their owner cannot read, write, or enter so again, before the review looks: `find DIR -type d ! -perm -u+rwx -exec chmod u+rwx {} ;`, run with another directory as its own. Not `chmod -R`: it would change files too, and one with a hard link outside the Worktree is changed there as well. The review could not see into a folder of mode 000 either.
   - Bring the review up to date. Without a commit of the harness's to compare with, it is case 4.
   - Where the Worktree is not on its own branch, harness/[session_id], and that branch is still there, add the files that differ between the harness's last commit on it and its tip, each file counted once. Without such a commit there, it is case 4. (**BR-69: A Worktree's branch goes with it once merged**, Rule.)
   - No file and nothing left out: nothing is lost, and nothing is asked or shown.

3. Add the command `emacs-as-harness-remove-worktree`, in the same file. (**UI-19: The command that removes a Worktree**; **UC-84: Remove a Worktree**, Main success scenario and Extensions 1a to 1c.)
   - It finds the Conversation as `emacs-as-harness-stop-conversation` does: by the view, else by `emacs-as-harness-session-id-at-point-function`; in the review's Buffer, by the review's.
   - It then goes round: no Worktree, UI-127, case 2; running or asking, case 1; nothing lost, or the same as the user has just agreed to, remove it; else show the review, unless it is already in the selected window, ask, and on yes go round again. "The same" is the same question, the same text of the review, and the same files on its own branch. So a message sent or a file changed while the question was open is seen. On no or C-g nothing is removed, and the review stays. (**UC-84**, Extensions 1a and 1b, and Minimal guarantee; **UI-127: The reply once a Worktree is removed, or not**, cases 1 and 2.)

4. Remove it, with `inhibit-quit` set. (**UC-84**, step 2, Extension 2a, and Success guarantee; **BR-69**, Rule and Example 2; **ADR-10: Let the harness, not a model's command, write to Git**.)
   - `git worktree remove --force --force` first, by itself, for its error: with one, 'Not removed: ' and what Git says, and stop there, so the branch stays. (**UI-127**, case 3.)
   - Then `emacs-as-harness--remove-worktree`, as it is, deletes the branch and the folder above; its own removal of the Worktree fails, and is passed over.
   - Take the review away, its window as `quit-windows-on` does and its Buffer, and say 'Worktree removed.' (**UI-127**.)

5. A fork begins with what its source was reviewed against, also once the source's Worktree is gone. In `emacs-as-harness-fork--commits`, where the source has no Worktree, look for the harness's last commit under the Snapshot all the same, but not among commits a branch of the user's holds: `--not --exclude=harness/* --branches --not` before the Snapshot. A source that never had a Worktree has only the user's commits under its Snapshot, so the fork begins with the Snapshot as now. (**IO-93: Where a Worktree and its branch are**, the paragraph on the writer; **UC-83: Fork a conversation with its files**, Success guarantee.)

6. Write these tests, and no more, in `test/emacs-as-harness-review-test.el`, but where another file is named. `yes-or-no-p` is replaced by a function that notes the question and which Buffers are shown.
   - One table of what is done in the Worktree and what is asked: nothing; a change merged through the review; two files changed; one, and an ignored one written; an ignored one only; a copied ignored file as it was; `git reset --hard` to the user's commit; a commit on its own branch with another checked out. Answered yes, each ends with 'Worktree removed.', no directory, no branch harness/[session_id], and the Snapshots and the user's other branch still there; the review was shown at each question. (**UI-126**; **BR-79**, Examples 1 to 4; **BR-69**, Example 2.)
   - One table of what keeps it: no as the answer; running; asking; begun to run while the question was open; no Worktree; the folder above without write permission. With the reply of each, and the branch still there where there was one. (**UC-84**, Extensions 1a to 1c and 2a; **UI-127**.)
   - A file changed while the question was open: it is asked again, with the new number. (**UC-84**, Minimal guarantee.)
   - Folders of mode 555 and 000 with files in them: removed. (**UC-84**, Success guarantee.)
   - In `test/emacs-as-harness-list-test.el`, the command run with point on the line of a Conversation that has no Worktree, another being in the list: UI-127, case 2, is said, and no Buffer is opened. (**UI-19**, "or on its line in the list".)
   - In `test/emacs-as-harness-worktree-test.el`, `emacs-as-harness-a-fork-begins-with-what-its-source-had-not-merged` gets its case of a source merged once and changed since run twice, with the source's Worktree and after it was removed: the same files in the review of a fork at each answer. (**IO-93**, the paragraph on the writer.)

7. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-84**.)

Inferences, beside those in epic-3-story-4.md:
- A submodule the model or the user set up in the Worktree is named by the review as left out, so it is asked about, also where nothing in it was changed. (**BR-79**, Rule, "files the review names as left out".)
- What the user committed on a branch of their own in the Worktree is counted, as the review shows it, although that branch stays. (**BR-79**, Rule.)
- Where the user has harness/[session_id] checked out in the Project, Git keeps the branch. The Worktree goes, and the reply is 'Worktree removed.' (**UI-127**.)
- Folders are made writable also where the user then says no. Git does not keep the mode of a folder. (**UC-84**, Success guarantee.)

Questions for the record keeper. The task can be built without an answer, and then does as each says last:
- 64. What are you asked where the review cannot be made? Example: a filter the Project names fails, so the review says 'Cannot review: ...', and what would be lost is not known. Recommended: 'It cannot be told what this loses. Remove it? (yes or no) ', without a review beside it, in a successor of UI-126, case 4. Without an answer: nothing is removed, and the reply is 'Not removed: [what Git says].'
- 65. What are you told where point is on no Conversation, as on a Project's line of the list? Recommended: 'There is no Conversation here.', in a successor of UI-127. Without an answer: an Emacs error, as the review and the fork command give outside a view.

Known, and left:
- Where Git cannot delete the Worktree's directory, as with a folder above it that cannot be written, it has by then deleted the files in it and taken it off its list. The user is told what Git says; run again, the command says that there is no Worktree, and the branch stays.
- Where the user merged harness/[session_id] by hand and then removed the Worktree, a fork at an answer after it begins with the Snapshot, and its review does not show what was not merged.
- No event tells an Extension that a Worktree was removed: IO-65: The events an Extension can follow has none. `:worktree` is nil at the next read.
- What epic-3-story-4.md lists.

Found while building, to be mended before the review:
- Where the user made a branch of their own in the Worktree, it holds the harness's commit, and a fork made after the removal shows no changes. In place of what the user's branches hold, leave out what the Project's HEAD holds, where it has a commit. (**IO-93: Where a Worktree and its branch are**, the paragraph on the writer, "whether or not the source's Worktree is still there".)
- A Worktree the user locked stays: one `--force`, and a second only where the reason is the one Git gives while it makes a worktree. The reply is 'Not removed: [what Git says].' (**UC-84: Remove a Worktree**, Extension 2a; **UI-127**, case 3.)

Known, and left:
- Something staged in the Worktree that is no longer in the file is not counted as lost.
- Where the Worktree's own folder cannot be entered, the reply is 'This Conversation has no Worktree.'
