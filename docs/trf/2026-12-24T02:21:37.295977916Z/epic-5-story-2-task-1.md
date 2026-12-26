---
carried-out: d361fc9
---

It rests on `docs/knowledge-base/emacs-describing.org`, "Setting a variable back as Customize does leaves marks of its own", "What Customize records before the setter runs", and "A let of the same value hides what is set". The tests follow `docs/knowledge-base/writing-tests.org`.

1. Move every citation of UC-62, BR-62, IO-66, IO-64, UI-77, and UI-24 in the code, the tests, and `docs/knowledge-base/` to its successor: UC-64, BR-63, IO-67, IO-68, UI-84, and UI-85. The titles, and the sections cited, stay as they are named. No code changes in this step; `elk test` passes as before. (**UC-64: Let a model change the running Emacs**; **BR-63: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user**; **IO-67: Arguments and results of the Tools that change Emacs**; **IO-68: What an Extension can do with a Conversation**; **UI-84: The reply once a change is undone, or not**; **UI-85: The command that undoes a change to Emacs**.)

2. In `emacs-as-harness--set-variable`, take out into a function of its own what sets a variable, tells whether a `let` hides it, and puts the marks of Customize back where the change is not made. Have `emacs-as-harness--set-variable` return, once the change is made, a function that undoes it. No model and no Extension sees that function; the result is given as before. Called, it does this: (**BR-30: Undoing a change keeps what was changed after it**, Rule and Examples 1 and 2; **UC-64: Let a model change the running Emacs**, Extension 3b.)
   - Where the text of the value there now is not the one the change left, it changes nothing, and returns that the value was changed since, with the text of the value now.
   - Otherwise it sets the value from before, the same object, as the change itself was set, so an option's own `:set` function undoes what it did more. A variable that had no value gets none again, with `makunbound`. It returns that the change is undone, with the text of the value now. (**IO-67: Arguments and results of the Tools that change Emacs**, the paragraph on the writer.)
   - The three marks of Customize are then put back as they were before the change, but only where they were still as the change left them. Where the user has saved or customized the option since, what Customize records of the undoing stays. (**BR-30: Undoing a change keeps what was changed after it**, Rule.)
   - An error is not handled here.

3. In the core, keep that function with the line of the change, in the Conversation's `changes`; only a change that was made has one. Give each entry its id as it is asked: the tool_call_id, or, where an entry has that id already, the id with "#2", "#3", and so on. The line among those shown carries that id; the transcript and the provider get the id as before. (**IO-68: What an Extension can do with a Conversation**, Each field: tool-call-id.)

4. Add the documented function `emacs-as-harness-undo`, which takes a session_id and such an id. (**IO-68: What an Extension can do with a Conversation**, undo, and Each field: undone, changed, no-change, and failed; **UI-84: The reply once a change is undone, or not**, its words and cases 1, 3, and 4.)
   - Where they name no change that can be undone, it returns `no-change` and says nothing.
   - Otherwise it calls the function directly, as `emacs-as-harness--answer` calls the Tool's, so that C-g can end it, and no `let` of the harness is around it.
   - Undone: the change can be undone no more, its line gets ", undone", the event undone is told, and the user reads "Undone: …". Nothing goes to the model or into the transcript, and the Conversation's status stays as it is. (**UI-141: The view of one Conversation**, case 3; **IO-65: The events an Extension can follow**, Each field: type, undone, and the paragraph on the writer.)
   - Changed since: the user reads "Not undone: … is now …", and the change can still be undone, as where the user undoes a later change to the same variable first. An error or C-g gives `failed`, the user reads "Not undone: [variable]: [the error in Emacs's own words]", and the change can still be undone too.

5. In the view, have the line of a change carry its id in a text property, found with point anywhere on the line, either end included, as `emacs-as-harness-views--change-at` finds a question. Add the command `emacs-as-harness-undo-change`, on C-c C-u, which calls the function with that id. With point on no such line, in another Buffer, and where the function gives `no-change`, as for a change that was refused, failed, or is undone already, it says "No change here." Point stays on the line. (**UI-85: The command that undoes a change to Emacs**; **UI-84: The reply once a change is undone, or not**, case 2; **ADR-16: Build the harness's own features as Extensions**, Decision.)

6. Write these tests, and no more.
   - Two changes to one option, 70 → 80 → 100. The first cannot be undone while the second stands, and the value stays 100. The second is undone, then the first, and the value is 70, with the marks of Customize as before both. (**BR-30: Undoing a change keeps what was changed after it**, Examples 1 and 2.)
   - An option whose `:set` function keeps a second variable in step has both as before. A variable that had no value has none again, and the reply says so. (**UC-64: Let a model change the running Emacs**, Extension 3b; **UI-84: The reply once a change is undone, or not**, case 3.)
   - An option the user saved after the change is set back, and what is saved stays saved. (**BR-30: Undoing a change keeps what was changed after it**, Rule.)
   - A `:set` function that signals an error on the way back gives `failed` and the reply with that error, leaves the value and the marks, and a second try that signals none undoes it. (**IO-68: What an Extension can do with a Conversation**, Each field: failed; **UI-84: The reply once a change is undone, or not**, case 4.)
   - Two changes under one id, call_1: call_1#2 undoes the second, and the first stands. (**IO-68: What an Extension can do with a Conversation**, Each field: tool-call-id.)
   - In the view, by the key: the line ends in ", undone", the reply is read, and the transcript and the messages are as they were. Pressed again there, on the line of a refused change, and in the field, it says "No change here." (**UI-85: The command that undoes a change to Emacs**; **UI-84: The reply once a change is undone, or not**; **UI-141: The view of one Conversation**, case 3.)
   - A question about the same variable that stands meanwhile shows the value there now. (**UI-82: The question before the running Emacs is changed**, its words.)

   The test of what the views use of the core gets `emacs-as-harness-undo` and the command's name.

7. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. Try it in an `emacs -Q -nw` with a HOME of its own and a mock provider, with global-auto-revert-mode, a minor mode, turned on by a change and off by undoing it. (**UC-64: Let a model change the running Emacs**, Extension 3b.)
