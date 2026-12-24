---
carried-out: f4fcc4430651d1795bf21cd5899ea63ad71857f7
---

This plan rests on these headings of `docs/knowledge-base/emacs-lisp-http-json.org`: "How making a file in a directory fails" and "What a write that fails leaves".

What the harness does today: `emacs-as-harness--start-conversation` creates the transcript with `emacs-as-harness--write-canonical-transcript` before it asks for the first message, so each of these failures ends the command with Emacs's own error; no message is asked for, no Conversation is listed, and nothing is sent. Missing are the reply, and the removal of a file that was made and could not be written whole.

1. Move every citation of UC-51 to UC-56, in `emacs-as-harness.el`, `test/emacs-as-harness-test.el`, `test/raw-api-start-test.el`, and `test/provider-end-to-end-test.el`. The title, the steps, and the Extensions cited are the same; nothing else in those lines changes, and no test changes what it asserts. (**UC-56: Inspect a project read-only**.)

2. Have `emacs-as-harness--write-canonical-transcript` leave no file where it does not finish, by an error or by C-g: what it made of the transcript is deleted, and the error or the quit goes on to its caller. Emacs's `with-temp-file` leaves the file there. Write the test with a write that fails once the file is there: the file is gone, and a file beside it is as it was. (**UC-56: Inspect a project read-only**, Extension 1e; **IO-8: Canonical transcript filename**, Format; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

3. Where creating the transcript signals an error, have `emacs-as-harness--start-conversation` say "No Conversation is started: [transcript path] cannot be created." in the echo area, the path with ~ for the user's home, and return nil. Only the creation is covered: an error that comes later, as where AGENTS.md cannot be read, stays what it is. The tests start a Conversation with the command, with a Session storage root that is a file, with one below a file, with one that cannot be written to, and on a full disk, for which the transcript's name is a link to /dev/full. They assert the reply, which names the root and a file of the form of IO-8; that the first message is not asked for; that no Conversation is listed, no event told of, no file left, and nothing sent; and that the next one, with a root that can be written to, starts as before. The test of a directory without write permission is passed over where Emacs runs as root, who can write there. (**UC-56: Inspect a project read-only**, Extension 1e; **UI-56: The reply where a transcript cannot be created**; **IO-8: Canonical transcript filename**, Format.)

4. Cite the records of steps 2 and 3 over the functions and tests that reify them, and run `elk test`, with the end-to-end tests, since the user story closes with this task.

5. Write each fact learnt about Emacs on the way that the knowledge base does not hold yet into it, under a heading of its own, with where it came from and the code that shows it.
