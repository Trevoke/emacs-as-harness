---
carried-out: false
---

C-c C-c in the view of a Conversation that asks always does the next step: it goes to the question, shows the rest of it, and approves once the question has stood for a second. The question's last line says which of these is next. What guards an approval stays as it is.

It is the first task of the epic. It rests on `docs/knowledge-base/emacs-text-views.org`, headings "Replacing only what differs leaves places with their text", "A key pressed twice is run on what the first left, drawn or not", "What keys that wait keep from being drawn", "What is drawn, and when", "A question is moved to in each window, and in those that show the view later", and "Redisplay runs the timers that are due, in batch too"; and on `docs/knowledge-base/writing-tests.org`, headings "Pressing a key as the user does", "What a test of a question by the keys can be fooled by", and "A rule of time, and keys pressed as the user presses them".

Steps 1 to 6 were tried on a copy of 0c411cf. The tests of the views, and of the user's own edit of an Extension, passed but for 14 whose expected words or lines change with the records; step 7 names what changes.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- `emacs-as-harness-views--put` already replaces only the items that differ, and keeps point, the selection, undo, and the modified mark. The last line becomes an item of its own, and nothing else is needed to change it.
- `post-command-hook` already runs `emacs-as-harness-views--note-waiting`. The last line is brought up to date there, and by `run-at-time` once the second has passed.
- `emacs-as-harness-views--go-to-question` already goes to a question in each window that shows the view.

## Steps

