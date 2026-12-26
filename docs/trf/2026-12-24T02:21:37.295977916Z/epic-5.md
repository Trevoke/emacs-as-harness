---
reviewed: false
---

# User stories

These are the user stories of UC-64: Let a model change the running Emacs, which supersedes UC-62, and before it the UC-37 that epics.md names, and of UC-98: Have a model write an Extension of one file. They are carried out in the order they have here. UC-89: Have a model build an Extension, comes after them, in epic-5-extensions.md, with what epics.md, "Order", brings forward of epics 3 and 4. Since 2026-12-26 it is user story 7, in epic-5-story-7.md.

A record named with sections is reified by a user story in those sections only. ADR-15: Use what Emacs and its packages have before writing our own, and ADR-16: Build the harness's own features as Extensions, hold for every user story here. So does BR-17: User source state changes only by a change the user approved, Example 3.

They rest on epic 2: the view, and C-c C-k in it (epic 2, user story 4). Nothing here rests on the list, or on resuming, which comes after user story 1.

## User story 1: Set a variable once the user approves

The user asks for a change, such as longer lines, and the model asks to set a variable for every Buffer. The view shows the variable, its value now, and the value to come. C-c C-c on the question approves, and C-c C-k refuses; the transcript keeps the answer, and the model is told. A user who is elsewhere is told that the Conversation asks. A variable a model may not set is refused without a question. This is the earliest the user can try.

Records:
- UC-64: Let a model change the running Emacs, Main success scenario, for a variable, and Extensions 1a, 3a, and 3c
- UC-99: Get the model's answer in a Conversation, Extension 2b
- BR-63: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user, Examples 1 to 3 and 6
- BR-28: An Approval covers one exact change
- BR-29: The running Emacs is changed by one Conversation at a time, Example 1
- BR-44: A Tool's operation ends once, and in time, Example 3
- BR-49: A request to a Tool is checked whole before the user is asked, Example 2
- UI-82: The question before the running Emacs is changed, for a variable in every Buffer, and case 1
- UI-76: The notice that a Conversation asks before it changes Emacs
- UI-141: The view of one Conversation, case 3, all but undone
- UI-140: The command that stops a Conversation, "while a question that names that key is open in the view, it answers the question"
- IO-67: Arguments and results of the Tools that change Emacs, set_variable, all but buffer
- IO-61: Canonical transcript Approval encoding
- IO-68: What an Extension can do with a Conversation, answer, and Each field: asks, operation, arguments, before, approved, and tool-call-id
- DD-11: Tool effect, changesEmacs
- DD-25: Conversation status, asking
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs, Decision, the declared Tools
- UL-13: Approval

## User story 2: Undo a change

With point on a change in the view, the user undoes it with a command. The variable gets its value from before, or no value again, and the user is told; where it was changed since, it stays, and the user is told what it is now. The model is told nothing.

Records:
- UC-64: Let a model change the running Emacs, Extension 3b
- BR-30: Undoing a change keeps what was changed after it
- UI-85: The command that undoes a change to Emacs
- UI-84: The reply once a change is undone, or not
- UI-141: The view of one Conversation, case 3, undone
- IO-68: What an Extension can do with a Conversation, undo, and Each field: undone, changed, no-change, and failed
- IO-65: The events an Extension can follow, Each field: type, undone

## User story 3: Bind a key once the user approves

The model asks to bind a key to a command, in global-map or in a keymap it names. The user sees what the key runs now, approves or refuses, and can undo it, as for a variable. A key, a command, or a keymap that is none, and one a model may not bind or change, give the model an error without a question.

Records:
- UC-64: Let a model change the running Emacs, for a key
- BR-63: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user, Examples 4, 5, and 7 to 10
- BR-49: A request to a Tool is checked whole before the user is asked, Example 3
- UI-82: The question before the running Emacs is changed, for a key
- UI-84: The reply once a change is undone, or not, for a key
- IO-67: Arguments and results of the Tools that change Emacs, bind_key

