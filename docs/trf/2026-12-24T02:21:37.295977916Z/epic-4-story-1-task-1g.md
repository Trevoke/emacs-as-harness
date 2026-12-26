---
carried-out: 1a4a050
---

Two small mends from the last review of confined filters, of 70757a0, which let the user use a Project with filters. It comes after epic-3-story-4-task-1.md.

1. C-g ends the check of filters at once again, also while the user's own filters run in it: at present it waits in the callback of a process, where Emacs puts C-g off. Let the callback only hand over the tree, and compare once `emacs-as-harness--await` has returned. A test: a clean filter slow outside, and a quit. (**UC-92: Fork a conversation with its files**, Extension 2a; **UC-90: Change a project in a Worktree**, Extension 2a.)

2. Make a check again only at a review or a merge, where the user waits anyway, and not as an answer comes: `git worktree add` with a slow smudge filter held Emacs 13 s there, at each answer. Until then an answer has no Snapshot, as for filters that cannot run. Take out what that leaves unused. (**ADR-5: Send provider requests asynchronously**, Decision; **BR-80: A Project's Git filters run confined on a Worktree's files**, Example 3; **UC-91: Get the model's answer in a Conversation**, Extension 4a.)

Known, and left:
- The check made again looks at the Project's last commit alone, not at files the user had not committed when the Worktree was made.
- A filter set only after the Worktree was made is not checked there.
