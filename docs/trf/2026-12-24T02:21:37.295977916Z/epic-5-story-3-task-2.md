---
carried-out: 8ddc5f1
---

It comes after user story 3, task 1. What asks, answers, keeps, and undoes a change is there from user stories 1 and 2, and holds for a key as it is; what this task changes is the words, which so far name a variable and every Buffer. It rests on `docs/knowledge-base/emacs-describing.org`, "Binding a key in a keymap, and taking the binding away again", and `docs/knowledge-base/emacs-test-tools.org`. The tests follow `docs/knowledge-base/writing-tests.org`.

1. Declare bind_key beside set_variable, with the description "Bind a key to an Emacs command", the parameters key, command, and keymap, of which only keymap may be left out, the effect changes-emacs, and task 1's function that binds. Add that function to `emacs-as-harness--changing-tools`, with task 1's function that gives what is there now, checked, and the one that gives the arguments as they are shown. It is then one of the harness's own Tools, and enabled by default. (**IO-67: Arguments and results of the Tools that change Emacs**, Format, and Each field: description, key, command, and keymap; **IO-40: The form that declares a Tool**; **UC-64: Let a model change the running Emacs**, Main success scenario step 1 and Extension 1a.)

2. In the core, write one function that takes the arguments of a question as they are shown and gives its three words: what is changed, the variable or the key; the place, "every Buffer without its own value" for a variable, and for a key the keymap, global-map where none was given; and what comes after, the value or the command. Use it wherever `:target`, `:value`, or "every Buffer" now stands in the words for the user:
   - The line of an answered change: "bind_key C-c q in global-map: unbound → quick-calc", with ", refused", ", failed", or ", undone" as for a variable. (**UI-141: The view of one Conversation**, case 3 and its example of a refusal.)
   - The notice: "Asks: [first message] (C-c q)". (**UI-76: The notice that a Conversation asks before it changes Emacs**, its words.)
   - The replies to undoing: "Undone: C-c q is unbound again." and "Not undone: C-c q is now undo.", and the one with Emacs's own error. (**UI-84: The reply once a change is undone, or not**, its words and cases 1 and 4.)

3. Leave `:asks` as it is: its arguments are those the model gave, as they are shown, so a keymap that was left out is not there. (**IO-68: What an Extension can do with a Conversation**, Each field: operation, arguments, and before.)

4. In the view, have the question name the key and its keymap: "Change this Emacs? C-c q in global-map: unbound → quick-calc". The view makes it from `:asks` alone, as an Extension would have to, so it says global-map itself where no keymap is given; that the core has a like function is no reason to call it. A key of right-to-left letters gets the same mark after it as the values do. (**UI-82: The question before the running Emacs is changed**, its words and its example for a key that ran nothing; **ADR-16: Build the harness's own features as Extensions**, Decision.)

5. Write these tests, and no more, with keymaps of the tests' own, but for the first, which takes its binding in global-map away again.
   - In the view, by the keys: a model asks for C-c q to quick-calc and names no keymap. The question reads as UI-82's example. Approved, the key is bound, the line and the transcript's Approval say unbound and quick-calc, and the model gets "unbound → quick-calc". C-c C-u on the line then says "Undone: C-c q is unbound again.", and the key is unbound. (**UI-82: The question before the running Emacs is changed**; **UI-141: The view of one Conversation**, case 3; **IO-61: Canonical transcript Approval encoding**, Each field: before and after; **UI-84: The reply once a change is undone, or not**.)
   - In a keymap the model names, refused: the question and the line name that keymap, the line ends in ", refused", and nothing is bound. (**UI-141: The view of one Conversation**, its example of a refusal; **UC-64: Let a model change the running Emacs**, Extension 3a.)
   - The key is bound to another command while the question stands: C-c C-c changes nothing, and the question shows that command. (**BR-28: An Approval covers one exact change**, Example 3.)
   - Bound to another command after the change, the key is left, and the reply to undoing names that command. (**UI-84: The reply once a change is undone, or not**, case 1; **BR-30: Undoing a change keeps what was changed after it**, Example 2.)
   - A request for a command nobody has gives the model "no command [command]", and the Conversation never asks. The other errors are task 1's. (**BR-49: A request to a Tool is checked whole before the user is asked**, Example 3.)
   - The notice names the key. (**UI-76: The notice that a Conversation asks before it changes Emacs**.)

   Tests that list the harness's own Tools get bind_key.

6. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-64: Let a model change the running Emacs**.)

7. Try it in a terminal, in an `emacs -Q -nw` with a HOME of its own, never the user's Emacs. (**UC-64: Let a model change the running Emacs**, Main success scenario and Extensions 1a, 3a, and 3b.)
   - With a mock provider: approve, press the new key, undo, and press it again; refuse one; and have one asked for in org-mode-map before Org is loaded.
   - With the model at the endpoint `docs/knowledge-base/emacs-test-tools.org` names under "A real server for the end-to-end tests", asked "Make C-c q open the quick calculator", and then "Make C-c l store a link, in Org only". Say in the report what the model requested, and how often it had to be told of an error. The address goes into no file.
   - Write each fact learnt about Emacs that the knowledge base does not hold yet into it.