1. Move the citations of the superseded records to their successors, and do nothing else until this is checked. Every cited title, case number, field, and quoted phrase still stands in the successor: this was checked for all 802 lines, in 17 files, all of them comments. (**UI-147: The view of one Conversation**; **UI-148: The question before the running Emacs is changed**; **UI-149: The question before an Extension of one file is loaded**; **IO-111: OpenAI-style raw API interaction messages**; **IO-112: What an Extension can do with a Conversation**; **UC-100: Get the model's answer in a Conversation**.)
   - Run this with `sed -i -f` over the `*.el` at the root and in `test/`, and over `docs/knowledge-base/emacs-http-clients.org`; not over plans, QA.org, `site/`, or `site-src/`:

     ```
     s/\bUI-141\b/UI-147/g
     s/\bUI-116\b/UI-148/g
     s/\bUI-135\b/UI-149/g
     s/\bIO-22\b/IO-111/g
     s/\bIO-92\b/IO-112/g
     s/\bUC-99\b/UC-100/g
     ```

   - Check that no code and no text shown to a model changed: read every form of each of these files with `read`, before and after, and compare them. Comments are not read, so the forms have to be equal. In the trial they were, and no old id was left. This is a check to run once, not a test to keep.
   - Look by eye at the citations that say "its words" or name examples by their number, in `emacs-as-harness-views.el` and over `emacs-as-harness--ask-to-load`: steps 2 and 3 change those words. Correct the examples' numbers there against the new records.

2. The words. (**UI-148**, "Say 'Change this Emacs?' over …" and its examples; **UI-149**, its words, examples, and cases 1 to 4.)
   - 'Change this Emacs?' and 'Load [Extension] into this Emacs?' each stand on a line of their own, over the rest as it was.
   - The question's words end with its value, or with the Extension's text or diff; the last line is no longer among them. Of the text, only the line end that closes its last line is left off: a blank line at its end is still shown.
   - `emacs-as-harness--ask-to-load` no longer takes the last line off, and puts a line end after the question instead.
   - 'Not yet: press C-c C-c again in a moment.' in place of 'Read the question first.' (**UI-148**, case 3.)

3. The last line is an item of its own after the question, with the step it says. (**UI-148**, "The last line of the question says which step is next", and cases 4 to 6.)
   - It is part of the question: it and the line break before it carry the property `emacs-as-harness-views--change`, with the very same object as the question's text. `next-single-property-change` compares with `eq`; with an equal copy, the question would seem to end before its last line, and its end to be in sight too soon.
   - The step's words are 'go to the question', 'show the rest', 'approve in a moment', and 'approve'; for an Extension, 'load in a moment' and 'load'. One function gives them, and changes nothing. Task 4 shows them in the status line too.
   - It asks in this order: is point on the question, in the selected window where that shows the view, else in one that does; have both ends been in sight, by what is noted or by what that window has in sight now; has the second passed, by the same check the approval makes. Take that check out of `emacs-as-harness-views-send` for both.
   - The words only tell. `emacs-as-harness-views-send` never reads the last line: it decides by what it decides by now.

4. Keep the last line true. (**UI-148**, "also while that second has not passed, and changes as the step does; that it changes is no change of the question".)
   - After each command in the view, in `emacs-as-harness-views--note-waiting`, after it has noted whether keys wait; and as a question comes. An error there must not take the function off the hook.
   - By a timer just after the second is over, only while the line says 'in a moment', at most one for each view, and none for a view that is gone or no longer asks. Where the question was not drawn yet, the timer is set again.
   - Changing it touches none of `emacs-as-harness-views--drawn`, `--pressed`, `--start-seen`, and `--end-seen`. Those begin anew where the change asked about is another, as now, and that is told by the change, not by the question's text.
   - Where the words are the same, nothing is put in.

5. C-c C-c with point off the question. (**UI-148**, "With point anywhere else in the view it only goes to the question, as when it is asked, and the field keeps its text" and "Each press that goes to the question or scrolls begins that second anew".)
   - Go to the question with the function that does so as it is asked, but also where the field holds text or text is selected. The selection is dropped, so that it does not grow to the question.
   - Then note this moment as the last key pressed, and `discard-input`, as after a press that scrolls. So a second press that was already waiting answers nothing.
   - Where the field holds a message, also say 'Answer the question first.' (**UI-148**, case 1.) Nothing is sent, and the message stays.
   - A keyboard macro that presses it off the question goes there and no further: on the question it is refused as now. (**UI-148**, case 2.)

6. Add to `docs/knowledge-base/emacs-text-views.org` what step 4 rests on, with its source, "GNU Emacs 31.1, local run on 2026-12-27, =emacs -Q -nw= in a terminal of 80 by 24 given by a pty", and code that shows it: "A line replaced by a timer leaves point, selection, and window". A timer replaced the last line but one with `replace-region-contents`, given a string, with undo off and within `with-silent-modifications`. With point in the text after it, with a selection above it, with point at its end, and with point on the tenth character of it, each time the window's start, the undo list, and the modified mark stayed, and no command had run. The selection stayed active. Point at the line's end stayed at the line's end, though the line got shorter; on the tenth character it stayed there. Run it again before writing it down. (**ADR-15**, Decision.)

7. Bring the tests to the new words. (**UI-148**; **UI-149**.)
   - Change the helpers, and few tests: `views-test--change-lines`, `views-test--to-question` with `last` and `end` one line further, `views-test--to-load-question` with `last`, `views-test--question-lines`, and `views-test--approving`, which knows the notice by its first word. The last line now depends on the time and on point, so a helper takes the step expected rather than hiding it.
   - The batch window has few lines, and a question about an Extension is one line longer. `views-ask-with-what-a-new-version-changes` so needs one more press, the first only scrolling; that is right by the record.
   - These guard an approval. They keep their times, their presses, and what they assert; only words and the place of a line change in them:
     - `views-ask-under-the-request-and-approve-on-the-question`, `views-let-no-keyboard-macro-answer-a-question`;
     - `views-scroll-to-the-start-of-a-question-before-approving-it`, `views-scroll-on-until-the-end-of-a-question-has-been-in-sight`;
     - `views-approve-once-the-question-has-stood-a-second`, `views-count-the-second-from-the-last-other-key`, `views-count-the-second-anew-where-the-question-changes`, `views-count-the-second-from-when-the-question-is-drawn`, `views-count-the-second-anew-after-a-press-that-only-scrolled`;
     - `views-take-no-question-never-drawn-for-seen`, `views-take-no-line-partly-in-sight-for-seen`, `views-take-nothing-that-keys-kept-from-being-drawn-for-seen`, `views-have-the-end-of-each-question-seen-for-itself`, `views-have-the-start-of-each-question-seen-for-itself`, `views-approve-a-question-whose-end-was-in-sight-before`;
     - `views-approve-by-any-key-bound-to-send`, `views-approve-by-no-other-way-to-send`, `views-approve-where-the-clock-was-set-back`, `views-note-the-key-where-what-is-in-sight-cannot-be-told`;
     - `views-keep-point-on-a-question-as-they-scroll-on`, `views-drop-the-keys-that-wait-after-a-press-that-only-scrolled`, `views-leave-the-next-question-to-be-answered-by-itself`, `views-take-no-copy-of-a-question-for-the-question`, `views-ask-again-where-the-value-changed-meanwhile`, `views-stay-where-text-is-selected-as-a-question-is-asked`, and the tests of how a question is drawn.
   - Two assert what the record changed. In `views-answer-the-question-first-and-refuse-from-the-field` and `views-approve-with-no-key-pressed-as-the-question-comes`, C-c C-c from an empty field says nothing, and goes to the question. That it approves nothing stays asserted.
   - If another of them fails for more than its words, stop and report it: do not change what it asserts.

8. Write these tests, and no more. Each is seen failing first, the first two also with the guard they are for taken out: the moment not noted in step 5, and the second begun anew in step 4.
   - A table of where point is: in a field with a message, in an empty field, on a message above, and there with text selected. The question has stood for long. The first C-c C-c changes nothing, puts point at the question's start, and keeps the field's text; the notice of case 1 comes only with the message. Presses 0.3 and 0.6 seconds after it change nothing and say 'Not yet…'. One a second after it approves. (**UI-148**, "C-c C-c approves only with point on the question", "Each press that goes to the question or scrolls begins that second anew", and cases 1 and 3.)
   - The last line changes to 'approve' with point on it. Point stays on the question, the undo list and the modified mark stay, and the second is counted from where it was: with the last other key at 100.4, a press at 101.3 changes nothing, and one at 101.45 approves. (**UI-148**, "that it changes is no change of the question".)
   - A line that says 'approve' does not approve: with those words put there and the second not over, C-c C-c changes nothing. Add it to the test before. (**UI-148**, "once the question has stood as it is for one second".)
   - A table of the last line's words: point in the field; on a question whose end was not in sight; before the second is over; after it; and the last two for an Extension. The change to 'approve' is made by the timer, with the real clock and no key, waited for with a limit; this is the one test that takes a second. (**UI-148**, cases 4 to 6; **UI-149**, its last line.)
   - Keys that wait as a press goes to the question are dropped: a row in `views-drop-the-keys-that-wait-after-a-press-that-only-scrolled`. (**UI-148**, "Each press that goes to the question or scrolls begins that second anew".)

9. Try it once in a terminal, with an Emacs and a HOME of its own under the scratchpad and a question put in by the test's own means, no model: C-c C-c pressed twice and three times fast from the field, and then once more after a second. Say in the report what was seen.

10. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- 'Answer the question first.' is said where the field holds a message, as only then a message is sent. From an empty field, C-c C-c only goes to the question.
- A selection is dropped as C-c C-c goes to the question.
- M-x of the command, off the question, goes there too; on it, it approves nothing, and says 'Not yet…' as before.
- Where several windows show the view, the last line goes by point in the selected one, and C-c C-c takes all of them to the question, as when it is asked.
- A press that comes too early on the question does not begin the second anew, as now: the record names only a press that goes there or scrolls.

## Known, and left

- C-c C-c held down, or pressed over and over, from anywhere in the view goes to the question and approves a second later, if all of the question is in sight. Until now, that needed point on the question first. The question to the record keeper about it does not hold up this task.
- After a key pressed in another window, the last line may say 'approve' for up to a second too early. The approval goes by the key, and says 'Not yet…'.
