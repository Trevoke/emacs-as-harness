---
reviewed: fae1be8
---

# Tasks

The model names a Buffer, and the variable is set there alone, asked about and undone as before.

What was looked at first, as ADR-15 asks: `setopt-local` sets a user option in one Buffer, by the option's own function where that takes a Buffer; `buffer-local-toplevel-value` gives a Buffer's own value outside every `let`. Both are in emacs-describing.org, "Setting a user option in one Buffer". What may be set is what user story 1 has.

## Task 1: Set a variable in one Buffer

Its plan is epic-5-story-5-task-1.md.

Records:
- UC-64: Let a model change the running Emacs, Main success scenario and Extensions 1a, 3b, and 3c, for one Buffer
- IO-105: Arguments and results of the Tools that change Emacs, Each field: buffer, and the errors for a Buffer
- UI-116: The question before the running Emacs is changed, first example
- UI-141: The view of one Conversation, case 3, for one Buffer
- UI-84: The reply once a change is undone, or not, for one Buffer
- IO-92: What an Extension can do with a Conversation, Each field: no-change, for a Buffer killed since
- ADR-17: Keep the harness's Tools out of minibuffers, for set_variable
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for set_variable

No later task is foreseen.

Known from task 1: undoing for an option whose own function takes the Buffer takes the value away without calling that function; a Buffer's name with a backslash before a character that cannot be seen loses the backslash in the question.
