---
carried-out: false
---

It comes after user story 2, and rests on `docs/knowledge-base/emacs-describing.org`, "Binding a key in a keymap, and taking the binding away again", and on the answers to questions 5 to 10 of epic-5.md. The tests follow `docs/knowledge-base/writing-tests.org`. The code goes into `emacs-as-harness-tools.el`; no Tool is declared, so no model is offered anything new.

1. Write a function that checks the arguments of bind_key and gives the keymap, the key as `key-parse` gives it, and the command. It changes no binding, and signals an error with IO-66's words for the first fault. (**IO-66: Arguments and results of the Tools that change Emacs**, Each field: key, command, keymap, and error; **BR-49: A request to a Tool is checked whole before the user is asked**, Rule and Example 3.)
   - "[key] is not a key sequence": `key-valid-p` says no.
   - "[key] cannot be bound": the key is C-g alone, or has the event `t` in it.
   - "no command [command]": `intern-soft` finds no such name, or `commandp` says no. An autoloaded command is one, and is not loaded.
   - "[command] cannot be bound": it is one of the two commands that answer a question in a view.
   - "no keymap [keymap]": no variable of that name holds one outside every `let`. Left out, it is global-map.
   - "[keymap] cannot be changed": its name, or the one it is an alias of, begins with emacs-as-harness-; or it holds the very keymap that a variable so named holds; or it is, or holds, one of the eight that BR-62 is to name. That it is risky to set does not count. (**BR-62: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user**, Rule and Examples 4 and 5.)
   - "[key] begins with [shorter key], which runs [command]", and "[key] is a prefix of other keys". A number from `lookup-key` does not tell the first from a key that is unbound: what each shorter key gives does.

2. Write the function that gives the text of what is there now: the command's name, "unbound", or "unnamed function" for whatever runs without a name. It is what `lookup-key` finds in that keymap and its parents, not what the key runs in some Buffer. (**IO-66: Arguments and results of the Tools that change Emacs**, Each field: content; **UI-82: The question before the running Emacs is changed**, its example for a key that ran nothing.)

3. Write the function that gives the arguments as they are shown: the key as `key-description` writes the parsed key, so that "ESC x" is M-x. What escapes unseen characters in `emacs-as-harness--print-value` becomes a function of its own, used here on the key too; printing the key as a string would double the backslash of C-\. The names of the command and the keymap are printed as a symbol is. (**UL-13: Approval**, "shown to them in full"; **UI-82: The question before the running Emacs is changed**, its words.)

4. Write the function that bind_key will be declared with, in the form IO-40 gives. It makes the check of step 1, binds with `define-key`, gives "[before] → [after]", and returns what undoes it, as user story 2, task 1, has it for a variable. (**IO-40: The form that declares a Tool**, Each field: function; **IO-66: Arguments and results of the Tools that change Emacs**, Each field: content; **BR-30: Undoing a change keeps what was changed after it**, Rule.)
   - Where the key no longer runs that command in that keymap, undoing changes nothing, and gives the text of what is there now, "a prefix of other keys" where it has become one.
   - Otherwise it takes the binding away with the argument REMOVE; where what then shows is not what was there before, it binds that again, nil among it. It then takes away each prefix the change made that is now empty, the longest first.

5. Write these tests, and no more, in keymaps of the tests' own, but for the first.
   - C-c q is bound in global-map to quick-calc: the texts are "unbound" and "quick-calc", calc is not loaded, and undone, the key is unbound. (**BR-62: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user**, Example 5; **IO-66: Arguments and results of the Tools that change Emacs**, Each field: content.)
   - One table of keys in a keymap with a parent: one bound in it, one its parent has, one it hides from its parent, and C-c r s t, whose prefixes are new. Each is bound, then undone, and every key of the table then gives what it gave before. (**BR-30: Undoing a change keeps what was changed after it**, Example 1.)
   - A key bound to another command since, and one that is a prefix since, stay as they are, each with its text. (**BR-30: Undoing a change keeps what was changed after it**, Example 2.)
   - One table of requests with the error of each, after which the keymaps are as they were: "foo", "", C-g, `<t>`, a command and a keymap nobody has, a function that is no command, each command that answers a question, emacs-as-harness-views-mode-map, another variable that holds the same keymap, y-or-n-p-map, C-x, and C-f x. (**IO-66: Arguments and results of the Tools that change Emacs**, Each field: error; **BR-62: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user**, Example 4; **BR-49: A request to a Tool is checked whole before the user is asked**, Example 3.)
   - C-\, "ESC x", and a key of U+200B are shown as `C-\`, `M-x`, and an escape. (**UL-13: Approval**, "shown to them in full".)

6. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**IO-66: Arguments and results of the Tools that change Emacs**; **BR-62: A model changes neither the harness's own variables and keymaps nor the variables Emacs marks as risky or that protect the user**.)
