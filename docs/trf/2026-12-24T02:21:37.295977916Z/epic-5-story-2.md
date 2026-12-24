---
reviewed: false
---

# Tasks

With point on a change in the view, the user undoes it. The variable gets its value from before, or no value again; where it was changed since, it stays, and the user is told what it is now.

What was looked at first, as ADR-15 asks: customize-set-variable with the old value, which has an option's own function undo what it did, and what Customize then records, in the knowledge base, emacs-describing.org, "Setting a variable back as Customize does leaves marks of its own". Emacs has no undo for a variable; what epic-5-story-1 wrote for a change that fails serves here too.

## Task 1: Undo a change to a variable

An Extension undoes a change by its tool_call_id, and the user by a command on its line. The line and the event say so. Its plan is epic-5-story-2-task-1.md. It begins by moving the citations TRF-57 made old.

Records:
- UC-64: Let a model change the running Emacs, Extension 3b
- BR-30: Undoing a change keeps what was changed after it
- UI-85: The command that undoes a change to Emacs
- UI-84: The reply once a change is undone, or not
- UI-80: The view of one Conversation, case 3, undone
- IO-68: What an Extension can do with a Conversation, undo, and Each field: tool-call-id, undone, changed, no-change, and failed
- IO-65: The events an Extension can follow, Each field: type, undone

No later task is foreseen.
