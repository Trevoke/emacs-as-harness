---
reviewed: false
---

# Tasks

The user goes another way from an answer of a Conversation, with the files as they were then.

## Task 1: Save a Snapshot at each answer

Each answer gets a commit of the files the Conversation works on, under a ref of the harness's own, named in the transcript. The user sees nothing of it yet. Its plan is epic-3-story-3-task-1.md.

Records:
- UC-75: Get the model's answer in a Conversation, Main success scenario step 4, and Extension 4a
- UL-14: Snapshot
- BR-18: Saving a Snapshot changes nothing the user has
- IO-25: Where a Snapshot is kept
- IO-45: Canonical transcript message encoding, Each field: snapshot
- ADR-21: Keep Snapshots as Git commits in the Project's repository

## Task 2: Fork at an answer

The command, the Worktree, the transcript with the messages up to there, and the replies. It is planned once task 1 is carried out.

Known for it: what the fork's review is against is the harness's last commit found from the Snapshot's parent, not from the Snapshot, which is by emacs-as-harness too. The folders of submodules and of other repositories in the Project are empty in the fork's Worktree. Where a Snapshot's ref is gone, the answer has none.

## Task 3: Show forks in the list

Known for the user story, and left: no record says when Snapshots go. Their refs and what they hold stay in the Project's repository; Git's gc packs them and keeps them. It is to be settled with user story 4, removing a Worktree.

Settled: questions 30 and 31, in TRF-75. A fork says nothing of files left out, and C-c C-k while a Snapshot is made says nothing. Where a Worktree is made, UI-117: The reply where files are left out of a new Worktree. Asked by the record keeper: git-lfs in place of leaving large files out. For 600 MB, Git took 25 s, Git without compression 5 to 12, and a checksum and a copy, which is the work of git-lfs, 3.4; it needs a .gitattributes in the Project and a program of its own.
