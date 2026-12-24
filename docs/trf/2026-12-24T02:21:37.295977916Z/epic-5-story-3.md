---
reviewed: false
---

# Tasks

A model asks to bind a key to a command, in global-map or in a keymap it names. The user sees what the key runs there now, approves or refuses, and can undo it. It comes after user story 2, whose undoing it takes over.

What was looked at first, as ADR-15 asks: key-valid-p, key-parse, key-description, lookup-key, define-key with its argument REMOVE, commandp, and keymapp, in the knowledge base, emacs-describing.org, "Binding a key in a keymap, and taking the binding away again". They do all of it but one thing: the empty prefixes that a longer key leaves are taken away by hand.

## Task 1: Check a key and its command, bind it, and undo that

Three functions beside those of set_variable check a request, give its arguments as they are shown, and bind the key; the last returns what undoes it. No model is offered them yet. Its plan is epic-5-story-3-task-1.md. It rests on questions 5 to 10 of epic-5.md.

Records:
- IO-66: Arguments and results of the Tools that change Emacs, bind_key
- BR-62: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user, Examples 4 and 5
- BR-49: A request to a Tool is checked whole before the user is asked, Example 3
- BR-30: Undoing a change keeps what was changed after it, for a key

## Later tasks

- Task 2: Ask about a key. bind_key is declared, and the question, the line, the notice, and the replies to undoing name the key and its keymap where they now name a variable; tried in a throwaway Emacs, also with the model at the endpoint docs/knowledge-base/emacs-test-tools.org gives. (UC-62; UI-82, its example for a key; UI-80, case 3 and its example of a refusal; UI-76; UI-77; IO-64, Each field: operation and arguments.)

## Known gaps until later work

- A binding that a minor mode's or a major mode's keymap hides is made all the same, and nobody is told (epic-5.md, question 11).
