---
reviewed: false
---

# User stories

These are the user stories of UC-62: Let a model change the running Emacs, which supersedes the UC-37 that epics.md names. UC-38: Have a model build an Extension, is planned later, with what epics.md, "Order", brings forward of epics 3 and 4.

A record named with sections is reified by a user story in those sections only. ADR-15: Use what Emacs and its packages have before writing our own, and ADR-16: Build the harness's own features as Extensions, hold for every user story here. So does BR-17: User source state changes only by a change the user approved, Example 3.

They rest on epic 2: the view, and C-c C-k in it (epic 2, user story 4). Nothing here rests on the list, or on resuming, which comes after user story 1.

## User story 1: Set a variable once the user approves

The user asks for a change, such as longer lines, and the model asks to set a variable for every Buffer. The view shows the variable, its value now, and the value to come. C-c C-c on the question approves, and C-c C-k refuses; the transcript keeps the answer, and the model is told. A user who is elsewhere is told that the Conversation asks. A variable a model may not set is refused without a question. This is the earliest the user can try.

Records:
- UC-62: Let a model change the running Emacs, Main success scenario, for a variable, and Extensions 1a, 3a, and 3c
- UC-59: Get the model's answer in a Conversation, Extension 2b
- BR-61: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky, Examples 1 to 3
- BR-28: An Approval covers one exact change
- BR-29: The running Emacs is changed by one Conversation at a time, Example 1
- BR-44: A Tool's operation ends once, and in time, Example 3
- BR-49: A request to a Tool is checked whole before the user is asked, Example 2
- UI-81: The question before the running Emacs is changed, for a variable in every Buffer, and case 1
- UI-76: The notice that a Conversation asks before it changes Emacs
- UI-80: The view of one Conversation, case 3, all but undone
- UI-66: The command that stops a Conversation, "while a question that names that key is open in the view, it answers the question"
- IO-63: Arguments and results of the Tools that change Emacs, set_variable, all but buffer
- IO-61: Canonical transcript Approval encoding
- IO-64: What an Extension can do with a Conversation, answer, and Each field: asks, operation, arguments, before, approved, and tool-call-id
- DD-11: Tool effect, changesEmacs
- DD-20: Conversation status, asking
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision, the declared Tools
- UL-13: Approval

## User story 2: Undo a change

With point on a change in the view, the user undoes it with a command. The variable gets its value from before, or no value again, and the user is told; where it was changed since, it stays, and the user is told what it is now. The model is told nothing.

Records:
- UC-62: Let a model change the running Emacs, Extension 3b
- BR-30: Undoing a change keeps what was changed after it
- UI-24: The command that undoes a change to Emacs
- UI-77: The reply once a change is undone, or not
- UI-80: The view of one Conversation, case 3, undone
- IO-64: What an Extension can do with a Conversation, undo, and Each field: undone, changed, and no-change
- IO-65: The events an Extension can follow, Each field: type, undone

## User story 3: Bind a key once the user approves

The model asks to bind a key to a command, in global-map or in a keymap it names. The user sees what the key runs now, approves or refuses, and can undo it, as for a variable. A key, a command, or a keymap that is none, and a keymap of the harness's own, give the model an error without a question.

Records:
- UC-62: Let a model change the running Emacs, for a key
- BR-61: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky, Examples 4 and 5
- BR-49: A request to a Tool is checked whole before the user is asked, Example 3
- UI-81: The question before the running Emacs is changed, for a key
- UI-77: The reply once a change is undone, or not, for a key
- IO-63: Arguments and results of the Tools that change Emacs, bind_key

## User story 4: Set a variable in one Buffer

The model names a Buffer, and the variable is set there alone, asked about and undone as before. A minibuffer, and a Buffer that may hold passwords, give the model an error without a question.

Records:
- IO-63: Arguments and results of the Tools that change Emacs, buffer, and the errors for a Buffer
- UI-81: The question before the running Emacs is changed, first example
- UI-77: The reply once a change is undone, or not, for a variable in one Buffer
- ADR-17: Keep the harness's Tools out of minibuffers, for set_variable
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for set_variable

## User story 5: Approve a change while another is being made

Where making a change itself asks the user something, as an option's own function may, a second change the user approves meanwhile is made after the first.

Records:
- BR-29: The running Emacs is changed by one Conversation at a time, Example 2

## Questions for the record keeper, settled by TRF-52

All five are settled: the record keeper agreed to each recommended answer, and the answers stand in TRF-52, accepted. The questions are kept as they were asked, with the records of that time. Question 1 is settled by IO-63, the paragraph on the writer; 2 by IO-64, undo and Each field: tool-call-id, and IO-65, undone; 3 by UI-80, case 3; 4 by UI-80, case 3, and UI-81; 5 by IO-63, Each field: error.

1. **Can an Extension declare a Tool of its own that changes Emacs?** IO-40: The form that declares a Tool, takes the effect changes-emacs, but its function can give only a result or an error, and not what is there now and how to make the change, which the question needs. UI-74: The question before the running Emacs is changed, has words for a variable or a key alone. Example: an Extension declares load_theme, and a model requests it. Recommended: not yet. Only set_variable and bind_key are asked about; any other Tool with that effect is refused with "the user did not approve this change", as today. It is taken up again with UC-38: Have a model build an Extension. Needs a sentence in IO-40.
2. **How does a view undo a change?** IO-62: What an Extension can do with a Conversation, has no function that undoes, and a line in `shown` does not say which change it is; ADR-16: Build the harness's own features as Extensions, has the view use only what an Extension can. Example: two changes to fill-column in one view, and the user undoes the second. Recommended: a line of a change that was made is given with the change's identifier, its tool_call_id, and a sixth function, `emacs-as-harness-undo`, takes session-id and that identifier. Needs a successor of IO-62.
3. **What does the view show of a change once it is answered?** The question goes, and UI-72: The view of one Conversation, leaves the line `set_variable fill-column`, without values, also for one that was refused. Example: the user scrolls back to undo a change, and finds two lines that are the same. Recommended: the line then says `set_variable fill-column in every Buffer: 70 → 80`, with `, refused` after it where the user refused, and `, undone` where it was undone. Needs a case in UI-72.
4. **What does "in every Buffer" promise?** IO-60: Arguments and results of the Tools that change Emacs, sets the default value, which a Buffer with a value of its own does not take. Example: notes.org has its own fill-column, 70. The user approves "fill-column in every Buffer: 70 → 80", and notes.org stays at 70. Recommended: say `fill-column in every Buffer without its own value: 70 → 80`. Needs a successor of UI-74. Until then the words stay as they are.
5. **Is a value of the wrong type asked about?** Emacs sets a user option to any value; only its declaration says which fit. Example: a model asks to set fill-column to "abc", a string. The user is shown `70 → "abc"`, and once they approve, filling text fails with an error. Recommended: the model gets the error "value does not fit [target]" and the user is not asked, for a user option whose declared type Emacs finds not to match. Needs an error in IO-60.

## Rare cases, for later

- An option a library declares is unknown to Emacs until the library is loaded, unless Emacs autoloads it: a model gets "no variable auto-revert-interval" before autorevert is loaded.
- A value of many thousand characters is shown whole in the question, since UL-13: Approval, has the change shown in full.
