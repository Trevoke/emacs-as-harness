---
carried-out: 3bfd86b
---

It comes after user story 4. It rests on `docs/knowledge-base/emacs-describing.org`, "Setting a user option in one Buffer". The tests follow `docs/knowledge-base/writing-tests.org`.

1. Give set_variable the optional parameter `buffer`, a string, last. (**IO-108: Arguments and results of the Tools that change Emacs**, Format, and Each field: buffer.)

2. In the check, where `buffer` is given: "no Buffer [buffer]" where Emacs has none of that name; "[buffer] may hold passwords, and is not changed" where `emacs-as-harness--password-buffer-p` says so, minibuffers among them. The checks of the variable and its value come first, as they are. An option whose own function takes no Buffer, as that of most minor modes does not, is an error before the user is asked, in the words `setopt-local` has for it. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: error; **BR-49: A request to a Tool is checked whole before the user is asked**, Rule; **ADR-17: Keep the harness's Tools out of minibuffers**, Decision; **ADR-18: Keep the harness's Tools out of password files and encrypted files**, Decision.)

3. The value before and after is the one in that Buffer: its own outside every `let`, or, where it has none, the default. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: content.)

4. Make the change with `setopt-local` in that Buffer. Where a running command has bound the Buffer's own value, change nothing and signal "[target] is in use by a running command". The default, and what Customize records, stay. (**UC-64: Let a model change the running Emacs**, Main success scenario step 3 and Extension 3c; **BR-28: An Approval covers one exact change**, Example 1.)

5. The function that undoes it keeps the Buffer itself, not its name. (**BR-30: Undoing a change keeps what was changed after it**, Rule; **UI-84: The reply once a change is undone, or not**, its words and case 1; **IO-92: What an Extension can do with a Conversation**, Each field: no-change.)
   - Where the Buffer had a value of its own, that is set again; where it had none, its own value is taken away, so that it follows the default again.
   - Where the Buffer's own value is another now, or is gone, as after its major mode was called again, the change was changed since.
   - Where the Buffer is killed, `emacs-as-harness-undo` gives `no-change`, and the view says "No change here."

6. In `emacs-as-harness--question-words` and in the view's question, the place is the Buffer's name where there is one, with an escape for each character that is not seen, as the values have. (**UI-116: The question before the running Emacs is changed**, first example; **UI-141: The view of one Conversation**, case 3.)

7. Write these tests, and no more:
   - In the view, by the keys, for two Buffers, one with its own value and one without: the question is UI-116's first example. Approved, only that Buffer has the new value, and the line has its name; undone, each is as it was, also in having a value of its own or none. (**UC-64: Let a model change the running Emacs**, Main success scenario and Extension 3b; **UI-116: The question before the running Emacs is changed**, first example.)
   - One table of requests refused without a question: no such Buffer, a minibuffer, a Buffer that visits a file auth-sources names, and an option whose own function takes no Buffer. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: error.)
   - One table of what happens before the undo: the user sets another value there, calls the major mode again, renames the Buffer, kills it. (**BR-30: Undoing a change keeps what was changed after it**, Example 2; **IO-92: What an Extension can do with a Conversation**, Each field: no-change.)
   - Approved while a `let` binds the Buffer's own value: the error, and nothing is changed. (**IO-108: Arguments and results of the Tools that change Emacs**, Each field: error.)

8. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. (**UC-64: Let a model change the running Emacs**.)
