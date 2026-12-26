---
reviewed: 9a5c078
---

# Tasks

The user reads what a model changed in its Worktree as one diff, sends a comment or merges it, and the Conversation goes on.

What was looked at first, as ADR-15 asks. The facts are in git-snapshots.org and emacs-loading-extensions.org.
- diff-mode shows the diff, moves by hunk and by file, and takes the user to the place in the Worktree's file. Only the keys C-c C-c and C-c C-k are to be added.
- `vc-diff` and `vc-root-diff` leave out files that are not yet tracked, and follow the attributes a model may have written, so the diff is Git's own, asked for by the harness.

## Task 1: Show the changes, and go to comment

The command, the diff with its first line, 'No changes.', and C-c C-k. A comment is sent as any message is. Its plan is epic-3-story-2-task-1.md.

Records:
- UC-93: Merge a Worktree's changes into the project, Main success scenario step 1 and Extension 2a
- UI-105: The command that reviews a Worktree's changes
- UI-142: The review of a Worktree's changes, but for the merge

## Task 2: Merge what was reviewed

C-c C-c, its refusals, the changes shown again where they are others by then, and the Buffers that show the merged files. It writes into the user's own files and branch, so it stops wherever something of theirs would be touched that is not in the review. Its plan is epic-3-story-2-task-2.md.

Records:
- UC-93: Merge a Worktree's changes into the project, Main success scenario steps 2 and 3, and Extensions 2b, 3a, and 3b
- BR-17: User source state changes only by a change the user approved, Example 3, for a merge
- UI-142: The review of a Worktree's changes, for the merge, and for what was last merged
- UI-120: The reply to a merge

What the review is against needs no keeping: it is the harness's own last commit in the Worktree, and the merge makes one only once it has succeeded (question 25 of epic-3.md).

Known for both, once commands can run in a Worktree (epic 4), and for an Extension's own Tools now: a repository made there by other means than the harness's Tools. Git's calls from the Worktree's root ran nothing of a folder with HEAD, objects, refs, and config, but `add -A` runs the filters of one named `.git`, and a merge would bring the first into the Project.

Task 3 mends what the review of task 1 found, and comes before task 2: epic-3-story-2-task-3.md. Task 2 then also shows the review again where its text was changed since it was made.

Known from the review, and left: a filter the user configured, which a .gitattributes of the model's asks for, is shown as its output; an attribute working-tree-encoding that a file does not fit, and a new repository without a commit, make the review fail in Git's words.

For the record keeper: 28. The review calls private functions of the core, and ADR-16 has the harness's own features use what an Extension can use. Recommended: once the merge is built, one documented function that gives a Conversation's Worktree and its changes, in a successor of IO-92.

Known from task 3, and left: Emacs killed during a call of Git leaves a directory in the temporary one, of mode 700, which may hold a diff. Where no commit of the harness is found, the review has no tree and no branch, and C-c C-c in it is to do nothing.

For the record keeper: 29. 'No commit of the harness is left on this branch.' stands in the review where the user amended or took away the harness's commit; no record has the words. Recommended: they go into the same successor of UI-142 as question 27.

Settled: question 29 and the questions 21 to 27, in TRF-74. Task 4 builds what they settle but for the merge, and comes before task 2: epic-3-story-2-task-4.md.

Known from task 4, and left:
- Where the Project already has .hg or .git as a link to an ordinary folder, a write in that folder by its own name goes through. The harness's Tools make no links.
- M-x on a question that has stood its second still says 'Read the question first.'
- Where a Worktree's transcript is gone, or names another Project, a command there takes the Worktree for the Project.

For the record keeper, at the close of the epic: 32. What M-x says on a question. 33. What a command says in a Worktree whose transcript is gone; recommended: that the user is in no Project. 34. Every line of a CRLF file shows its return by number in the review; recommended: leave out one at the end of a line, where the file's lines all have it.

Known from task 2, and left: a repository of the user's that Git does not track, in a folder the merge adds a file to, gets the file. A failing step 7, maintenance.auto, and submodule.recurse have no test of their own.

Task 5 mends what the review of the merge found: epic-3-story-2-task-5.md.

Known from that review, and left: where the merge is made and the Worktree's branch could not be set to it, as where its ref is locked, a next merge after another edit of the same lines gives a conflict with the merge itself.

For the record keeper, needed for task 5:
- 37. A folder with HEAD and a file `commondir` is a repository to Git too, and the user's own `git log` in it, after a merge, ran a program the model named. Recommended: BR-76 names HEAD with commondir as well.
- 38. A filter of Git's, git-lfs above all, which the model can turn on with a .gitattributes, has the review show a pointer in place of the text, and the merge puts the text itself in the Project. Recommended: the review says under its first line 'Not shown as they are, since Git filters them: [files]', with 'and [number] more' as case 4 has it.
- 39. The user has put the Worktree on a branch of their own. The merge then puts the harness's commit there. Recommended: merge nothing, and say 'Not merged; the Worktree is on [branch], not on its own branch.'
- 40. A new file over 50 MB in the Worktree is neither in the review nor merged, and nothing says so. Recommended: the review says under its first line 'Left out, being over 50 MB: [files]', with 'and [number] more' as case 4 has it.

Settled: questions 37 to 40 as recommended, in TRF-77.

Known from task 5, and left: a file that cannot be put back stays as Git left it, and empty folders made for new files stay; nothing is put back where Emacs or the machine dies.

For the record keeper, at the close of the epic: 41. Where a merge takes away a file in a folder that cannot be written, Git only warns: the file stays, untracked, and the reply is 'Merged into [branch].' Recommended: leave it.

Known from the rest of task 5, and left: line ends and `ident` that Git rewrites are not named as a filter's. To mend with the next review's findings: on a branch without a commit the review gives Git's words, not those of UI-142, case 5.

Task 6 mends what the second review found: epic-3-story-2-task-6.md.

Known from task 6, and left: where Git gives a merge up before it has written a changed .gitattributes, files it wrote by the new one would stay; nobody has made that happen.
