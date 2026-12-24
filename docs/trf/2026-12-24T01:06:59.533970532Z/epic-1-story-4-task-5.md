---
carried-out: 8c0f32dc4cfd4cc8bc47178f0b4baddf48633cf9
---

1. Move every citation of BR-55 to BR-57 and of IO-52 to IO-54, in `emacs-as-harness-tools.el`, `test/emacs-as-harness-test.el`, and `test/provider-end-to-end-test.el`. The titles, the sections, and the numbers of Examples 1 to 4 are the same; nothing else in those lines changes, and no test changes what it asserts. (**BR-57: read_buffer reads Emacs buffers and refuses undeclared operations**; **IO-54: Arguments and results of the inspection Tools**.)

2. Have read_buffer return the error "[target] may hold passwords, and is not read" for a minibuffer, before any of its text is read or its lines are counted, as for a Buffer that visits a file of passwords. `emacs-as-harness--password-buffer-p` is the place: ask Emacs's `minibufferp` of the base Buffer it already finds, with the Buffer alone, since a second argument would leave out a minibuffer that is not in use. See `docs/knowledge-base/emacs-describing.org`, "Which Buffers are minibuffers". The tests assert the error, without and with lines asked for:
   - for the minibuffer in which `read-passwd` has a question open and a made-up passphrase is typed, read from a timer meanwhile, as a Tool is called; the question then goes on, and gets what was typed;
   - for a minibuffer that is not in use;
   - and that an ordinary Buffer is read as before, while a question is open too.

   (**BR-57: read_buffer reads Emacs buffers and refuses undeclared operations**, Rule and Example 5; **IO-54: Arguments and results of the inspection Tools**, Each field: content; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

3. Cite the records of step 2 over the function and the test, and run `elk test`, with the end-to-end tests, since the user story closes with this task.