## User story 4: Have a model write an Extension of one file

In any Conversation the user asks for something small and new, and the model gives an Extension of one file whole. The harness tries it in a separate, confined Emacs; where it fails there, the model gets the error, and the user is asked nothing. Where it loads, the view shows its text, or what differs from the version before, with the functions it redefines, and asks. C-c C-c loads it, and it is loaded again whenever Emacs starts. The user can turn all Extensions off. Its tasks are in epic-5-story-4.md; the longer way, of more than one file, is in epic-5-extensions.md.

Records:
- UC-98: Have a model write an Extension of one file
- BR-31: An Extension is loaded only as the user reviewed it, once it loads elsewhere
- BR-66: The user is told what an Extension redefines
- BR-28: An Approval covers one exact change, for an Extension
- BR-29: The running Emacs is changed by one Conversation at a time, Example 1, for an Extension
- UI-135: The question before an Extension of one file is loaded
- UI-134: The reply once an Extension is loaded, or not
- UI-96: The command that turns Extensions off
- UI-76: The notice that a Conversation asks before it changes Emacs, for an Extension
- IO-108: Arguments and results of the Tools that change Emacs, load_extension
- IO-96: What the separate Emacs that tries an Extension can see
- IO-98: Which Extensions are loaded when Emacs starts
- IO-92: What an Extension can do with a Conversation, Each field: redefines, and no-change for an Extension
- IO-61: Canonical transcript Approval encoding, for an Extension
- IO-97: Where the user's Extensions are kept, all but guide
- IO-95: What a Confined command can see, Each field: system, and the paragraph on the writer
- ADR-10: Let the harness, not a model's command, write to Git, for the commit
- ADR-26: Confine commands with bubblewrap
- ADR-12: Evaluate a model's Emacs Lisp in a separate Emacs
- ADR-13: Recover from a broken Extension by starting without it
- UL-10: Extension
- UL-17: Confined command

## User story 5: Set a variable in one Buffer

The model names a Buffer, and the variable is set there alone, asked about and undone as before. A minibuffer, and a Buffer that may hold passwords, give the model an error without a question.

Records:
- IO-67: Arguments and results of the Tools that change Emacs, buffer, and the errors for a Buffer
- UI-82: The question before the running Emacs is changed, first example
- UI-84: The reply once a change is undone, or not, for a variable in one Buffer
- ADR-17: Keep the harness's Tools out of minibuffers, for set_variable
- ADR-18: Keep the harness's Tools out of password files and encrypted files, for set_variable

## User story 6: Approve a change while another is being made

Where making a change itself asks the user something, as an option's own function may, a second change the user approves meanwhile is made after the first.

The record keeper left it until after the prototype on 2026-12-25; BR-29 stands, and Example 2 is not yet reified. It needs a change that stops to ask the user something, who then goes to another view and approves there. Of the 1,276 options of Emacs and 29 of its libraries that a model may set, 111 have a function of their own, and none of these names a question itself; an Extension that asks as it loads fails in the separate Emacs, unless it asks only outside it. Where it does happen, the second change is made inside the first, and nothing the user did not approve is done; an Extension loaded so can be partly undone where the first one then fails. Its task is planned, in epic-5-story-6-task-1.md, at about 20 lines.

Records:
- BR-29: The running Emacs is changed by one Conversation at a time, Example 2

## Questions for the record keeper, settled by TRF-52

All five are settled: the record keeper agreed to each recommended answer, and the answers stand in TRF-52, accepted. The questions are kept as they were asked, with the records of that time. Question 1 is settled by IO-63, the paragraph on the writer; 2 by IO-64, undo and Each field: tool-call-id, and IO-65, undone; 3 by UI-141, case 3; 4 by UI-141, case 3, and UI-81; 5 by IO-63, Each field: error.

