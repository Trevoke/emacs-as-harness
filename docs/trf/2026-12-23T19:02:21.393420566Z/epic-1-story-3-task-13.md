---
carried-out: f8b2386a58c16f16495bba95d4618468311de600
---

1. Have `emacs-as-harness--call-tool` know when its Tool asks: a variable bound around the call holds the operation, and a function on `minibuffer-setup-hook` and one on `minibuffer-exit-hook`, there only until the Tool's function is left, take each minibuffer opened under it as the Tool's question. It lasts until the minibuffer of its own depth closes; one opened inside it is part of it. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule and Example 5; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision; Emacs Lisp HTTP and JSON interfaces, What tells that a function asks in the minibuffer.)

2. Stop the clock while the question is open: `with-timeout-suspend` and `with-timeout-unsuspend` for the limit around the call, and the operation's own timer and deadline moved on by the time the question took. The tests have a question answered after the time limit, whose Tool then gives a result, and a Tool that gives nothing after its question, which still ends at the limit. They answer with `ert-simulate-keys`, and wait in a function on `minibuffer-setup-hook`. (**BR-44: A Tool's operation ends once, and in time**, Rule and Example 4.)

3. Have the Conversation's status be asking while the question is open, and running after it, through a function `emacs-as-harness--use-tools` hands on, kept to its run by `emacs-as-harness--while-running`. A stop while the question is open leaves it open: the status stays waiting, and whatever the user then answers, nothing is given, and no timer or hook function is left. (**DD-20: Conversation status**, asking and running; **UC-52: Get the model's answer in a Conversation**, Extension 1b.)

4. Add the test that where the user cancels the question, the model is given the error "Quit" and the Conversation goes on; the code does so already. (**BR-48: Emacs asks the user nothing of its own accord while a model answers**, Example 7; **UC-52: Get the model's answer in a Conversation**, Extension 3a.)
