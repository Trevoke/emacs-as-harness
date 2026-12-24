---
carried-out: 94bfbb840d3449ebe855a72416c729ca11f21585
---

The status is set as a question opens and closes in two places of the core: the function `emacs-as-harness--asking` gives for a Tool, and the one the agent loop gives the provider request. This plan rests on the heading "What tells that a function asks in the minibuffer" of `docs/knowledge-base/emacs-lisp-http-json.org`.

1. Tell the event status wherever one of these two makes the status another than it was, once the new status is set, and tell nothing where it stays the same. The tests follow the events, reading the status through `emacs-as-harness-conversation` at each: the question before another machine is used gives asking, then running where the user agrees; where they do not, asking, then failed, which its own type tells; a key function's question and a Tool's each give asking, then running; and a Conversation that is asked about nothing tells no status from its start to its answer. (**IO-57: The events an Extension can follow**, Each field: type, and the paragraph on the writer; **DD-20: Conversation status**, asking and running; **BR-48: Emacs asks the user nothing of its own accord while a model answers**, Rule and Examples 4 and 5.)

2. Go on after the event only where the Conversation is still in the run it was in before it: a function that follows events may have stopped it. What is given back to the request then says so, as it does for a Conversation stopped before. The test stops the Conversation at the event status, once at asking and once at running, and asserts that nothing is sent, that it waits, and that no status is told after stopped. (**UC-59: Get the model's answer in a Conversation**, Extension 1b; **IO-57: The events an Extension can follow**, Each field: type.)

3. Cite the records of steps 1 and 2 over the functions and tests that reify them, and run `elk test`. Write each fact learnt about Emacs that the knowledge base does not hold yet into it, under a heading of its own, with where it came from and the code that shows it.
