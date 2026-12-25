---
reviewed: false
---

# Tasks

The user reads what a model changed in its Worktree as one diff, sends a comment or merges it, and the Conversation goes on.

What was looked at first, as ADR-15 asks. The facts are in git-snapshots.org and emacs-loading-extensions.org.
- diff-mode shows the diff, moves by hunk and by file, and takes the user to the place in the Worktree's file. Only the keys C-c C-c and C-c C-k are to be added.
- `vc-diff` and `vc-root-diff` leave out files that are not yet tracked, and follow the attributes a model may have written, so the diff is Git's own, asked for by the harness.

## Task 1: Show the changes, and go to comment

The command, the diff with its first line, 'No changes.', and C-c C-k. A comment is sent as any message is. Its plan is epic-3-story-2-task-1.md.

Records:
- UC-67: Merge a Worktree's changes into the project, Main success scenario step 1 and Extension 2a
- UI-105: The command that reviews a Worktree's changes
- UI-112: The review of a Worktree's changes, but for the merge

## Task 2: Merge what was reviewed

C-c C-c, its refusals, the changes shown again where they are others by then, and the Buffers that show the merged files. It is planned once task 1 is carried out.

Records:
- UC-67: Merge a Worktree's changes into the project, Main success scenario steps 2 and 3, and Extensions 2b, 3a, and 3b
- BR-17: User source state changes only by a change the user approved, Example 3, for a merge
- UI-112: The review of a Worktree's changes, for the merge, and for what was last merged
- UI-107: The reply to a merge

Known for it: the merge commits to the Worktree's branch before it can fail, so after a merge that failed the branch's last commit is not what was last merged. What the review is against has to be kept apart from it then.
