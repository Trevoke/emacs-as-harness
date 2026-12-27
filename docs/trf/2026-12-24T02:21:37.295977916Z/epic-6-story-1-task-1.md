---
carried-out: bc8eb95, d1c6f4a, bf80267, 8948148
---

Each press of C-c C-c in the view of a Conversation that asks does one step: it goes to the question, shows the next part of it, or approves. The question's last line says which. There is no wait, and a question that comes leaves point where it is. This plan was rewritten for TRF-93 (`docs/proposals/TRF-93.txt`), accepted on 2026-12-27.

It is the first task of the epic. Its first step, the citations of the records TRF-92 superseded, is carried out in 69660c5. The work on the plan before, with the wait in it, is the patch `steps-2-to-8.patch`, kept outside the repository; `git apply -p2` puts it on fd8f809. Step 1 says what of it stays.

It rests on `docs/knowledge-base/emacs-text-views.org`, headings "Replacing only what differs leaves places with their text", "What keys that wait keep from being drawn", "What is drawn, and when", "Text put in above point can put a question under it", and "A command tells whether a key ran it by what the key is bound to"; and on `docs/knowledge-base/writing-tests.org`, headings "Pressing a key as the user does" and "What a test of a question by the keys can be fooled by".

Steps 1 to 5 were tried on a copy of fd8f809 with the patch, and by keys in a terminal with one window; several windows, and one that shows the view later, were not tried. `emacs-as-harness-views.el` came out about 20 lines shorter than it is at fd8f809, comments not counted, with the new last line in it.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- `redisplay` draws at once, and `input-pending-p` tells whether a key was pressed before that. Together they say what was drawn and which keys came after, with no clock and no `discard-input`.
- `emacs-as-harness-views--put` replaces only the items that differ, and keeps point, the selection, undo, and the modified mark.

## Before step 4

TRF-94 settled the one question this plan had: the end of a question counts as in sight only once its start has been. Step 4 has the condition, and step 6 the test it decides.

## Steps

1. Take over from the patch, and leave the rest of it. (**UI-152: The question before the running Emacs is changed**, its words; **UI-149: The question before an Extension of one file is loaded**, its words.)
   - Stays: the two questions' words on lines of their own; `emacs-as-harness--ask-to-load`; the last line as an item `:next` of its own, with the same change object as the question's text; and in the tests, the new words and lines, and the helpers `views-test--change-lines`, `views-test--step-line`, and `views-test--question-lines`.
   - Goes, with what was there before the patch: `emacs-as-harness-views--clock`, `--pressed`, `--drawn`, `--stood-p`, `--timer`, `--stop-timer` and its hook, 'in a moment', 'Not yet…', and each `discard-input` in `emacs-as-harness-views-send`.
   - Goes: `emacs-as-harness-views--go-to-question`, and all that moved windows to a question as it came.
   - Goes: the knowledge-base heading "A line replaced by a timer leaves point, selection, and window". Nothing changes that line by a timer now, and no later task needs it.
   - Move the citations of UI-148 to UI-152 by script, `s/\bUI-148\b/UI-152/g` over the `*.el` at the root and in `test/`; at fd8f809 they are in 5 files. The title is the same, but many quoted phrases are gone. Look at each by eye, and quote the new record. Nothing cites case 3 or 6, or a second, any more.

2. The step, in one function that changes nothing. (**UI-152**, "Each press of C-c C-c does one step, which the last line of the question and the status line name", and cases 4 and 5; **UI-149**, its last line.)
   - Given the change asked about, it gives 'go to the question' where point is not on the question; 'show the rest' where its start or its end is not noted as seen; else 'approve', or 'load' for an Extension.
   - Point is that of the selected window where it shows the view, else of a window that does, else of the Buffer.
   - It goes by what is noted, and does not look at the window. So the last line, the status line of task 4, and the press itself cannot say different things.

3. After each command, draw, note, and say. One function on `post-command-hook`, in place of `emacs-as-harness-views--note-waiting`; the function on `pre-command-hook` goes. (**UI-152**, "A key pressed before the last step was drawn is no further press" and "That the last line changes is no change of the question".)
   - If keys already wait, set `emacs-as-harness-views--waiting`, and do nothing more: nothing is noted as seen, and the last line stays. This has to be asked first, since `redisplay` draws also where keys wait.
   - Else, in a view that asks: `redisplay`; note with `emacs-as-harness-views--see` which ends are in sight; put in the last line where its words differ; `redisplay` again; and set `--waiting` by whether a key came meanwhile.
   - `--waiting` is set while this goes on, so that an error leaves it set. No error may take the function off the hook.
   - `emacs-as-harness-views--see` loses its condition on `--drawn`: it is called only right after a drawing.

