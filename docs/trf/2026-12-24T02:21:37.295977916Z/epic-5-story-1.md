---
reviewed: 0379b13
---

# Tasks

A model asks to set a variable for every Buffer. The user sees the change in the view, and approves or refuses it.

What was looked at first, as ADR-15 asks: customize-set-variable, set-default-toplevel-value, default-toplevel-value, risky-local-variable-p, indirect-variable, make-local-variable, read-from-string, and custom-variable-type, in the knowledge base, emacs-describing.org, "Which variables Emacs marks as risky, and which cannot be set", "Setting a variable as Customize does, and what a let around it hides", and "A variable that declares no type fits any value". Emacs does all of it but the question.

## Task 1: Check a change to a variable, and make it

Two functions beside the Tools: one checks a request and gives the value there now, the other makes the change. No model is offered them yet. Its plan is epic-5-story-1-task-1.md.

Records:
- IO-66: Arguments and results of the Tools that change Emacs, set_variable, all but buffer
- BR-61: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky, Examples 1 to 3

## Task 2: Ask in the core

set_variable is declared, and a Conversation whose model requests it asks. An Extension reads the change and answers it; the change is made or refused, the answer goes into the transcript, and the model is told. Its plan is epic-5-story-1-task-2.md.

Records:
- UC-62: Let a model change the running Emacs, Main success scenario, and Extensions 1a, 3a, and 3c
- UC-99: Get the model's answer in a Conversation, Extension 2b
- BR-17: User source state changes only by a change the user approved, Example 3
- BR-28: An Approval covers one exact change
- BR-29: The running Emacs is changed by one Conversation at a time, Example 1
- BR-44: A Tool's operation ends once, and in time, Example 3
- BR-49: A request to a Tool is checked whole before the user is asked, Example 2
- IO-61: Canonical transcript Approval encoding
- IO-66: Arguments and results of the Tools that change Emacs, the paragraph on the writer
- IO-64: What an Extension can do with a Conversation, answer, and Each field: asks, operation, arguments, before, and approved
- DD-25: Conversation status, asking

## Task 3: Ask in the view

The view shows the question, C-c C-c on it approves, and C-c C-k refuses; the line of the request then says what became of the change, and a user who is elsewhere is told that the Conversation asks. The user can try the story once this is done. It comes after epic 2, user story 4, which gives the view C-c C-k. Its plan is epic-5-story-1-task-3.md.

Records:
- UI-81: The question before the running Emacs is changed, for a variable in every Buffer, and case 1
- UI-141: The view of one Conversation, case 3, all but undone
- UI-76: The notice that a Conversation asks before it changes Emacs
- UI-140: The command that stops a Conversation, "it answers the question"
- IO-64: What an Extension can do with a Conversation, Each field: shown, line, and tool-call-id
- BR-28: An Approval covers one exact change, Example 3

No later task is foreseen.

## Known gaps until later work

- Until user story 2, the user puts a value back by hand, or asks for it.
- Until user story 5, set_variable takes no Buffer, and a request that names one gets "unknown argument: buffer".
- Between task 2 and task 3 a Conversation can ask, and no view lets the user answer: they can only stop it.