1. **Can an Extension declare a Tool of its own that changes Emacs?** IO-40: The form that declares a Tool, takes the effect changes-emacs, but its function can give only a result or an error, and not what is there now and how to make the change, which the question needs. UI-74: The question before the running Emacs is changed, has words for a variable or a key alone. Example: an Extension declares load_theme, and a model requests it. Recommended: not yet. Only set_variable and bind_key are asked about; any other Tool with that effect is refused with "the user did not approve this change", as today. It is taken up again with UC-89: Have a model build an Extension. Needs a sentence in IO-40.
2. **How does a view undo a change?** IO-62: What an Extension can do with a Conversation, has no function that undoes, and a line in `shown` does not say which change it is; ADR-16: Build the harness's own features as Extensions, has the view use only what an Extension can. Example: two changes to fill-column in one view, and the user undoes the second. Recommended: a line of a change that was made is given with the change's identifier, its tool_call_id, and a sixth function, `emacs-as-harness-undo`, takes session-id and that identifier. Needs a successor of IO-62.
3. **What does the view show of a change once it is answered?** The question goes, and UI-72: The view of one Conversation, leaves the line `set_variable fill-column`, without values, also for one that was refused. Example: the user scrolls back to undo a change, and finds two lines that are the same. Recommended: the line then says `set_variable fill-column in every Buffer: 70 → 80`, with `, refused` after it where the user refused, and `, undone` where it was undone. Needs a case in UI-72.
4. **What does "in every Buffer" promise?** IO-60: Arguments and results of the Tools that change Emacs, sets the default value, which a Buffer with a value of its own does not take. Example: notes.org has its own fill-column, 70. The user approves "fill-column in every Buffer: 70 → 80", and notes.org stays at 70. Recommended: say `fill-column in every Buffer without its own value: 70 → 80`. Needs a successor of UI-74. Until then the words stay as they are.
5. **Is a value of the wrong type asked about?** Emacs sets a user option to any value; only its declaration says which fit. Example: a model asks to set fill-column to "abc", a string. The user is shown `70 → "abc"`, and once they approve, filling text fails with an error. Recommended: the model gets the error "value does not fit [target]" and the user is not asked, for a user option whose declared type Emacs finds not to match. Needs an error in IO-60.

## Questions for the record keeper, on user stories 2 and 3, settled by TRF-57

All eleven are settled: the record keeper agreed to each recommended answer, and the answers stand in TRF-57, accepted. The questions are kept as they were asked, with the records of that time. Question 1 is settled by IO-67, Each field: error; 2 by UI-84, case 4, and IO-68, Each field: failed; 3 by IO-68, Each field: tool-call-id; 4 by UI-85; 5 by IO-67, Each field: error; 6 and 7 by BR-63, Rule and Examples 8 to 10, and IO-67, Each field: error; 8 by BR-63, Rule and Example 7; 9 by IO-67, Each field: key; 10 by IO-67, Each field: key, and also keymap, which the question did not name. Question 11 changes no record.