4. `emacs-as-harness-views-send`, in this order. (**UI-152**, the three steps; case 1; case 2; "M-x does not".)
   - On the question, by a keyboard macro: refused, as now.
   - Nothing is asked: send the field, as now.
   - On the question, while `--waiting` is set: do nothing.
   - Off the question, or on it with its start not seen: drop the selection, put point on the question's first line, and that line at the window's top. Only the selected window moves. Off the question, where the field holds a message, say 'Answer the question first.'
   - The end not seen: scroll on by a window, with point kept on the question, as now.
   - Both seen, and the key pressed is bound to the command: approve. Where what is there changed meanwhile, the question is shown anew by step 5. M-x does nothing here.
   - `--see` notes the end only once the start is noted. Within one drawing the start is noted first, so that a question wholly in sight has both. (**UI-152**, "The end counts as in sight only once the start has been".)

5. Each question starts from the beginning. (**UI-152**, "As it is asked, point stays where it is, and is not on the question" and "nothing of it has been in sight, and point that was on the one before is just above it".)
   - In `emacs-as-harness-views--update`, where the change asked about is another than the one held: forget that the start and the end were seen, and first take the question held out of the view with `--put`, then put in what is to be shown. As the old text goes, every point in it, also one kept for a window that shows the view later, is left at the end of the line above, and the new text comes after it. With one replacement, places would stay in the lines both questions share.
   - `emacs-as-harness-views--keeping-off-questions` stays, for point under which a question is put.
   - `emacs-as-harness-views--bringing-question` keeps one half of what it did: once a question is gone, the windows that were on it go to the field's end. Give it a name that says so, and drop ARRIVING. (**UI-152**, "Once the user has answered, point is at the end of the field".)
   - A window with point in the field goes on following the newest text, as for any text. (**UI-147: The view of one Conversation**, "The view follows the newest text while point is at its end".)

6. The tests. The rest of the tests of the views changes in words and lines only, as in the patch. If one fails for more than what is said here, stop and report it. (**UI-152**; **UI-149**.)
   - Helpers: `views-test--at`, `views-test--clock`, `views-test--approving`, and the bindings of the clock go, also in `test/emacs-as-harness-review-test.el`. A key pressed runs the function of step 3 after it, with `views-test--sight` in place of `pos-visible-in-window-p`. `views-test--to-question` and `views-test--to-load-question` put point there as a command would, so they run it too. A test that only needs an approval goes to the question with one of these first.
   - Removed, as they are only of the wait:
     - `views-approve-once-the-question-has-stood-a-second`
     - `views-count-the-second-from-the-last-other-key`
     - `views-count-the-second-anew-where-the-question-changes`
     - `views-count-the-second-from-when-the-question-is-drawn`
     - `views-count-the-second-anew-after-a-press-that-only-scrolled`
     - `views-approve-where-the-clock-was-set-back`
     - `views-note-the-key-where-what-is-in-sight-cannot-be-told`
     - of the patch, `views-take-the-change-of-the-last-line-for-no-change-of-the-question`
   - Removed, as the record says the opposite now: `views-move-each-window-to-the-question-as-it-is-asked`, `views-move-the-other-windows-to-the-question-as-the-user-types`, `views-move-to-the-question-in-a-view-in-no-window`, and `views-move-to-the-question-as-a-view-is-opened-over-one`. The first test of step 7 takes their place.
   - What they assert stays; only words, or how the test goes to the question or stands in for drawing, change:
     - `views-let-no-keyboard-macro-answer-a-question`, `views-take-no-copy-of-a-question-for-the-question`
     - `views-scroll-to-the-start-of-a-question-before-approving-it`, `views-scroll-on-until-the-end-of-a-question-has-been-in-sight`, `views-keep-point-on-a-question-as-they-scroll-on`
     - `views-take-no-question-never-drawn-for-seen`, `views-take-no-line-partly-in-sight-for-seen`, `views-take-nothing-that-keys-kept-from-being-drawn-for-seen`
     - `views-have-the-end-of-each-question-seen-for-itself`, `views-have-the-start-of-each-question-seen-for-itself`
     - `views-stay-where-text-is-selected-as-a-question-is-asked`, `views-stay-where-the-field-holds-text-as-a-question-is-asked`
     - the tests of how a question is drawn
   - What they assert changes with the record:
     - `views-ask-under-the-request-and-approve-on-the-question` and `views-show-the-question-in-a-view-opened-anew`: the last line is 'C-c C-c go to the question, C-c C-k refuse'.
     - `views-answer-the-question-first-and-refuse-from-the-field` and `views-approve-with-no-key-pressed-as-the-question-comes`: from an empty field nothing is said, and point goes to the question. Nothing is approved, as before.
     - `views-approve-by-any-key-bound-to-send`: the first press on a question seen whole approves.
     - `views-approve-by-no-other-way-to-send`: still approves nothing, and nothing is said.
     - `views-drop-the-keys-that-wait-after-a-press-that-only-scrolled`: with a key waiting, the next press neither scrolls nor loads. The keys are no longer taken away.
     - `views-leave-the-next-question-to-be-answered-by-itself`: point is at the field's end, not on the next question. The second change still waits.
     - `views-ask-again-where-the-value-changed-meanwhile` and its two like it, for a key and for an Extension: point is just above the question shown anew, one press goes to it, and the next approves.
     - `views-approve-a-question-whose-end-was-in-sight-before`: an end in sight before the start does not count, so more presses are needed, each showing the next part, and its name changes.

