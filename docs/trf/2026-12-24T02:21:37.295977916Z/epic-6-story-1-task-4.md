---
carried-out: 88012ca, b141583
---

The status line has a face for each status; while the Conversation is running, a sign that moves and the time since the user sent the message; and while it asks in its view, the next step.

It comes after epic-6-story-1-task-3.md, and needs nothing of it. It rests on `docs/knowledge-base/emacs-text-views.org`, headings "A new header line is drawn with nothing else changed", "Redisplay runs the timers that are due, in batch too", and "What is drawn, and when"; and on `docs/knowledge-base/writing-tests.org`, headings "Leaving nothing for the next test" and "A rule of time, and keys pressed as the user presses them".

Steps 1 to 5 were tried on the copy of task 3: about 65 lines without citations. With step 6 in place, no test of the views failed but the two of task 3. In a graphical frame it was tried with keys, and in a terminal with and without UTF-8.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- `char-displayable-p` tells whether Emacs can show the sign, `format-seconds` writes the time, and the faces success, warning, error, and shadow are Emacs's.
- `window-buffer-change-functions`, local to a Buffer, is run as the Buffer comes into a window.
- A progress reporter writes to the echo area, where the user's own messages are, so it is not used.

## Steps

1. Each view keeps its status and the words that say it, set by `emacs-as-harness-views--show-status`. A function of its own makes the header line from these, the time, and the items, and reads nothing of the Conversation: what `emacs-as-harness-conversation` gives is copied whole, and looks up the value a question would change. (**UI-147: The view of one Conversation**, "a status line, which stays at the top of the window"; **SG-1: Colours of the view of a Conversation**, the status.)
   - The status and its sign have the face of the record: success, warning, error, shadow.
   - 'trying [Extension]' stands where 'running' would.

2. While it is running: '[sign] [status] [time]'. (**UI-147**, case 5.)
   - The sign goes by the clock, five to a second, from ⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏, or from -\|/ where `char-displayable-p` says nil for the first. It needs no counter.
   - The time is kept by session_id as the event `started` or `message` comes, also where there is no view. Where it is not known, there is no time.
   - `format-seconds` with "%m:%.2s", and "%h:%.2m:%.2s" from 3600 seconds on. It drops a space at the start of its format, so the space is put before it.

3. While it asks in its view: '● [status]   C-c C-c [next step]'. (**UI-147**, case 7; **UI-152: The question before the running Emacs is changed**, "which the last line of the question and the status line name".)
   - The step is read from the item of the question's last line, which `emacs-as-harness-views--step` gave. It is not worked out a second time, so the two cannot differ.
   - So the header line is made after the items are changed: `emacs-as-harness-views--update` shows the status last, and `emacs-as-harness-views--tell-step` makes the header line after its replacement.
   - Nothing reads the header line, or decides by it. `emacs-as-harness-views-send` stays as it is.
   - Where a question is asked in the minibuffer there is no such item: the status is 'asking' alone, in its face.

4. One timer for all views, every 0.2 seconds, with a function that makes the header line of each view that is in a window, on any frame, and whose Conversation is running. Where there is none, it ends the timer. (**UI-147**, "with a sign that moves".)
   - It does not draw, wait, read a key, or select anything. Emacs draws the new header line by itself once no key waits.
   - It never calls `emacs-as-harness-views--see` or `emacs-as-harness-views--note-drawn`. What counts as seen is noted only as a command ends.
   - An asking Conversation needs no timer: its status line does not change by itself.

5. The timer is started, where there is none and there is something to move, as a status is shown, and as the view comes into a window, by `window-buffer-change-functions` local to its Buffer. (**UI-147**, case 5.)

6. The tests there are.
   - `views-test--lines` gives the first line without sign, time, and step, so that what the tests expect of the status stays as it is.
   - `views-test--call` binds the times and the timer, and cancels the timer it leaves: bound and not cancelled, it would go off in a later test.

7. Write these tests, and no more, each seen failing first, with the clock given by a stand-in for `float-time`.
   - A table of status, time since the message, and whether ⠋ can be shown: 0:00, 0:14, 59:59, 1:00:00, 1:02:03; the same second at two moments has two signs; 'trying [Extension]'; each status with its face; no time where none is known. (**UI-147**, case 5; **SG-1**, the status.)
   - Through each step of a question, 'load' among them, and after it is shown anew: the status line's step is the last line's. 'asking' alone while the minibuffer asks. (**UI-147**, case 7; **UI-152**, cases 4 and 5.)
   - A header line changed by the test to say 'approve' approves nothing: the press goes to the question. (**UI-152**, "it goes to the first line of the question, and does nothing else".)
   - The timer's function, called with a question of another view in a window, and with a key said to wait by `input-pending-p`: nothing counts as seen, whether a key waited stays as noted, no input is read and `redisplay` is not called, and point, selection, and draft stay. (**UI-152**, "A key pressed before the last step was drawn is no further press".)
   - When there is a timer, by `timer-list`: one for two running views; none once the last of them answers, asks, is stopped, is killed, or is in no window; one again as it is shown again. (**UI-147**, case 5.)

8. Add to `docs/knowledge-base/emacs-text-views.org`, under "A header line that changes by a timer". Source: GNU Emacs 31.1, local runs on 2026-12-27, on Xvfb and in a terminal of tmux 3.8. Run each again first, and give the code. (**ADR-15**, Decision.)
   - With C-c pressed and the next key not, a timer that sets the header line ran five times in a second; `this-command-keys-vector` was still [3], and the region was still active. The next key ended the key sequence.
   - A timer runs no `post-command-hook`.
   - 50 changes of the header line with a redisplay each took 0.09 seconds.
   - `char-displayable-p` for ⠹ gives a font in a graphical frame, `unicode` in a terminal with UTF-8, and nil with LANG=C.
   - `(format-seconds " %m:%.2s" 14)` gives "0:14", without the space.
   - A function on the Buffer's own `window-buffer-change-functions` ran as `switch-to-buffer` brought the Buffer back.

9. Look at it once in a graphical frame on Xvfb and in a terminal: running, the view left and shown again, a question gone through with C-c C-c, failed, and C-c held for two seconds before C-c. (**UI-147**, cases 5 and 7.)

10. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- The time goes on through a question, and is that since the user's message, not since the answer to the question.
- Where the views learn of a Conversation only after its message was sent, there is no time until the next message.
- A question in the minibuffer gives 'asking' without ● and without a step.

## Known, and left

- A view on an iconified frame counts as shown, so the timer runs on. Emacs calls no function of the Buffer's as a frame comes back, and the sign would stand still.
- Where the user sets the computer's clock, the time jumps.

## For task 5

The size goes after the step, or after the time, at the end of the same function, and is kept beside the status, so that the timer reads nothing of the Conversation.
