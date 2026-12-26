---
carried-out: a977ebe
---

It comes after task 1, whose Snapshots it forks from. Questions 35 and 36 of epic-3.md are needed before it; the steps are written for the answers recommended there. The tests follow `docs/knowledge-base/writing-tests.org`.

Looked at first, as ADR-15 asks:
- Git: `worktree add` from one commit and `read-tree` of another give the files of a Snapshot as uncommitted changes (`docs/knowledge-base/git-snapshots.org`, "A snapshot leaves the working tree, index and branch alone"). vc's own commands ask in the minibuffer.
- Our code: `emacs-as-harness--make-worktree` and `--remove-worktree`, `--write-canonical-transcript`, and `emacs-as-harness--resume`, which opens a Conversation from a transcript.
- Text properties are not needed to know the answer at point: `emacs-as-harness-views--items` has where each item of a view ends.

1. Keep where a Conversation was forked. `emacs-as-harness--read-transcript` calls a drawer in the Branches section a fault now. Have it accept one there, with both fields, `source_answer` a number from 1, and give it back; anything else is a fault at its line. The Conversation keeps it. (**IO-27: Canonical transcript fork encoding**, Format, Each field, and Example, refused.)

2. Find the answer. The core is given how many of the shown assistant messages there are up to point, and counts them in the Conversation's messages by the same rule as `emacs-as-harness--shown-messages`. (**UI-103: The command that forks a Conversation**, "at the answer at point, or at the last answer where point is on none".)
   - An answer is an assistant message without tool_calls. Text that came with Tool requests is shown alike and is none, so point there is on none.
   - Its number counts answers alone, as task 1 counts them for the Snapshot.
   - Take it from the messages Emacs holds, not from the file: the source may be running.

3. Find the commits. (**UC-97: Fork a conversation with its files**, Main success scenario step 2 and Extension 1a; **IO-93: Where a Worktree and its branch are**, the paragraph on the writer.)
   - The Snapshot is what `rev-parse -q --verify --end-of-options [ref]^{commit}` gives in the Project for the message's `snapshot`. No field, a ref that does not begin with `refs/emacs-as-harness/`, or one that is gone: the answer has none.
   - The branch begins with what the source's changes were reviewed against at that answer: `rev-list -1 --first-parent --skip=1` with the review's `--committer`, from the Snapshot. The first it would find is the Snapshot itself, so one is skipped. Not what the source is reviewed against now: after a merge that would show the merged work as taken away.
   - Where the Conversation the ref names has no Worktree, or nothing is found, the branch begins with the Snapshot itself, and the fork has no changes yet.

4. Have `emacs-as-harness--make-worktree` make a fork's Worktree too, given these two commits in place of the one it makes itself. (**UC-97**, step 2 and Extension 2a; **IO-93**, Format.)
   - `worktree add --no-checkout -b [branch] [directory] [begin]`, then in the Worktree `read-tree -u --reset [Snapshot]` and `reset -q`. With 30,000 files that took 1.6 seconds, and 2.0 without `--no-checkout`. Emacs is held for it, as at a start.
   - Whatever fails or is quit in these three, `--remove-worktree` takes away what was made.
   - The words before what Git says are UI-104's now; a fork's are UI-143's, case 2. Where the directory would be in the Project they are the same. Nothing is said of files left out.

5. Write the fork's transcript. (**UC-97**, step 3 and Extensions 2a and 2b; **IO-102: Canonical Org transcript encoding**, Each section; **IO-27**, Example; **IO-45: Canonical transcript message encoding**; **IO-23: Canonical transcript Tool call encoding**.)
   - First an empty one, as at a start; then the Worktree; then all of the text in one write. `emacs-as-harness--append-drawer` writes the whole file for each drawer, which is slow for a long Conversation; have both make a drawer's text by one function.
   - The messages up to the answer, the answer included, each with its `snapshot`, so that the fork can be forked at them too. Of each Tool call its request and what answered it.
   - The Approvals section stays empty: they were given to the source.
   - The Branches section has the source's session_id and the answer's number. The source's transcript is only read, if at all.
   - Where the first write fails, nothing else is made; where a later step fails or is quit, the Worktree, its branch, and the transcript go.

6. Open it with `emacs-as-harness--resume`, given the source's model provider and the event 'forked in place of 'resumed. `emacs-as-harness-views--follow` opens a view for it as for 'resumed. It waits for the user; changes to Emacs that the source made cannot be undone from it. (**UC-97**, step 4; **IO-65: The events an Extension can follow**, Each field: type; question 35.)

7. Write the command `emacs-as-harness-fork-conversation`, with C-c C-f in the view's keymap, and its replies. (**UI-103**, its words; **UI-143: The reply where a Conversation cannot be forked**, cases 1 to 3; question 36.)
   - Outside a view it signals an error as the view's other commands do.
   - Where the transcript cannot be created: 'Cannot fork here: [transcript path] cannot be created.'

8. Write these tests, and no more, in `test/emacs-as-harness-worktree-test.el`, by the key in the view, with a mock provider. (**UC-97**.)
   - One source that can edit, with an uncommitted change of the user's as it began, three answers, and an edit of the model's before each: a file changed, one new, one deleted. Fork at the second, while the source runs. The files are those of the second answer; the review shows the model's first two edits and not the user's change; the transcript is compared whole; the view waits. Then a message in the fork: the provider is sent the messages up to there, and an edit changes the fork's file alone. The source's transcript, files, index, and branch, and the Project's, are as before. (Main success scenario and Minimal guarantee; **IO-27**, Example.)
   - A table of where point is, and the answer forked at: on an answer's role and in its text; on a user message; on a Tool's line; on text that came with a Tool request; in the field. (**UI-103**, its words.)
   - A table of what a fork begins with: the source only reads; the source merged after the answer; a fork of a fork at an answer of its source; a Project without a commit. The review of each. (**IO-93**, the paragraph on the writer.) The row of the merge is written once the merge is built.
   - A table of refusals, each with its reply, and no transcript, Worktree, branch, or Conversation left: no Snapshot; its ref gone; no answer yet; the Worktree's directory in the Project; a directory that cannot be made; `read-tree` that fails; a transcript that cannot be created, and one that cannot be written the second time. (Extensions 1a, 2a, and 2b; **UI-143**, cases 1 to 3.)
   - The fork resumed in another Emacs: its messages, its source, its Worktree; its next answer's Snapshot is the third under its own session_id. A table of Branches sections at fault, with the line. (**IO-27**, Example, refused; **UC-95: Resume a conversation**, step 2 and Extension 2a.)

9. Try it in a terminal Emacs with a HOME of its own, in a throwaway repository, with the mock provider: fork at the first of two answers, go on in both, and review both. (**UC-97**, Main success scenario.)

10. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-97**.)

Known, and left:
- The ignored files the Project names are not copied until task 3, and the list shows a fork as any other Conversation until task 4.
- The folders of submodules and of other repositories in the Project are empty in the fork's Worktree. Files over 50 MB that were left out of the Snapshot are not there, and the user is not told.
- Emacs killed between the empty transcript and the last write leaves a Worktree and a transcript without a message, which resuming offers as 'no message yet'.
- Tool results the fork keeps speak of files as they were when the source read them.