7. Write these tests, and no more, each seen failing first. (**UI-152**.)
   - As a question is asked, everything stays: a table of point above, point in an empty field, in a field with text, and text selected; the view in the selected window, in another too, and in none. Point, selection, and the field's text are as before; so is the start of a window whose point is not in the field; and no point is on the question. ("As it is asked, point stays where it is, and is not on the question".)
   - `views-go-to-the-question-before-approving-it-from-anywhere` of the patch, without its times: from each of its four places the first press goes to the first line and changes nothing, the field keeps its text, and only the message brings the notice. The second approves. (The three steps, and case 1.)
   - Keys typed ahead: with a key waiting, presses after the first do nothing, on a question wholly in sight and on a long one. Once none waits, one press does one step. Seen failing with the condition on `--waiting` taken out of step 4. ("A key pressed before the last step was drawn is no further press".)
   - A question shown anew, with point on its first line, on its last, and in the field, in the selected window, in another, and in one that shows the view later. No point is on the new question, and nothing of it counts as seen. Seen failing with one replacement in step 5. ("A question shown anew …".)
   - `views-say-the-next-step-on-the-last-line` of the patch, without its times: the four wordings, 'load' among them. Point on the last line stays on the question as it changes, and undo and the modified mark stay. (Cases 4 and 5; "That the last line changes is no change of the question".)

8. Add to `docs/knowledge-base/emacs-text-views.org` what step 3 rests on: "redisplay draws also where a key waits". Source: GNU Emacs 31.1, local run on 2026-12-27, =emacs -Q -nw= in a terminal of 80 by 24 given by a pty. A command kept Emacs busy for a second while a key was pressed. Then `(input-pending-p)` was t, `(redisplay)` returned t and ran `pre-redisplay-functions`, and `(input-pending-p)` was still t. So a key pressed before a drawing is told of right after it. Run it again, and give the code. (**ADR-15**, Decision.)

9. Try it in a terminal, with an Emacs and a HOME of its own under the scratchpad, and a question put in by the check itself, with no model. Say in the report what was seen, with the last line at each step. (**UI-152**, all.)
   - A short question, from a field with a draft: one press goes, the next approves, and the draft is there.
   - A long Extension: single presses to its end, and the step each time.
   - C-c C-c sent four and six times in one write, from the field: only the first does a step. After a pause, one more press does one.
   - What is there changes before the approval: the question comes anew, and point is above it.
   - Two windows on the view, one scrolled up: only the selected one moves.
   - M-x of the command on a question seen whole: nothing changes.

10. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- M-x of the command does the steps that go and scroll, and never approves; it says nothing where it would.
- C-c C-c moves only the selected window, and drops a selection.
- Where several windows show the view, the last line goes by point in the selected one.
- C-c C-c on the question while a key waits does nothing, and says nothing.
- A view opened over a question has point in the field.

## Known, and left

- Presses follow each other as fast as Emacs draws: C-c C-c held down goes through the steps to the approval. TRF-93 has no wait, so this is as recorded.
- Where a window grows without a command, what comes into sight counts only after the next one.
- After the start was seen, a keyboard macro that only scrolls to the end makes the end count, as the user's own jump there does. So does changing to another window of the view that has the end in sight.
- Text hidden by a `display` property or covered by an overlay's string is not told from text that is there to read. A mode that hides or narrows the question anew after every command keeps the step at 'show the rest'.
- Where one question is put in the place of another in one step, and the first one's line is very long, point on the second request's line can go to a line above. It does not come onto a question. The answer and the next question come one after the other, so no Conversation was seen to do this.
