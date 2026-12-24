---
carried-out: 8a86feb7e67c49a54b0c096db82cd0b8dd47a3c8
---

M-< does nothing in the view, and once point is on the status line, as after a click on it, no key scrolls. This plan rests on the heading "With the status in the header line, every key scrolls, and M-< needs a binding" of `docs/knowledge-base/etaf.org`, a trial of both this and a Buffer without a Host that scrolls.

1. Show the status in the header line of the view's Buffer, and give the Host that scrolls the whole height of the window, so that the Buffer holds only what is shown and point is always in it. The status is brought up to date at each event as before. The tests that read the status from the Buffer's first line read it from the header line; UI-57's first example is asserted as the header line and the Buffer together. (**UI-57: The view of one Conversation**, its words, "its status, then its user and assistant messages in order", and first example; **ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

2. Put point on the last line as the view opens. Have M-< show the first message with point at its start, and M-> the newest text with point at its end, after which the view follows the newest text again. ETAF has both keys for its own commands `etaf-focus-first` and `etaf-focus-last`, so remap those two in the Buffer's own keymap. (**UI-57: The view of one Conversation**, "The view follows the newest text until the user scrolls away from it".)

3. Test with keys, as `views-scroll-away-by-emacs-keys-as-they-open` does, and more messages than the window holds: M-< shows the first message; C-v, M-v, <next>, <prior>, and C-n after it each scroll or move; an answer that comes meanwhile moves nothing; M-> shows the newest text, and the next answer is shown as it comes. Do the same once with point at the Buffer's first position. (**UI-57: The view of one Conversation**, the same words.)

4. Look at it once in a terminal, in an `emacs -Q` with a HOME of its own: M-<, C-v, M->, the mouse wheel both ways with xterm-mouse-mode on, and a click on the header line and M-v after it. Say in the report what was seen.

5. Cite the records of steps 1 to 3 over the functions and tests that reify them, take out the citations of the knowledge base that no longer hold, and run `elk test`. Write each fact learnt about ETAF that the knowledge base does not hold yet into it.