1. **What is said where a variable cannot be set just now?** Example: a command that waits for the user has bound fill-column for itself, and the user approves setting it. What was set would be gone once the command ends, so the code changes nothing and gives the model "fill-column is in use by a running command". IO-66: Arguments and results of the Tools that change Emacs, does not have these words. Recommended: put "[target] is in use by a running command" among its errors, as one that comes after the Approval.
2. **What is said where undoing fails?** UI-77: The reply once a change is undone, or not, and IO-64: What an Extension can do with a Conversation, undo, know only undone, changed since, and no change. Example: the user undoes a change to an option whose own function signals "Server not running", or to a variable a running command has bound. Recommended: "Not undone: [variable or key]: [the error in Emacs's own words]", as a further case of UI-77, and `failed` as a fourth result in IO-64. The value stays as it is, and the user can try again.
3. **Which change is undone where a provider gave two the same id?** IO-64 has a change named by the request's tool_call_id. Some providers begin at call_1 with each response. Example: two changes, to fill-column and to tab-width, are both call_1. The user undoes the first, and Emacs cannot tell which was meant. Recommended: the harness makes the second `call_1#2` in what it gives an Extension, and nowhere else. Needs a sentence at IO-64, Each field: tool-call-id.
4. **Does undoing get a key?** UI-24: The command that undoes a change to Emacs, gives a name alone. Example: with point on the line, the user types M-x emacs-as-harness-undo-change. Recommended: C-c C-u in the view as well. Needs a sentence in UI-24.
5. **What of a key that is a prefix, or begins with a key that is none?** Example: a model asks to bind C-x to undo, and every key that begins with C-x is gone; or it asks for C-f x, which Emacs refuses, since C-f runs forward-char. UI-82: The question before the running Emacs is changed, has no words for a whole prefix as what was there before. Recommended: neither is asked about. The model gets "[key] is a prefix of other keys", or "[key] begins with [shorter key], which runs [command]". Needs both errors in IO-66.
6. **Are there keys a model may not bind?** Example: a model binds C-g to undo in global-map, and C-g no longer leaves what the user is in; or it binds `<t>`, by which Emacs means every key that runs nothing. Recommended: C-g by itself, and any key with `<t>` in it, are not asked about, in any keymap: "[key] cannot be bound". M-x and all others are for the user to judge. Needs the rule in BR-62: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user, and the error in IO-66.
7. **Are there commands a model may not bind?** The command under C-c C-c in a view approves a change where point is on its question. Example: a model has C-n bound to emacs-as-harness-views-send; later the user moves down with C-n onto a question, and has approved it. Recommended: a key is not bound to the two commands that answer a question, emacs-as-harness-views-send and emacs-as-harness-views-refuse-or-stop: "[command] cannot be bound". The others of the harness can be, such as the one that starts a Conversation. Needs the rule in BR-62, and the error in IO-66.
8. **Which of Emacs's own keymaps are closed to a model?** BR-62 closes the harness's own alone. Some keymaps hold no commands: key-translation-map, input-decode-map, local-function-key-map, and function-key-map turn keys into others. Others hold answers or events: query-replace-map, multi-query-replace-map, y-or-n-p-map, and special-event-map. Example: a model binds n in y-or-n-p-map to y-or-n-p-insert-y, and the user's no is a yes from then on. Recommended: close these eight, with the error IO-66 has, "[keymap] cannot be changed". Needs their names in BR-62.
9. **How strictly is a key read?** IO-66 has it "as Emacs `kbd` reads it", and `kbd` reads nearly anything: "foo" is the keys f, o, o, and "" is no key. Example: a model asks for "Ctrl-c q", which `kbd` takes for the keys C, t, r, l and so on. Recommended: "as Emacs `key-valid-p` takes it", the form Emacs's own keymap-set asks for; anything else is "[key] is not a key sequence". Needs that word changed in IO-66.
10. **Is a library loaded to look at a key?** Where a key begins with a prefix whose keymap Emacs has yet to load, such as C-x C-k, looking at what is there loads it, as pressing the key would. Example: a model asks for C-x C-k q, and kmacro is loaded before the user is asked. Recommended: yes, as IO-66 has it for a variable's library; where it cannot be loaded, the model gets the error in Emacs's own words. Needs a sentence at IO-66, Each field: key.
11. **Is the user told that another keymap hides the new binding?** Example: C-c q is bound in global-map, and a minor mode that is on has C-c q too, so the key still runs the minor mode's command. Recommended: no, and no record changes. The question says in which keymap the key is bound, and what a key runs differs from Buffer to Buffer; the model can look with describe_key, which takes a Buffer.

## Rare cases, for later

- An option a library declares is unknown to Emacs until the library is loaded, unless Emacs autoloads it: a model gets "no variable auto-revert-interval" before autorevert is loaded.
- A menu item, or a binding with a filter, that a key is taken from by bind_key comes back as the plain command.
- The library behind a keymap is found by the keymap's name, as org-mode-map by org-mode. Where Emacs autoloads nothing of that name, as for calc-mode-map, the model gets "no keymap calc-mode-map" until the library is loaded.
- A key bound in a minor mode's keymap can hide C-c C-c or C-c C-k of a view; the commands can still be run by name.
