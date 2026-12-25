---
reviewed: false
---

# Tasks

The user goes another way from an answer of a Conversation, with the files as they were then.

## Task 1: Save a Snapshot at each answer

Each answer gets a commit of the files the Conversation works on, under a ref of the harness's own, named in the transcript. The user sees nothing of it yet. Its plan is epic-3-story-3-task-1.md.

Records:
- UC-81: Get the model's answer in a Conversation, Main success scenario step 4, and Extension 4a
- UL-16: Snapshot
- BR-18: Saving a Snapshot changes nothing the user has
- IO-25: Where a Snapshot is kept
- IO-45: Canonical transcript message encoding, Each field: snapshot
- ADR-24: Keep Snapshots as Git commits in the Project's repository

## Task 2: Fork at an answer

The command, the Worktree, the transcript with the messages up to there, and the replies. Its plan is epic-3-story-3-task-2.md.

Records:
- UC-83: Fork a conversation with its files, all but the ignored files of step 2, and the place in the list
- UI-103: The command that forks a Conversation
- UI-118: The reply where a Conversation cannot be forked
- IO-93: Where a Worktree and its branch are, the paragraph on the writer, a fork's
- IO-27: Canonical transcript fork encoding
- IO-65: The events an Extension can follow, Each field: type, forked

## Task 3: Give a new Worktree the ignored files the Project names

For a fork and for a Conversation started to edit alike: UC-79, step 1, cites the same record, and nothing of it is built. The user's .env, build settings, and the like are then in the Worktree. This is all of user story 5 too. Its plan is epic-3-story-3-task-3.md.

Records:
- IO-90: The ignored files a Worktree is given
- UC-83: Fork a conversation with its files, Main success scenario step 2
- UC-79: Change a project in a Worktree, Main success scenario step 1
- UI-125: The review of a Worktree's changes, cases 3 and 4, for the files copied

Known for it, and left: each Worktree takes the disk its copies take, until user story 4 removes it. Where the model changes .gitignore so that a copied file is no longer ignored, that file is in the next Snapshot, and in the review as a new file, where the user sees it before a merge.

For the record keeper. The task can be built without an answer, and then does as each says last:
- 51. How long may copying take? Emacs waits meanwhile. Example: `.worktreeinclude` names `node_modules/`, 30,000 files of 544 MB; Emacs stood still for 3.5 s before it asked for the first message, and a folder of 20 GB would take minutes. Recommended: as long as it takes, since the user named the files; the echo area says 'Copying the ignored files .worktreeinclude names; C-g gives up.', and C-g leaves no Worktree. In a new UI record. Without an answer: the same, and nothing is said.
- 52. What becomes of a named file that cannot be copied? Example: `.env` cannot be read; or a fork goes back to an answer from before `.env` was in .gitignore, where a copy would get into the review and the merge. Recommended: the Worktree is made without it, and the user is told, 'Not copied into the Worktree: [files].', with the first five and 'and [number] more', in a successor of UI-117, for a fork too. Without an answer: the Worktree is made without it, and nothing is said.
- 53. Is a file of passwords copied where the list names it? Example: `.worktreeinclude` came with the repository and says `*`, and auth-sources names `authinfo` in the Project. The harness's own Tools are kept out of the copy (BR-67, Example 3), but a command the model runs, once epic 4 is built, could print it, and it would go to the model's provider. Recommended: a file auth-sources names, or one named .gpg, is not copied, and is told of as in 52; in a successor of IO-90. A `.env` is copied, as IO-90's own example has it. Without an answer: it is copied, as IO-90 stands.

## Task 4: Show forks under their source in the list

Records:
- UI-113: The list of Conversations, "A fork is listed under its source, indented"

Known for it: the list reads what an Extension can read, and IO-92: What an Extension can do with a Conversation does not give a fork's source. It needs a successor that does, which can go with question 28.

