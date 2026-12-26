---
reviewed: fae1be8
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
- UI-141: The view of one Conversation, case 3, undone
- IO-68: What an Extension can do with a Conversation, undo, and Each field: tool-call-id, undone, changed, no-change, and failed
- IO-65: The events an Extension can follow, Each field: type, undone

No later task is foreseen.

## Found by the review of d361fc9, to be fixed

1. Undoing to "no value" acts on the current Buffer's own value: where that Buffer has one, it is lost, the change stays, and the user is told "Undone". Against BR-30, UC-64 (3b, Minimal guarantee), IO-68 (undone). To be made in a Buffer without a value of its own, and tested there.
2. An undo is told of as made without comparing the value now with the one before: a `:set` that declines without an error, or `:set #'set` from a Buffer with its own value. Against IO-68 (undone). Where the value is not what it was before, it is not undone and can be tried again; the reply is UI-84's "Not undone: [variable] is now [value]" (inference: no record names the case). The approving of a change is to be looked at for the same two faults.
3. The line that gains ", undone" is put in by writing again all that follows it, so another window on a later part of the view, and the mark, move. Against UI-141. Only that line is to be changed.
