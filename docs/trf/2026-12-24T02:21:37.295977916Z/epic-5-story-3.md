---
reviewed: false
---

# Tasks

A model asks to bind a key to a command, in global-map or in a keymap it names. The user sees what the key runs there now, approves or refuses, and can undo it. It comes after user story 2, whose undoing it takes over.

What was looked at first, as ADR-15 asks: key-valid-p, key-parse, key-description, lookup-key, define-key with its argument REMOVE, commandp, and keymapp, in the knowledge base, emacs-describing.org, "Binding a key in a keymap, and taking the binding away again". They do all of it but one thing: the empty prefixes that a longer key leaves are taken away by hand.

## Task 1: Check a key and its command, bind it, and undo that

Three functions beside those of set_variable check a request, give its arguments as they are shown, and bind the key; the last returns what undoes it. No model is offered them yet. Its plan is epic-5-story-3-task-1.md.

Records:
- IO-67: Arguments and results of the Tools that change Emacs, bind_key
- BR-63: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user, Rule and Examples 4, 5, and 7 to 10
- BR-49: A request to a Tool is checked whole before the user is asked, Example 3
- BR-30: Undoing a change keeps what was changed after it, for a key

## Task 2: Ask about a key

bind_key is offered to a model. The question, the line, the notice, and the replies to undoing name the key and its keymap where they now name a variable and every Buffer. Tried in a throwaway Emacs, also with a real model. Its plan is epic-5-story-3-task-2.md.

Records:
- UC-64: Let a model change the running Emacs, for a key
- IO-67: Arguments and results of the Tools that change Emacs, bind_key, and Each field: description
- UI-82: The question before the running Emacs is changed, its example for a key
- UI-80: The view of one Conversation, case 3 and its example of a refusal
- UI-76: The notice that a Conversation asks before it changes Emacs, for a key
- UI-84: The reply once a change is undone, or not, for a key
- IO-68: What an Extension can do with a Conversation, Each field: operation, arguments, and before
- BR-28: An Approval covers one exact change, Example 3, for a key

No later task is foreseen.

## Known gaps until later work

- A binding that a minor mode's or a major mode's keymap hides is made all the same, and nobody is told (epic-5.md, question 11).