For the record keeper, needed for task 4; it takes the place of question 28:
- 57. What can an Extension read of a fork, and of a Worktree? The list is built as an Extension (ADR-16: Build the harness's own features as Extensions), and IO-92: What an Extension can do with a Conversation gives neither. Example: ses_456 was forked from ses_123. Its transcript says so, but what the list reads does not, so it stands as if it were a Conversation of its own. bb keeps the source's id with the fork, apart from its parent, and links to it as "Forked from [title]"; efrit.el's README tells of no forks. Recommended: a successor of IO-92 with two fields more in what is read of a Conversation: `:source`, the session_id of the Conversation it was forked from, nil where it is no fork; and `:worktree`, the absolute path of its Worktree, nil where it has none. The changes are not given: an Extension can ask Git for them in that directory. The harness's own review, merge, and fork go on using private functions of the core for their calls of Git, until an Extension of the user's needs the same.

Settled as inferences for task 4, by UI-113: The list of Conversations, its words and first example:
- Two spaces more for each fork of a fork. The forks of one source stand newest first under it, and a source keeps its own place, however new its forks are.
- A fork whose source is not open in the running Emacs stands where any Conversation would, also where the source of its source is listed. Once the source is resumed, the fork moves under it.

Known for the user story, and left: no record says when Snapshots go. Their refs and what they hold stay in the Project's repository; Git's gc packs them and keeps them. It is to be settled with user story 4, removing a Worktree.

Settled: questions 30 and 31, in TRF-75. A fork says nothing of files left out, and C-c C-k while a Snapshot is made says nothing. Where a Worktree is made, UI-117: The reply where files are left out of a new Worktree. Asked by the record keeper: git-lfs in place of leaving large files out. For 600 MB, Git took 25 s, Git without compression 5 to 12, and a checksum and a copy, which is the work of git-lfs, 3.4; it needs a .gitattributes in the Project and a program of its own.

Known from task 1, and left: the ten seconds are of `git add`; the calls of Git before and after it hold Emacs and have no limit.

For the record keeper, needed for task 6 of user story 2: 42. Where the Project is the user's Emacs directory, or another that holds the harness's sessions and Worktrees, `add -A` puts them in each Snapshot, transcripts of other Projects included. Recommended: a Snapshot is without what the harness itself keeps there, in a successor of UL-16, and so is a new Worktree, in one of IO-93.

For the record keeper, at the close of the epic: 43. A fork has none of its source's Approvals, and the view words the loading of an Extension by them: in a fork, a load the user approved that failed reads ", not loaded", and one that was interrupted reads so too, though it may have loaded.

Task 2a mends what the review of forking found: epic-3-story-3-task-2a.md.

For the record keeper, at the close of the epic:
- 44. A fork of a Conversation whose Worktree is gone begins with the Snapshot, as IO-93 has it, so the source's work that was never merged is in the files and not in the review, and cannot be merged. Recommended, with user story 4: it begins with what the source was reviewed against, whether the Worktree is there or not.
- 45. Line ends that Git writes otherwise, by `core.autocrlf` or an `eol`, are in a fork as Git writes them. Recommended: accept it.
- 46. Resuming a Conversation, a fork too, gives it to the default provider (BR-75, Example 5), which can be on another machine than the one that answered before; the user is asked only where they have not agreed to that machine. Recommended: the transcript names the provider, and the user is asked on resuming where it would be another.

Settled: question 42, in TRF-78: only what the user has not committed is left out.

Known from task 2a, and left: with the session root in the Project, 10,000 transcripts take 2.4 s of each Snapshot. The harness's other files there, its lists of agreed providers and loaded Extensions and the folder of Extensions, are in Snapshots, since UL-16 names sessions and Worktrees alone.

For the record keeper, at the close of the epic: 50. Whether those other files are left out too. Recommended: the two lists yes, the folder of Extensions no, since it is the user's own code.

Task 2b mends what the second review of forking found: epic-3-story-3-task-2b.md. It comes before task 3.

Settled: questions 51 to 53 as recommended, in TRF-80: UI-123, UI-124, and IO-90. No more than five files are named, and where files over 50 MB were left out too, both are said together. C-g leaves nothing of what was made.

Known since task 3a, and left:
- An ignored folder of the Project that cannot be listed is not copied, and nothing is said of it.
- Where the model puts a folder of older files in place of a copied one, a file with the name of a copy is not named in the review; an ignored folder the model made unreadable is not named either.
