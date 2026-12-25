# Tasks

The user is done with a Worktree and takes it away, with one command on one Conversation. The Conversation, its transcript, and its Snapshots stay.

## Task 1: Remove a Worktree

Records, the last three by their successors once the questions are settled:
- UI-19: The command that removes a Worktree
- BR-69: A Worktree's branch goes with it once merged
- ADR-10: Let the harness, not a model's command, write to Git
- UC-35: Remove a Worktree
- BR-68: No Worktree with unmerged work is removed without the user's agreement
- UI-109: The question before unmerged work is removed

What is there already: the review finds the changes not merged and all that is left out of them; `emacs-as-harness--remove-worktree` takes away a Worktree no model has worked in, but passes over every error of Git's.

## What the records settle

| What | What becomes of it | Record |
|---|---|---|
| Changes not merged | Lost, once the user agrees | BR-68 |
| Snapshots | They stay, for good | UC-35, step 2 |
| The branch harness/[session_id] | Deleted with the Worktree | BR-69 |
| A branch the user made there | It stays | BR-69, Example 2 |
| Forks | Nothing: each has its own Worktree and branch | IO-88 |
| The Conversation, open or not | It stays; from then on it reads the Project's own files, and its edits and commands are refused | UI-19; BR-67, Example 2; BR-76, Example 3; BR-26, Example 2 |
| A Conversation that is running | Its Worktree is not removed | UC-35, Precondition |

# Questions for the record keeper

All are needed before task 1.

## 44. What does a fork's review show once its source's Worktree is gone?

Example: the model changed `a.el` in ses_123, and you did not merge it. You remove that Worktree, and later fork ses_123 at its last answer. As IO-88: Where a Worktree and its branch are has it, the fork begins with the Snapshot: `a.el` has the change, but the review says 'No changes.', and you cannot merge it. Tried with Git: the commit the source was reviewed against is still there after the Worktree and the branch are gone, held by the Snapshot, and against it the change is seen.

In bb a fork works in its source's own directory by default; given a new worktree, it starts from the project's base branch, without the source's changes.

Recommendation: the fork begins with what the source was reviewed against at that answer, whether or not the source's Worktree is still there. Only where the source had none at that answer does it begin with the Snapshot. A successor of IO-88, the paragraph on the writer.

## 58. What are you asked before work is lost, and what counts as lost?

UI-109: The question before unmerged work is removed counts the files with changes not merged. The review also names files that cannot be merged at all: those Git ignores, new ones over 50 MB, and Git repositories a command made. UC-35: Remove a Worktree, Extension 1a, has you asked for all "work found nowhere else".

Example: you merged everything, and the model has also written `paths.local.el`, which Git ignores. As UI-109 stands, the Worktree goes without a question, and the file with it.

bb removes a worktree without looking for uncommitted changes; an open issue of theirs asks for a warning.

- a. Where anything would be lost, the harness first shows the review, with the diff and the lines that name what is left out, and asks beside it. Files a command built, as `.elc` files, count too, so after many builds you are asked although all is merged. The ignored files copied from the Project count only where they were written since.
- b. Only changes not merged count, as UI-109 stands.

Recommendation: a. A successor of BR-68: No Worktree with unmerged work is removed without the user's agreement, whose rule adds the files the review names as left out, and one of UI-109, which has the review shown and says:
- 'This loses unmerged changes in [number] files. Remove it? (yes or no) ', and 'in 1 file' for one
- where files are left out as well: 'This loses unmerged changes in [number] files, and the files left out. Remove it? (yes or no) '
- where only such files would be lost: 'This loses the files left out. Remove it? (yes or no) '
- where no commit of the harness is left on the branch: 'It cannot be told what this loses. Remove it? (yes or no) '

## 59. What are you told once a Worktree is removed, or is not?

No record has the words, and UC-35 has no extension for a Worktree that cannot be removed.

Example: you run the command on the line of a Conversation whose model is still at work.

bb puts a removal off while a thread is still active.

Recommendation: a UI record of its own, for the echo area: 'Worktree removed.'
- where the Conversation is running or asking: 'Not removed; this Conversation is still running.'
- where it has no Worktree: 'This Conversation has no Worktree.', as the review says it
- where it cannot be removed: 'Not removed: [what Git says].'

And a successor of UC-35 with these three as extensions. In the last the branch stays.

# Settled as inferences

- Nothing is removed by itself after a merge: the Conversation goes on in its Worktree, and the user removes it. (UC-35, step 1; UI-19.)
- "Not yet merged" is what the review shows: the user's own commits in the Worktree count, the harness's do not. (BR-68, Rule; UI-121: The review of a Worktree's changes.)
- Where the Worktree is on another branch than its own, what its own branch holds and was not merged counts as well, since that branch goes. (BR-68; BR-69.) `git worktree remove` said nothing of it in a trial.
- While the question is open the user can send a message, or a file can change. The harness looks once more after the answer: where the Conversation runs, nothing is removed, and where the changes are others, it asks again. (UC-35, Minimal guarantee.)
- Folders in the Worktree that cannot be written, as those of Go's module cache, are made writable first: otherwise Git stops halfway, with the files still there and the Worktree off its list. (UC-35, Success guarantee; `docs/knowledge-base/git-snapshots.org`, "A folder without write permission keeps a Worktree from being removed".)
- A Buffer that visits a file of the Worktree stays, with its text. The command says nothing of it.
- A Conversation that is not open is resumed first, since the command runs in the view and in the list. (UI-19.)

Known, and left:
- Snapshots are never deleted, so the Project's repository grows. By hand, for one Conversation, after which it cannot be forked: `git for-each-ref --format='delete %(refname)' refs/emacs-as-harness/ses_123/ | git update-ref --stdin`. It belongs to deleting a Conversation, for which there is no use case.
- Where the user deleted the Worktree's directory by hand, the harness takes the Conversation for one without a Worktree, and the branch stays.
- Another Emacs in which the same Conversation runs is not seen.
