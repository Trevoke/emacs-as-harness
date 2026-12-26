---
reviewed: 9a5c078
---

# Tasks

The command that stops a Conversation, there since epic 1, stops the one whose view it is run from, or the one on whose line in the list point is, and asks nothing. An Extension stops one by its session_id.

What was looked at first, as ADR-15 asks: the command as epic 1 made it, which finds the running Conversations, asks which where several run, and drops what is under way; and remapping the command in the list's keymap, which M-x passes over (knowledge base, emacs-windows-and-messages.org, "M-x runs a command that a keymap remaps").

## Task 1: Stop a Conversation from its view, from its line, or by its session_id

C-c C-k in the view and in the list, and the command by name there, stop the Conversation the user is at. An Extension calls the same function with a session_id. It comes after story 3, task 2, which has the list say whose line point is on. Its plan is epic-2-story-4-task-1.md.

Records:
- UI-66: The command that stops a Conversation
- UI-63: The reply once a Conversation is stopped, its words and case 2
- IO-64: What an Extension can do with a Conversation, stop, and Each field: at
- UC-59: Get the model's answer in a Conversation, Extension 1b
- DD-20: Conversation status
- ADR-16: Build the harness's own features as Extensions, Decision

No later task is foreseen.

## Task 2: Four small changes for the close

C-c C-k on a Project's name stops nothing, the view says why a command did not run, the review says that it is being prepared, and six more options are closed to a model (TRF-89). Its plan is epic-2-story-4-task-2.md. Task 1 was reviewed at 18ff10f.

## Task 3: The reply to a merge is said last

It mends what the review of task 2 found: epic-2-story-4-task-3.md.

## Known gaps until later work

- Until epic 5, no question in the view names C-c C-k, so the key always stops. (UI-66.)

## Owed from its review

Built with epic-5-story-1-task-3.md, as a first step of its own, since that task changes the views' file; this story is reviewed once they are in.

- A view opens where a function that follows events stopped the Conversation at the event started. (**UC-56: Inspect a project read-only**, Main success scenario step 2; **IO-64: What an Extension can do with a Conversation**, the paragraph after the fields.)
- A test that stopping by session_id says nothing where no Conversation runs. (**IO-64: What an Extension can do with a Conversation**, Format, stop.)
