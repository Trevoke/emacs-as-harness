---
carried-out: ef15297
---

Once the answer to a message is there, the lines of the Tool requests between two messages fold into one line, which TAB opens and closes and a search opens. Lines that say that a request was refused or failed stay in sight; the core tells the view which these are.

It comes after epic-6-story-1-task-2.md and its mends, which lay the looks of an item over its text as overlays. It rests on `docs/knowledge-base/emacs-text-views.org`, headings "Replacing only what differs leaves places with their text", "What a window can have in sight without all of it being there to read", "Text put in above point can put a question under it", and "A bar at the left of a block"; and on `docs/knowledge-base/writing-tests.org`, headings "Seeing a test fail", "Cases that were missed", and "Pressing a key as the user does".

Steps 1 to 6 were tried on a copy of the tree as it was during the mends of task 2: about 125 lines in the views without citations, 10 in the core. By eye and by keys it was tried in a graphical frame, and what a search opens in a terminal too. Of the 156 tests of the views all passed but the two that step 7 names.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- An overlay with `invisible` and `isearch-open-invisible` is what Emacs's search opens for as long as it is there, and for good where it ends there. A text property has no such way. `outline-minor-mode` and `hideshow` hide by the same overlays, but find what to hide by a pattern in the text, and a message can hold any text.
- The motion commands pass over invisible text. A key's `menu-item` with a `:filter` gives the key to the next keymap wherever the filter says nil.

## What keeps a question and a fold apart

- A question is asked only while the message has no answer, and only a message with an answer has folds. So no fold is ever around, in, or next to a question. That is by how step 2 finds the groups, not by a check.
- The question and its last line are items of their own, and only an item that is a plain line is ever hidden (step 4).
- `emacs-as-harness-views--see` and `emacs-as-harness-views--uncover` stay as they are: they look at the question's own text, whoever hid it.
- What is folded and what is open is kept in the items, and changed by the user's TAB, by the user's search, and by the coming of the answer alone.

## Steps

1. In the core, a line that says that its request was refused or failed is given as `(:not-done LINE)`. (**IO-112: What an Extension can do with a Conversation**, Each field: not-done; **UI-147: The view of one Conversation**, cases 2, 4, and 9.)
   - In `emacs-as-harness--shown-messages`, where each outcome is worked out, not by reading the finished line: a file or a command can have the same words in its name.
   - A command: where its first line is not 'exit 0', which an error's never is. An edit: where the outcome is ', not changed'. A load the user was not asked about: where it has any outcome.
   - A line that names no refusal or failure, as that of a read_file that failed, stays a string. So does one with no answer yet.
   - A change the user was asked about stays `(:change …)`, whatever became of it.
   - `emacs-as-harness-conversation` copies the new form too, before its clause for a role.

2. One function takes what is shown and gives it with a line for each group that folds, `(:fold NUMBER STATE)`, before the group's first plain line. (**UI-147**, "Once the answer to a message is there" and "Four kinds of line do not fold".)
   - A group is the lines between two messages, of the user or the assistant.
   - The answer is there where the last thing shown before the user's next message, or before the end, is an assistant's message. After a stop or a failure it is a line, so those lines stay.
   - A group of one line has no such line. NUMBER counts the plain lines; `:change` and `:not-done` stay where they are, between the hidden ones too.
   - STATE is `open` or `closed`. It is taken in order from the folds the view has: folds are only ever added after the last. Where the view has fewer, the rest are left out; where the view holds nothing yet, all are closed.
   - `emacs-as-harness-views--shown` uses it, and so does the first of the two replacements in `emacs-as-harness-views--update`, which takes a question away.

3. New folds are put in after the answer, one by one, at the end of `emacs-as-harness-views--update`, while no question is asked. (**UI-147**, "one that has point or selected text in it as the answer comes, with those that would fold with it, until TAB closes them".)
   - One by one, each is pure insertion, and no text is compared: with an answer and several folds in one replacement, `replace-region-contents` could give up comparing and move places.
   - A fold is open where the point of any window on the view, or selected text, is in one of its plain lines, either end of the line included. Where no window shows the view, its Buffer's point counts.

4. At the end of `emacs-as-harness-views--put`, inside its call of `emacs-as-harness-views--following` and after the looks are laid, hide the plain lines of each closed fold. (**UI-147**, "fold into one line" and "a search finds what is folded, and opens it where the search ends there".)
   - One overlay for each run of plain lines, from the start of the first to after the last one's line break, so that a line that stays in between is seen.
   - Keep each overlay that is right already, and only delete or make the others. Emacs's search holds on to those it has opened: where one is made anew by an event during the search, the search no longer opens it.
   - The overlay has the `line-prefix` of the text right after it. Emacs draws a line that begins with hidden text with the hidden text's prefix, and the first line of the assistant's message had no bar.
   - Its `isearch-open-invisible` opens the whole fold, by step 6.

5. The words, in `emacs-as-harness-views--insert`: '▸ [number] Tools used', '▾' where open, and a `:not-done` line as it is. The looks of both are those of a Tool line. (**UI-147**, case 8; **SG-1: Colours of the view of a Conversation**, "and the one that stands for several: shadow".)

6. TAB opens and closes. (**UI-147**, "TAB with point on that line opens and closes it".)
   - The line has a text property of its own. In the views' keymap TAB is a `menu-item` whose `:filter` gives the command where the line of point has it, and nil elsewhere, so that TAB in the field stays what it was.
   - The command changes the item's STATE and calls `emacs-as-harness-views--put` with the items, as `emacs-as-harness-views--tell-step` does. Nothing else keeps the state.

