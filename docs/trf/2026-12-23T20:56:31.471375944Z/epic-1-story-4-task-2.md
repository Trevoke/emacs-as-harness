---
carried-out: d349c6569d1ef2743416376b2470a220525747c3
---

1. Write a test that describe_key is declared with the description the record gives, the parameters target and buffer with theirs, buffer optional, and the effect reads. Then declare it in emacs-as-harness-tools.el, after list_buffers. (**IO-50: Arguments and results of the inspection Tools**, Format, and Each field: description and parameter descriptions.)

2. Write a test in which the model asks for C-M-x in a Buffer in Emacs Lisp mode: the content's first line is eval-defun, its documentation follows, and eval-defun was not called. Without the Buffer, the content is empty. Then write the Tool's function: `kbd` reads the target; `key-binding` finds the command in the Buffer named, and `lookup-key` in `global-map` where none is, with `command-remapping` in that map. (**BR-14: describe_key describes key bindings and refuses undeclared operations**, Rule and Example 1; **IO-50: Arguments and results of the inspection Tools**, Each field: target, buffer, and content; knowledge base, Describing the running Emacs from Emacs Lisp, Looking up a key without describe-key.)

   The documentation comes from a function of its own, `emacs-as-harness--describe-function`, which task 3 calls too. It takes a function, or the symbol that names one, and the Buffer whose keys count, or nil, and returns text. It uses `describe-function-1` in a temporary Buffer, bound as the knowledge base shows, and says nothing of variables. (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision; knowledge base, the same file, describe-function-1 describes a function without a window.)

3. Write a test that describing leaves the user's Emacs as it was, with a global key the test binds to pop-tag-mark, whose file Emacs looks for in loaddefs.el, and one it binds to tetris, which is not loaded: the Buffers, the windows, and what `*Messages*` holds are the same, there is no `*Help*`, a function in `find-file-hook` is not called, and tetris is still not loaded. Then have `emacs-as-harness--describe-function` call no `find-file-hook`, show and log no message, and kill a Buffer that was not there before, also where it fails. (**BR-17: User source state changes only by a change the user approved**, Rule; **UL-11: User source state**; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule; knowledge base, the same file, Finding a definition's file can visit loaddefs.el.)

4. Write a test of what other keys give, each bound by the test in a Buffer's local map or in the global map, which it puts back:
   - a function without a name gives "unnamed function" and its documentation;
   - a keyboard macro gives "unnamed function" and what `documentation` says of it, not the keys it types, which no record asks for;
   - a command that is not defined gives its name alone;
   - a prefix, a key with nothing bound, and one that goes on after a whole key sequence give an empty content;
   - `<tab>` gives what TAB runs, by `local-function-key-map`, where it has no binding of its own;
   - a command the user remapped gives the other command, with a Buffer and without.

   Then write what is missing. (**IO-50: Arguments and results of the inspection Tools**, Each field: content; **BR-14: describe_key describes key bindings and refuses undeclared operations**, Rule.)

5. Write a test that a Buffer that does not exist gives an error that names it, and that a target `kbd` cannot read, such as `C-xx C-`, gives Emacs's own error. Then write the first; the second comes of itself. Name the function that finds a Buffer or signals the error `emacs-as-harness--buffer`: tasks 3 and 4 call it. (**IO-50: Arguments and results of the inspection Tools**, Each field: target, and the paragraph on the writer; **UC-54: Get the model's answer in a Conversation**, Extension 3a.)

6. Give the content through `emacs-as-harness--cut-content`, and hold in a test that a request to edit a file is refused beside describe_key, as the test for list_buffers does. (**IO-50: Arguments and results of the inspection Tools**, Each field: length; **BR-14: describe_key describes key bindings and refuses undeclared operations**, Example 2; **BR-4: Undeclared operations are refused**, Rule.)

7. Run every test, and commit.
