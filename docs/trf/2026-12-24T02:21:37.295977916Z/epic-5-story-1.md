---
reviewed: false
---

# Tasks

A model asks to set a variable for every Buffer. The user sees the change in the view, and approves or refuses it.

What was looked at first, as ADR-15 asks: customize-set-variable, set-default-toplevel-value, default-toplevel-value, risky-local-variable-p, indirect-variable, make-local-variable, and read-from-string, in the knowledge base, emacs-describing.org, "Which variables Emacs marks as risky, and which cannot be set" and "Setting a variable as Customize does, and what a let around it hides". Emacs does all of it but the question.

## Task 1: Check a change to a variable, and make it

Two functions beside the Tools: one checks a request and gives the value there now, the other makes the change. No model is offered them yet. Its plan is epic-5-story-1-task-1.md.

Records:
- IO-60: Arguments and results of the Tools that change Emacs, set_variable, all but buffer
- BR-61: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky, Examples 1 to 3

## Later tasks

- Task 2: Ask in the core. set_variable is declared; the Conversation asks, an Extension reads the change and answers it, and the answer is in the transcript and with the model. (UC-62; UC-59, Extension 2b; BR-28; BR-29, Example 1; BR-44, Example 3; IO-61; IO-62; DD-20.) It rests on question 1 of epic-5.md. The change is made outside whatever the harness binds while a Tool's function is at work.
- Task 3: Ask in the view. The question, its two keys, the reply to a message sent before an answer, and the notice to a user who is elsewhere. (UI-74; UI-76; UI-66.) It comes after epic 2, user story 4, which gives the view C-c C-k. With it the user can try the story.

## Known gaps until later work

- Until user story 2, the user puts a value back by hand, or asks for it.
- Until user story 4, set_variable takes no Buffer, and a request that names one gets "unknown argument: buffer".
