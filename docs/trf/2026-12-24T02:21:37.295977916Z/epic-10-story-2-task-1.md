---
carried-out: 7211ddb
---

In the window of an Artifact, the keys and commands of its Conversation's view work on that Conversation.

It comes after epic-10-story-1-task-2.md, and before epic-10-story-3-task-1.md: today `emacs-as-harness-stop-conversation`, run in an Artifact, stops the one Conversation that runs, which may be another than the Artifact's.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own**, and the code as it stands. Tried on a copy with the steps below, in a new repository with a Worktree: stop, fork, review, and removal did what they do in the view, with the same replies.

- Stopping needs nothing new in the core. `emacs-as-harness-session-id-at-point-function`, which the list sets, makes the command take a Buffer for one of that Conversation, with "This Conversation is not running." where it is not; `emacs-as-harness--project-here` goes by it too.
- The core must not go by `emacs-as-harness--shows-session-id` there: the review has it as well, and no record gives the review this.
- `emacs-as-harness-remove-worktree` knows an Artifact already. `emacs-as-harness-review` does too, but its key and M-x leave it out. Both leave the Artifact's directory behind: after the removal it named a folder that was gone.
- `emacs-as-harness--buffer-conversation` gives the Conversation of a view, a review, and an Artifact.
- `interactive` with several modes has M-x offer a command in each of them.

## Steps

1. The Artifact's keymap has C-c C-k, C-c C-f, and C-c C-r for the commands that stop, fork, and review; its Buffer sets `emacs-as-harness-session-id-at-point-function` to a function that gives its Conversation. C-c C-k is the command that stops, not the view's own that refuses or stops, so it answers no question. (**UI-166: The Artifact of a table or a chart**, "C-c C-k, C-c C-f, and C-c C-r run them there as in the view, but C-c C-k answers no question"; **IO-132: What an Extension can do with a Conversation**, Each field: at; **UI-139: The reply once a Conversation is stopped**, case 2; **BR-92: Nothing in an Artifact is run**, Example 3.)

2. The commands that fork and review take their Conversation from `emacs-as-harness--buffer-conversation`, and name the Artifact's mode beside the view's. The fork is at the last answer, which is what `emacs-as-harness-fork--answers-to-point` gives where there are no items of a view. (**UI-166**, "with point on no answer"; **UI-103: The command that forks a Conversation**, "at the last answer where point is on none"; **UI-105: The command that reviews a Worktree's changes**.)

3. `emacs-as-harness-views--set-directory` takes a session_id and gives the directory to every Buffer that shows that Conversation, by `emacs-as-harness--buffer-conversation`. Its three callers stay; the one that removes a Worktree no longer looks for the view, which may be closed while the Artifact is open. The Artifact sets its own as it is opened, by the same expression. (**UI-166**, "Its directory is that of the Conversation's view"; **UI-164: The view of one Conversation**, "The directory of that buffer".)

4. `emacs-as-harness-open-artifact` is named in extensions-guide.md, in the line of the functions to read with describe_symbol. Its docstring says already what it gives. (**IO-132**, Format, open, and "open gives t where it shows the Artifact".)

5. Write these tests, and no more, each seen failing first:
   - In an Artifact, by its keys, with a second Conversation running: C-c C-k stops the Artifact's own and not the other; again, it says "This Conversation is not running."; while its Conversation asks about a change, it stops it, and the change is not made.
   - C-c C-f in it, with two answers, makes a fork at the second; C-c C-r opens the review, and without a Worktree says "This Conversation has no Worktree."
   - With the view closed, removing the Worktree from the Artifact gives the Artifact the Project's root for its directory.
   - `emacs-as-harness-open-artifact` gives t for an Artifact, and nil for another id.

6. QA.org: in the table of keys, "view, Artifact" for C-c C-r and C-c C-f, and "view, list, Artifact" for C-c C-k; and "- [ ] In the chart of a Conversation that is at work, C-c C-k → "Stopped: [first message]", and the chart stays. C-c C-r and C-c C-f there do what they do in the view."

7. Run `elk test`, `elk test-4x`. The real model is not needed.

## Known, and left

- C-c C-f from the Artifact shows the fork in the other window, where the source's view was, as `pop-to-buffer` chooses. The Artifact beside it is still the source's: its line at the top has the same first message as the fork, and only its Buffer's name has the session_id.
- C-c C-r shows the review in the view's window; q there brings the view back.
- C-c C-u undoes no change from an Artifact: point is on no line of a change there.
- Not run: the test suite with these changes; a Project on another machine.
