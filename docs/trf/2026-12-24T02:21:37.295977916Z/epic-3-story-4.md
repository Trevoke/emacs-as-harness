---
reviewed: 896928e, 87af263, 36743da, 37bbb1a, 372987f, 9906b8d
---

# Tasks

The user is done with a Worktree and takes it away, with one command on one Conversation. The Conversation, its transcript, and its Snapshots stay.

## Task 1: Remove a Worktree

Its plan is epic-3-story-4-task-1.md.

Records:
- UC-94: Remove a Worktree
- BR-81: No Worktree with unmerged work is removed without the user's agreement
- BR-69: A Worktree's branch goes with it once merged
- UI-19: The command that removes a Worktree
- UI-133: The question before unmerged work is removed
- UI-131: The reply once a Worktree is removed, or not
- IO-93: Where a Worktree and its branch are, the paragraph on the writer, a fork's
- ADR-10: Let the harness, not a model's command, write to Git

What is there already: the review finds the changes not merged and all that is left out of them; `emacs-as-harness--remove-worktree` takes away a Worktree no model has worked in, but passes over every error of Git's.

## Task 2: Ask in the cases left, and miss no work

Its plan is epic-3-story-4-task-2.md. It holds the cases of TRF-85, what the review of task 1 found, and, as its second part, TRF-86.

Records:
- UC-94: Remove a Worktree, Extensions 1a and 2a, and Minimal guarantee
- BR-81: No Worktree with unmerged work is removed without the user's agreement
- UI-133: The question before unmerged work is removed, cases 5 to 9
- UI-131: The reply once a Worktree is removed, or not, cases 3 and 4
- UI-142: The review of a Worktree's changes, cases 13 to 17
- UL-18: Snapshot
- IO-93: Where a Worktree and its branch are, the paragraph on the writer

## What the records settle

| What | What becomes of it | Record |
|---|---|---|
| Changes not merged, and files the review names as left out | Lost, once the user agrees | BR-81 |
| Snapshots | They stay, for good | UC-94, step 2 |
| The branch harness/[session_id] | Deleted with the Worktree | BR-69 |
| A branch the user made there | It stays | BR-69, Example 2 |
| Forks | Nothing: each has its own Worktree and branch. One made later begins with what the source was reviewed against | IO-93 |
| The Conversation, open or not | It stays; from then on it reads the Project's own files, and its edits and commands are refused | UI-19; BR-67, Example 2; BR-76, Example 3; BR-26, Example 2 |
| A Conversation that is running or asking | Its Worktree is not removed | UC-94, Extension 1b |

# Questions for the record keeper

Settled: questions 44, 58, and 59 as recommended, in TRF-82: IO-93, BR-81, UI-133, UI-131, and UC-94.

Settled in TRF-85: 64, what is asked where the review cannot be made (UI-133, case 5), and 65, what is said where point is on no Conversation (UI-131, case 4).

Settled in TRF-86: 78, a binary file in the review is named and not shown (UI-142, case 13); 79, commits the present files no longer hold are asked about (BR-81; UI-133, cases 6, 8, and 9); 80, staged work counts and is named (UI-142, case 16; UI-133, case 7); 81, what was on the branch at the last merge does not count (BR-81, Rule).

# Settled as inferences

- Nothing is removed by itself after a merge: the Conversation goes on in its Worktree, and the user removes it. (UC-94, step 1; UI-19.)
- "Not yet merged" is what the review shows: the user's own commits in the Worktree count, the harness's do not. (BR-81, Rule; UI-142: The review of a Worktree's changes.)
- Where the Worktree is on another branch than its own, what its own branch holds and was not merged counts as well, since that branch goes. (BR-81; BR-69.) `git worktree remove` said nothing of it in a trial.
- While the question is open the user can send a message, or a file can change. The harness looks once more after the answer: where the Conversation runs, nothing is removed, and where the changes are others, it asks again. (UC-94, Minimal guarantee.)
- Folders in the Worktree that cannot be written, as those of Go's module cache, are made writable first: otherwise Git stops halfway, with the files still there and the Worktree off its list. (UC-94, Success guarantee; `docs/knowledge-base/git-snapshots.org`, "A folder without write permission keeps a Worktree from being removed".)
- A Buffer that visits a file of the Worktree stays, with its text. The command says nothing of it.
- What counts as a commit that is lost is in epic-3-story-4-task-2.md, step 7 and Inferences.
- A Conversation that is not open is resumed first, since the command runs in the view and in the list. (UI-19.)

Known, and left:
- Snapshots are never deleted, so the Project's repository grows. By hand, for one Conversation, after which it cannot be forked: `git for-each-ref --format='delete %(refname)' refs/emacs-as-harness/ses_123/ | git update-ref --stdin`. It belongs to deleting a Conversation, for which there is no use case.
- Where the user deleted the Worktree's directory by hand, the harness takes the Conversation for one without a Worktree, and the branch stays.
- Another Emacs in which the same Conversation runs is not seen.
- A Buffer with unsaved text of a file of the Worktree is not named.
- A copied ignored file whose original is gone, or changed since, does not count.
- More, on commits and filters, is in epic-3-story-4-task-2.md.
