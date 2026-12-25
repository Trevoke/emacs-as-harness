---
reviewed: false
---

# Tasks

The user goes another way from an answer of a Conversation, with the files as they were then.

## Task 1: Save a Snapshot at each answer

Each answer gets a commit of the files the Conversation works on, under a ref of the harness's own, named in the transcript. The user sees nothing of it yet. Its plan is epic-3-story-3-task-1.md.

Records:
- UC-75: Get the model's answer in a Conversation, Main success scenario step 4, and Extension 4a
- UL-15: Snapshot
- BR-18: Saving a Snapshot changes nothing the user has
- IO-25: Where a Snapshot is kept
- IO-45: Canonical transcript message encoding, Each field: snapshot
- ADR-22: Keep Snapshots as Git commits in the Project's repository

## Task 2: Fork at an answer

The command, the Worktree, the transcript with the messages up to there, and the replies. Its plan is epic-3-story-3-task-2.md.

Records:
- UC-77: Fork a conversation with its files, all but the ignored files of step 2, and the place in the list
- UI-103: The command that forks a Conversation
- UI-118: The reply where a Conversation cannot be forked
- IO-88: Where a Worktree and its branch are, the paragraph on the writer, a fork's
- IO-27: Canonical transcript fork encoding
- IO-65: The events an Extension can follow, Each field: type, forked

## Task 3: Give a new Worktree the ignored files the Project names

For a fork and for a Conversation started to edit alike: UC-76, step 1, cites the same record, and nothing of it is built. The user's .env, build settings, and the like are then in the Worktree.

Records:
- IO-29: The ignored files a Worktree is given
- UC-77: Fork a conversation with its files, Main success scenario step 2
- UC-76: Change a project in a Worktree, Main success scenario step 1

Known for it: in a trial `git ls-files -z -o -i --exclude-from=.worktreeinclude` named a new file too that Git does not ignore; those that `ls-files -z -o -i --exclude-standard` names as well are the ones to copy.

## Task 4: Show forks under their source in the list

Records:
- UI-113: The list of Conversations, "A fork is listed under its source, indented"

Known for it: the list reads what an Extension can read, and IO-72: What an Extension can do with a Conversation does not give a fork's source. It needs a successor that does, which can go with question 28.

Known for the user story, and left: no record says when Snapshots go. Their refs and what they hold stay in the Project's repository; Git's gc packs them and keeps them. It is to be settled with user story 4, removing a Worktree.

Settled: questions 30 and 31, in TRF-75. A fork says nothing of files left out, and C-c C-k while a Snapshot is made says nothing. Where a Worktree is made, UI-117: The reply where files are left out of a new Worktree. Asked by the record keeper: git-lfs in place of leaving large files out. For 600 MB, Git took 25 s, Git without compression 5 to 12, and a checksum and a copy, which is the work of git-lfs, 3.4; it needs a .gitattributes in the Project and a program of its own.

Known from task 1, and left: the ten seconds are of `git add`; the calls of Git before and after it hold Emacs and have no limit.

For the record keeper, needed for task 6 of user story 2: 42. Where the Project is the user's Emacs directory, or another that holds the harness's sessions and Worktrees, `add -A` puts them in each Snapshot, transcripts of other Projects included. Recommended: a Snapshot is without what the harness itself keeps there, in a successor of UL-15, and so is a new Worktree, in one of IO-88.

For the record keeper, at the close of the epic: 43. A fork has none of its source's Approvals, and the view words the loading of an Extension by them: in a fork, a load the user approved that failed reads ", not loaded", and one that was interrupted reads so too, though it may have loaded.

Task 2a mends what the review of forking found: epic-3-story-3-task-2a.md.

For the record keeper, at the close of the epic:
- 44. A fork of a Conversation whose Worktree is gone begins with the Snapshot, as IO-88 has it, so the source's work that was never merged is in the files and not in the review, and cannot be merged. Recommended, with user story 4: it begins with what the source was reviewed against, whether the Worktree is there or not.
- 45. Line ends that Git writes otherwise, by `core.autocrlf` or an `eol`, are in a fork as Git writes them. Recommended: accept it.
- 46. Resuming a Conversation, a fork too, gives it to the default provider (BR-75, Example 5), which can be on another machine than the one that answered before; the user is asked only where they have not agreed to that machine. Recommended: the transcript names the provider, and the user is asked on resuming where it would be another.

Settled: question 42, in TRF-78: only what the user has not committed is left out.

Known from task 2a, and left: with the session root in the Project, 10,000 transcripts take 2.4 s of each Snapshot. The harness's other files there, its lists of agreed providers and loaded Extensions and the folder of Extensions, are in Snapshots, since UL-15 names sessions and Worktrees alone.

For the record keeper, at the close of the epic: 50. Whether those other files are left out too. Recommended: the two lists yes, the folder of Extensions no, since it is the user's own code.
