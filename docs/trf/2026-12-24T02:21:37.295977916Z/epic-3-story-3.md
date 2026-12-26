---
reviewed: 9a5c078, 4ebd019
---

# Tasks

The user goes another way from an answer of a Conversation, with the files as they were then.

## Task 1: Save a Snapshot at each answer

Each answer gets a commit of the files the Conversation works on, under a ref of the harness's own, named in the transcript. The user sees nothing of it yet. Its plan is epic-3-story-3-task-1.md.

Records:
- UC-99: Get the model's answer in a Conversation, Main success scenario step 4, and Extension 4a
- UL-18: Snapshot
- BR-18: Saving a Snapshot changes nothing the user has
- IO-25: Where a Snapshot is kept
- IO-45: Canonical transcript message encoding, Each field: snapshot
- ADR-24: Keep Snapshots as Git commits in the Project's repository

## Task 2: Fork at an answer

The command, the Worktree, the transcript with the messages up to there, and the replies. Its plan is epic-3-story-3-task-2.md.

Records:
- UC-97: Fork a conversation with its files, all but the ignored files of step 2, and the place in the list
- UI-103: The command that forks a Conversation
- UI-143: The reply where a Conversation cannot be forked
- IO-93: Where a Worktree and its branch are, the paragraph on the writer, a fork's
- IO-27: Canonical transcript fork encoding
- IO-65: The events an Extension can follow, Each field: type, forked

## Task 3: Give a new Worktree the ignored files the Project names

For a fork and for a Conversation started to edit alike: UC-90, step 1, cites the same record, and nothing of it is built. The user's .env, build settings, and the like are then in the Worktree. This is all of user story 5 too. Its plan is epic-3-story-3-task-3.md.

Records:
- IO-101: The ignored files a Worktree is given
- UC-97: Fork a conversation with its files, Main success scenario step 2
- UC-90: Change a project in a Worktree, Main success scenario step 1
- UI-142: The review of a Worktree's changes, cases 3 and 4, for the files copied

Known for it, and left: each Worktree takes the disk its copies take, until user story 4 removes it. Where the model changes .gitignore so that a copied file is no longer ignored, that file is in the next Snapshot, and in the review as a new file, where the user sees it before a merge.

For the record keeper. The task can be built without an answer, and then does as each says last:
- 51. How long may copying take? Emacs waits meanwhile. Example: `.worktreeinclude` names `node_modules/`, 30,000 files of 544 MB; Emacs stood still for 3.5 s before it asked for the first message, and a folder of 20 GB would take minutes. Recommended: as long as it takes, since the user named the files; the echo area says 'Copying the ignored files .worktreeinclude names; C-g gives up.', and C-g leaves no Worktree. In a new UI record. Without an answer: the same, and nothing is said.
- 52. What becomes of a named file that cannot be copied? Example: `.env` cannot be read; or a fork goes back to an answer from before `.env` was in .gitignore, where a copy would get into the review and the merge. Recommended: the Worktree is made without it, and the user is told, 'Not copied into the Worktree: [files].', with the first five and 'and [number] more', in a successor of UI-117, for a fork too. Without an answer: the Worktree is made without it, and nothing is said.
- 53. Is a file of passwords copied where the list names it? Example: `.worktreeinclude` came with the repository and says `*`, and auth-sources names `authinfo` in the Project. The harness's own Tools are kept out of the copy (BR-67, Example 3), but a command the model runs, once epic 4 is built, could print it, and it would go to the model's provider. Recommended: a file auth-sources names, or one named .gpg, is not copied, and is told of as in 52; in a successor of IO-101. A `.env` is copied, as IO-101's own example has it. Without an answer: it is copied, as IO-101 stands.

## Task 4: Show forks under their source in the list

What an Extension can read of a Conversation gets its source and its Worktree, and the list shows a fork under its source. Its plan is epic-3-story-3-task-4.md, with the inferences for it.

