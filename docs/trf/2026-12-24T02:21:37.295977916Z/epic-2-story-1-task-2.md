---
carried-out: 50feb0ff471d7ab2abea16172caa9cd89bef3c74
---

This plan comes after task 1a. It rests on these headings of `docs/knowledge-base/emacs-lisp-http-json.org`: "The version control root is given abbreviated" and "abbreviate-file-name keeps the home it first saw".

1. Leave the role out for an assistant message that requested Tools and whose content is empty, or nothing but spaces and line breaks, as for one whose content is null; the lines of its requests stand alone. An answer without text, which requested no Tool, is still given under its role, and the transcript keeps the content as it was received. The tests assert it for "", for a line break, and for null, and that a content with text keeps its role. (**UI-57: The view of one Conversation**, its words and first example; **IO-45: Canonical transcript message encoding**, Each field: content.)

2. Add the documented function `emacs-as-harness-conversations`, which gives the session_ids of the Conversations opened in the running Emacs, the one opened last first. The tests assert none, and the order of two after the first of them has answered last. (**IO-56: What an Extension can do with a Conversation**, Format and the paragraph after the fields; **ADR-8: Extend the harness with ordinary Emacs Lisp**, Decision.)

3. Add the documented function `emacs-as-harness-conversation`, which gives for a session_id the root, the status, the transcript's path, and what is shown, from task 1, and nil for a session_id no open Conversation has. Both paths are absolute, also where version control gave the root with ~, or the Session storage root is set with it. The tests assert the record's first example whole; each of the four statuses; the reply of a failed Conversation as the last item; a root given with ~; and an unknown session_id. (**IO-56: What an Extension can do with a Conversation**, Format, Each field, and first example; **DD-20: Conversation status**.)

4. Give copies, so that nothing an Extension does to what it got changes a Conversation: neither to the lists nor to the text of a message or a path. The tests change the list given by step 2, and an item and a message's text given by step 3, and assert that a second call gives what the first gave, and that the messages the provider is sent are unchanged. (**IO-56: What an Extension can do with a Conversation**, the paragraph after the fields.)

5. Assert that both functions serve an Extension where it needs them: a function on `emacs-as-harness-event-functions` that reads the Conversation by the event's session_id gets, at started, the first message, and at answered, the answer and the status waiting. Where a test shows that an event is told before the status or the message it tells of is there, mend the order in the core. (**IO-57: The events an Extension can follow**, Each field: session-id, and the paragraph on the writer; **ADR-16: Build the harness's own features as Extensions**, Decision.)

6. Cite the records of steps 1 to 5 over the functions and tests that reify them, and IO-56 also over the functions of task 1 that give what is shown, and run `elk test`. No test of this task needs ETAF. Sending and stopping by session_id are not part of this task: user stories 2 and 4 of `epic-2.md` have them. (**ADR-6: Show Conversations with ETAF, apart from the core**, Consequences.)

7. Write each fact learnt about Emacs on the way that the knowledge base does not hold yet into it, under a heading of its own, with where it came from and the code that shows it.
