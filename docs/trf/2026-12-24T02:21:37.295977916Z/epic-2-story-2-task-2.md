---
carried-out: false
---

It rests on `docs/knowledge-base/emacs-text-views.org`, "A field below the messages is text after a marker, and undo in it needs care" and "Batch Emacs moves point, and does not draw".

1. Finish what the review of user story 1 left over.
   - Add two tests: a view at its end in a window on another frame follows the newest text, by that window's point; and a view in no window, with text selected up to its end, does not move. The knowledge base says how batch Emacs gets a second frame. (**UI-67: The view of one Conversation**, "The view follows the newest text until the user scrolls away from it, and does not move while the user has text selected in it".)
   - After the view changes its text, mark the Buffer as not modified, so that the mode line does not show it as modified.
   - In the knowledge base, reword the heading "Only scroll-conservatively keeps the newest text at the foot of a window that changes its lines" to what its run shows: the newest line was in sight with and without it, and with it the window was filled. Reword it where `emacs-as-harness-views.el` cites it. In the heading on the field, UI-57 becomes UI-67.

2. Waits until `docs/proposals/follow-draft.org` is accepted; the other steps do not. Follow the newest text only in a window whose point is at the view's end, and otherwise leave it still until point is there again, also where a search moved point. The check of the end being in sight goes, and with it the test of it and its stand-in for `pos-visible-in-window-p`. A test asserts instead that with point above the end and the end in sight, nothing moves as a message comes, and that after M-> the next is followed. Move the citations of UI-67 to its successor. In the knowledge base, the code of the first heading, what was seen with the end in sight, and the gap about a window that loses lines follow; in `inferences.md`, the inference on a selection that has ended becomes "from M-> on".

3. Put the field below the messages, in the same Buffer, under a line "Message". The messages and that line are read-only as text, no longer the Buffer as a whole, and the keys of special-mode go, so that letters and q can be typed in the field. In the messages a letter changes nothing. The view opens with point in the field. The tests assert the text of the view, that a letter among the messages, and DEL at the start of the field, change neither, that C-a stops at the field's start, and that a message copied from the view and yanked into the field can be edited there. (**UI-67: The view of one Conversation**, its words and first example.)

4. Put what is new in above the field, and leave the draft, point in it, and a selection in it as they were. Point anywhere in the field counts as at the view's end, and stays at its place in the draft. The tests of following hold with the field; new ones assert a draft of two lines with point in its middle while an answer comes, and while the reply that there is no answer is replaced by a message. (**ADR-19: Show a Conversation as ordinary Emacs text, apart from the core**, Consequences; **UI-67: The view of one Conversation**, "The view follows the newest text".)

5. Keep undo to the draft: what the view puts in is not recorded, and the positions recorded for the draft move by as much as the field did. They are changed in place, as `erc-update-undo-list` does, since an undo under way goes wrong with a changed copy. The function is written after ERC's, since loading ERC for it would bring a whole client. The tests assert that C-_ after a message has come, and between two C-_, changes the draft alone. (**ADR-19: Show a Conversation as ordinary Emacs text, apart from the core**, Consequences.)

6. RET puts in a new line, and C-c C-c, wherever point is in the view, sends the field's text, without its properties, with `emacs-as-harness-send-message`. (**UI-67: The view of one Conversation**, the field and its first case; **UC-57: Follow several Conversations at once**, Main success scenario step 3 and Extensions 3a and 3b; **IO-58: What an Extension can do with a Conversation**, send.)
   - `written`: the field is emptied, and its undo begins anew.
   - `running`: the text stays, and the echo area says "This Conversation is still running."
   - `empty`: the text stays, and nothing is said.
   - `unwritten`: the text stays; the view shows the reply of UI-43, which the core gives.

   The tests assert each in the view, with the text of the field, what was sent, and what was said: a message of two lines; running and asking; spaces alone; a transcript that cannot be written, and then can; and a provider the user does not agree to, where the message is in the view and the field is empty. The test of what the views use of the core gets the new function. (**ADR-16: Build the harness's own features as Extensions**, Decision.)

7. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`. Look at the view once in a terminal, in an `emacs -Q` with a HOME of its own: write a draft while an answer comes, send it, write a draft longer than the window, select text in the field while an answer comes, and undo. Write each fact learnt about Emacs that the knowledge base does not hold yet into it, and take from its heading on the field what is then no longer "not tried".
