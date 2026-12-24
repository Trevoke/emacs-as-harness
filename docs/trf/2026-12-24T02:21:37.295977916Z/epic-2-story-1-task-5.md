---
carried-out: 5252e9cb68f19334aa3a8f21b19c7636c9414a96
---

1. Give the core a documented variable, `emacs-as-harness-view-session-id`, which is local to each Buffer and nil unless a view sets it: a Buffer that shows a Conversation holds its session_id there. The core only reads it, and any other view could set it. (**ADR-8: Extend the harness with ordinary Emacs Lisp**, Decision; **ADR-6: Show Conversations with ETAF, apart from the core**, Decision and Consequences.)

2. Give no notice where the Buffer of the selected window holds the Conversation's session_id in that variable: not that it has its answer, nor that it gets none, nor that its transcript cannot be written. In every other case the notice is given as before, also where the view is in a window that is not selected, and where the selected window shows another Conversation's view. The events are told either way. These tests need no ETAF: they set the variable in a plain Buffer, and assert each of the three notices left out, each given in the two other cases, and one given where the user is in the minibuffer. (**UI-45: The notice that a Conversation has its answer, or gets none**, its words, "unless the Conversation's view is in the selected window", and cases 1 and 2.)

3. Have the view set the variable in its Buffer before it is mounted. A test in the views' file starts a Conversation with the command, and asserts that its answer gives no notice while the view is selected, and gives one once another Buffer is. The test that a file of the views names nothing inside the core still holds. (**UI-45: The notice that a Conversation has its answer, or gets none**, its words; **ADR-16: Build the harness's own features as Extensions**, Decision.)

4. Cite the records of steps 1 to 3 over the functions and tests that reify them, and run `elk test`. Write each fact learnt about Emacs or ETAF that the knowledge base does not hold yet into it, under a heading of its own, with where it came from and the code that shows it.
