---
carried-out: 3fe4abb
---

It comes after task 2. The change to the code is one of a few lines, in the views; what gives an interrupted Tool call its error is there since user story 2, and is here shown to hold over the end of Emacs. The tests follow `docs/knowledge-base/writing-tests.org`.

1. Have the views open the view of a Conversation at the event resumed, as at started: selected, with its messages and point in the field. The list needs no change: it takes the Conversation in at any event. (**UC-63: Resume a conversation**, Main success scenario step 2; **UI-80: The view of one Conversation**; **UI-13: The list of Conversations**; **IO-65: The events an Extension can follow**, Each field: type.)

2. Write these tests, and no more.
   - Resuming selects a view with the status, the messages, and the lines of the requests, as the view had them before Emacs ended; a change the user had approved then has the line of any request. A list that is open shows the Conversation. (**UI-80: The view of one Conversation**, its words and case 3, "since Emacs was started"; **UI-13: The list of Conversations**.)
   - A transcript of a response with two Tool calls, the first a change that was asked about as Emacs ended, the second not begun. Its Conversation is resumed as failed, with no question in the view and no reply under the last line. A message is then sent from the field: the transcript and the request to the provider have an error for each call, in order, and then the message; the first request is not written twice, and the variable is as it was. (**BR-54: Every Tool call has an answer before the model is sent more**, Example 3; **UC-59: Get the model's answer in a Conversation**, Extension 1d; **IO-23: Canonical transcript Tool call encoding**, the paragraph on the writer; **UI-64: The reply where the model provider gives no answer**.)

3. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. Then try it in a terminal, in an `emacs -Q -nw` with a HOME of its own, never the user's Emacs, and a mock provider: start two Conversations, end Emacs by a signal while one waits for its model and the other asks about a change, start Emacs again, and resume both. Look at the question, at each view as it opens, at a view longer than the window, and at the list; send each a message. Write each fact learnt about Emacs that the knowledge base does not hold yet into it. (**UC-63: Resume a conversation**, Main success scenario.)
