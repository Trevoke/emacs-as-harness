---
carried-out: 3a28a27
---

It rests on `docs/knowledge-base/emacs-windows-and-messages.org`, "What is asked as Emacs is quit"; the tests follow `docs/knowledge-base/writing-tests.org`.

1. Move each citation in the code and the tests to its successor: UI-71 to UI-73, and UC-60 to UC-61. The sections cited stay as they are named. The knowledge base cites neither. (**UI-73: The question before a message not sent is lost**; **UC-61: Follow several Conversations at once**.)

2. Ask before Emacs is quit, by a function that `emacs-as-harness-views.el` adds to `kill-emacs-query-functions`. It looks at every view there is, shown in a window or not, with `emacs-as-harness-views--draft-p`. Where one or several hold a message, it asks once, in the minibuffer as the question before a view is killed does; otherwise it asks nothing and Emacs quits. On no, and on C-g, Emacs goes on, and each view keeps its message. The question before one view is killed stays as it is. (**UI-73: The question before a message not sent is lost**, case 1; **UC-61: Follow several Conversations at once**, Extension 3c.)

3. Two tests, which run the functions of `kill-emacs-query-functions` as Emacs does and quit nothing. With messages in two views, one of them in no window, the words of case 1 are asked once; yes lets Emacs quit, no and C-g do not, and both messages are still there. With one view that is empty and one that holds only spaces, nothing is asked. (**UI-73: The question before a message not sent is lost**, case 1; **UC-61: Follow several Conversations at once**, Extension 3c.)

4. Run `elk test` and `elk test-4x`. Quit once with C-x C-c in an `emacs -Q -nw` with a HOME of its own and a message in a view, answering no and then yes. (**UI-73: The question before a message not sent is lost**, case 1.)
