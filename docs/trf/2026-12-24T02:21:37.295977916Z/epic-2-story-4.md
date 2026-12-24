---
reviewed: false
---

# Tasks

The command that stops a Conversation, there since epic 1, stops the one whose view it is run from, or the one on whose line in the list point is, and asks nothing. An Extension stops one by its session_id.

What was looked at first, as ADR-15 asks: the command as epic 1 made it, which finds the running Conversations, asks which where several run, and drops what is under way; and remapping the command in the list's keymap, which M-x passes over (knowledge base, emacs-windows-and-messages.org, "M-x runs a command that a keymap remaps").

## Task 1: Stop a Conversation from its view, or by its session_id

C-c C-k in the view, and the command by name there, stop the view's Conversation. An Extension calls the same function with a session_id. Its plan is epic-2-story-4-task-1.md.

Records:
- UI-66: The command that stops a Conversation, its view
- UI-63: The reply once a Conversation is stopped, its words and case 2, in the view
- IO-59: What an Extension can do with a Conversation, stop
- UC-59: Get the model's answer in a Conversation, Extension 1b
- DD-20: Conversation status
- ADR-16: Build the harness's own features as Extensions, Decision

## Later tasks

- Task 2: Stop the Conversation on whose line in the list point is, with C-c C-k and with the command by name. It waits for the record keeper's answer on how the core learns whose line that is, and for story 3, task 2. (UI-66; UI-63, case 2; IO-59.)

## Known gaps until later work

- Until epic 5, no question in the view names C-c C-k, so the key always stops. (UI-66.)