Records:
- UI-113: The list of Conversations, "A fork is listed under its source, indented"
- IO-92: What an Extension can do with a Conversation, Each field: source and worktree

Settled: question 57 as recommended, in TRF-82: IO-92.

Known for the user story, and left: Snapshots are never deleted. Their refs and what they hold stay in the Project's repository; Git's gc packs them and keeps them. UC-94: Remove a Worktree, step 2, has them stay, so that the Conversation can still be forked.

Settled: questions 30 and 31, in TRF-75. A fork says nothing of files left out, and C-c C-k while a Snapshot is made says nothing. Where a Worktree is made, UI-117: The reply where files are left out of a new Worktree. Asked by the record keeper: git-lfs in place of leaving large files out. For 600 MB, Git took 25 s, Git without compression 5 to 12, and a checksum and a copy, which is the work of git-lfs, 3.4; it needs a .gitattributes in the Project and a program of its own.

Known from task 1, and left: the ten seconds are of `git add`; the calls of Git before and after it hold Emacs and have no limit.

For the record keeper, needed for task 6 of user story 2: 42. Where the Project is the user's Emacs directory, or another that holds the harness's sessions and Worktrees, `add -A` puts them in each Snapshot, transcripts of other Projects included. Recommended: a Snapshot is without what the harness itself keeps there, in a successor of UL-18, and so is a new Worktree, in one of IO-93.

For the record keeper, at the close of the epic: 43. A fork has none of its source's Approvals, and the view words the loading of an Extension by them: in a fork, a load the user approved that failed reads ", not loaded", and one that was interrupted reads so too, though it may have loaded.

Task 2a mends what the review of forking found: epic-3-story-3-task-2a.md.

For the record keeper, at the close of the epic:
- 45. Line ends that Git writes otherwise, by `core.autocrlf` or an `eol`, are in a fork as Git writes them. Recommended: accept it.
- 46. Resuming a Conversation, a fork too, gives it to the default provider (BR-83, Example 5), which can be on another machine than the one that answered before; the user is asked only where they have not agreed to that machine. Recommended: the transcript names the provider, and the user is asked on resuming where it would be another.

Settled: question 42, in TRF-78: only what the user has not committed is left out. Question 44 as recommended, in TRF-82: IO-93; it is built with user story 4, in epic-3-story-4-task-1.md.

Known from task 2a, and left: with the session root in the Project, 10,000 transcripts take 2.4 s of each Snapshot. The harness's other files there, its lists of agreed providers and loaded Extensions and the folder of Extensions, are in Snapshots, since UL-18 names sessions and Worktrees alone.

For the record keeper, at the close of the epic: 50. Whether those other files are left out too. Recommended: the two lists yes, the folder of Extensions no, since it is the user's own code.

Task 2b mends what the second review of forking found: epic-3-story-3-task-2b.md. It comes before task 3.

Settled: questions 51 to 53 as recommended, in TRF-80: UI-123, UI-124, and IO-101. No more than five files are named, and where files over 50 MB were left out too, both are said together. C-g leaves nothing of what was made.

Known since task 3a, and left:
- An ignored folder of the Project that cannot be listed is not copied, and nothing is said of it.
- Where the model puts a folder of older files in place of a copied one, a file with the name of a copy is not named in the review; an ignored folder the model made unreadable is not named either.

Known since task 4, and left:
- Transcripts edited by hand so that each names the other as its source are not in the list.

Task 5, found by the checks at the close: Emacs's own lock files and auto-save files stay out of a Worktree's commits, Snapshots, review and merge, and a merge says nothing of its temporary file. It waits for the records in docs/proposals/lock-files-draft.org.

Task 5 keeps Emacs's lock and auto-save files out: epic-3-story-3-task-5.md (TRF-88). Task 6 mends what its review found of forks, epic-3-story-3-task-6.md, and task 7 answers that could not be forked at, epic-3-story-3-task-7.md.