7. The tests there are.
   - `views-open-as-a-conversation-is-resumed` and `views-show-each-message-and-the-question-as-a-block` have a change and one more line between two messages: '▸ 1 Tools used' is among the lines expected (see the question below). Once resumed, the change is a plain line, and there are two.
   - `raw-api-shown-line-of-a-command-says-why-it-did-not-run`, `emacs-as-harness-shown-line-of-an-approved-extension-goes-by-its-error`, and `emacs-as-harness-view-shows-each-edit` get `:not-done` around the lines that say so.
   - In the trial, the core's tests were run by name only, those of lines, edits, loads, and what is read of a Conversation. Run them all. All tests of a question stay as they are: if one fails, stop and report it.

8. Write these tests, and no more, each seen failing first; those of what does not happen by the code broken on purpose.
   - What is shown and what folds, a table by what is shown: no answer yet; stopped, then a next message; an answer after two groups with a message of the assistant between; one line alone; each of the kinds that stay, first, between, and last; a second turn while the first is folded. The lines in sight, by `invisible-p`, and the numbers. (**UI-147**, the paragraph and case 8.)
   - The answer comes with a window's point, a second window's point, or an end of selected text in a line that would fold: at its first character, inside, and at its end; and with each just outside: on a line that stays, and on the message above. Open or closed; point and selection on the same text; and TAB then closes it. (**UI-147**, "one that has point or selected text in it".)
   - `views-leave-folds-and-questions-apart`: with one closed and one open fold in the view, a question comes, is replaced by another, and is answered. A table of places for point and, at once, for a second window's point: on the line that stands for several, at its start and its end; in a hidden line; on the first line after the hidden ones; on an open fold's line; on the last message. Each stays on its own text, none is on the question, the states of the folds are as before, and every character of the question is in sight by `invisible-p`. One press goes to the question, and approves nothing. (**UI-152: The question before the running Emacs is changed**, "point stays where it is, and is not on the question".)
   - `views-count-nothing-hidden-of-a-question-as-seen-with-folds`: folds in the view, and an overlay not of the harness that hides a line of the question. Nothing counts as seen; the press that goes there uncovers the question, and leaves the closed fold closed. (**UI-152**, "its start or its end has not been in sight" and "it shows the next part".)
   - A change's line between two hidden runs, undone with point on it and a second window's point in a hidden line: both places stay, and the same lines are hidden. (**UI-147**, case 3.)
   - TAB by `execute-kbd-macro` on the line opens, and closes, with a second window's point in the hidden text; TAB in the field does what it does in `text-mode`. The draft, its undo, and the modified mark stay. (**UI-147**, "TAB with point on that line".)
   - C-s to a hidden line: RET leaves point there and the fold open; C-g leaves it closed; and RET after an event came during the search opens it too. (**UI-147**, "a search finds what is folded".)
   - Point in the field as the answer comes: `emacs-as-harness-views--show-newest` is called once more after the lines are hidden. That the end is in sight is for step 10. (**UI-147**, "The view follows the newest text".)
   - The core: a table of requests and answers, with which are `:not-done`, a file named 'a, not changed' and the command 'echo : ' that ended with 0 among them, which are not. Changing what was read changes no Conversation. (**IO-112**, not-done.)

9. Add to `docs/knowledge-base/emacs-text-views.org`, under "Folded lines in a view". Source: GNU Emacs 31.1, local runs on 2026-12-27, on Xvfb and in a terminal of tmux 3.8. Run each again first, and give the code. (**ADR-15**, Decision.)
   - A screen line that begins with invisible text is drawn with the `line-prefix` of that text; a `line-prefix` on the overlay that hides it is drawn in its place.
   - C-s finds text under an overlay with `isearch-open-invisible`, and shows it meanwhile. RET there calls that function, C-g hides the text again. Read in `isearch.el`, and still to be tried: an overlay deleted during the search is passed over, so what a new one hides stays hidden.
   - C-n passes over the hidden lines. C-e and C-f on the line above them put point at the start of the hidden text. Where the cursor is drawn then was not looked at.
   - Point put into hidden text by a program stays there.

10. Look at it once in a graphical frame on Xvfb and in a terminal, as in step 9 of task 2: folded, open, a line that stays between hidden ones, the bar of the message after a fold, C-s, and an answer longer than the window with point in the field. (**UI-147**.)

11. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- The lines of a message that was stopped or failed never fold.
- A request whose line names no refusal or failure folds with the others, though it may have failed.
- Which lines stay is decided once, as the answer comes; point put into a hidden line later opens nothing.
- A view opened, or opened anew, has its folds closed.

## With the record keeper

- Where a change or a failure stays in sight and one single line is left beside it, the record as it stands gives '▸ 1 Tools used', one line for one line. Recommended: do not fold a single line, whatever is beside it. It is one condition in step 2, and holds up nothing.

## Known, and left

- Copying over a closed fold copies the hidden lines too, as Emacs does with any hidden text. The line that stands for them is copied as well.
- Each event looks at all that is shown: with 300 turns of three lines, not compiled, an event with nothing new took about 60 ms, and one more turn 160 ms, most of it collecting garbage.
- C-e and C-f from the end of the line go to the hidden text's start; TAB there does not open the fold.
- In a terminal, C-f from the end of a fold's line puts point at the start of the hidden text, where TAB does not open the fold. C-n goes past it.
