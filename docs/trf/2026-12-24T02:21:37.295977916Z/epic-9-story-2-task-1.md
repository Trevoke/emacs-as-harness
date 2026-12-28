---
carried-out: f92f0fe, a9b3afd, 711317e
---

The list shows how each Conversation stands by a bar and a word in the colour of its status, sets off the one that asks, and cuts a long line with "…".

It is the first task of epic-9.md, story 2. It comes after epic-9-story-1-task-1.md, which adds to the same file.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** What was found while TRF-100 was drafted is in `docs/knowledge-base/etaf.org`, under "A long line in a one-line Host is laid out whole before it is clipped" and the two headings after it. On a copy at 115f5ff, with GNU Emacs 31.1, in a terminal of tmux and on Xvfb:

- `truncate-string-pixelwise` of Emacs cuts by what the text takes on the screen, faces, Japanese and emoji included, in a terminal as in a graphical frame. So nothing is a little too wide, which is where ETAF drops a text from its row. `truncate-string-to-width` counts columns, which are not what a graphical frame draws.
- `etaf-viewport` gives the width ETAF draws to, and a Component that reads it is drawn again when that changes. No hook of our own is needed: the list was cut anew, with "…", as its window was split and made whole.
- With the list in two windows, of 49 and 30 columns, ETAF went by one of them, here the selected and wider one, and the other showed lines without their end. The smallest of the widths of all its windows, taken as the line is drawn, was right in both.
- The faces: a Host takes a colour, not a face, for its bar and its background, so the colour is read with `face-foreground` and `face-background`, which follow what the user customized. The status word takes the face itself.
- The bar: in a graphical frame (px 4), with (px 6) of padding. In a terminal (px 1), with (ch 1): (px 4) takes four columns there.
- In a terminal without colours (TERM=vt100) the bars and the words stood there as well.
- Twenty Conversations with long first messages, a frame of 100 by 40, ETAF from source: the first opening took 460 ms before and 200 to 220 ms after; opened again once the Buffer was killed, 350 and 120. Each was measured twice.

## Steps

1. The line of a Conversation: a box of one line, with its bar at the left in the colour of its status's face, and its text: two spaces for each step a fork is deep, the status word in that face, and the first line of the message in the default face. The bar of a fork stands under the others. The faces are success, warning, error, and shadow. (**SG-3: Colours of the list of Conversations**, its words and Recommended; **SG-2: Colours of the view of a Conversation**, Recommended: the status; **UI-162: The list of Conversations**, "has a bar at its left".)
   - Only the one that asks has a background, that of `emacs-as-harness-question`, up to the window's edge, and none where that face has none. (**SG-3**, "give a background only to a line whose Conversation asks the user".)

2. The cut. The text is cut with `truncate-string-pixelwise` and "…" to the smallest width of the list's windows, less the bar, its padding, and one column. `etaf-viewport` is read for it, so that ETAF draws the line again as the width changes. (**UI-162**, "a line longer than the window is wide is cut at the window's width, also where that changes, and ends in '…'".)
   - The limit of 500 characters where a Conversation is read stays: it keeps a message of 100,000 from being measured. (**UC-61: Follow several Conversations at once**, interest i1.)

3. The name of a Project is bold, and an empty line stands before each but the first. The empty line has a ref of its own, made of the Project's, so that point on it stays there as the list changes, and it is on no Conversation and no Project. (**UI-162**, "with an empty line before the next name"; **SG-3**, "the name of a Project: bold".)

4. The tests in `test/emacs-as-harness-list-test.el`. On the copy 18 of them failed, for the bar or the empty line in what they expect: their two functions that read the list's lines keep giving the text as it stands there, and the expected lines change to the record's. Those that go to a line by its number count the empty one. `views-use-of-the-core-what-an-extension-can` names what the list takes from elsewhere, and gets the face `emacs-as-harness-question`. Write these, and no more, each seen failing first:
   - The first example of **UI-162**, word for word, with its fork and its empty line, in place of the two tests that have it in parts.
   - The faces, in one table of the four statuses: the word's, the bar's colour, and whether the line has a background.
   - A long line, one of 日本語 among them: it ends in "…" and is narrower than the window; after the window is made narrower, and in two windows of different widths, again. ETAF draws by a timer then, and in batch not at all by itself; the test calls what it would call, or runs in the terminal as those of the view that need one do. `list-cuts-a-long-first-message-at-the-windows-edge` becomes this one.
   - Point on the empty line stays on it as a Conversation starts, C-c C-k there says "There is no Conversation here.", and RET opens nothing.

5. Cite the records over what reifies them: what is left of UI-113 goes to UI-162, and SG-3 stands over the line. Run `elk test` and `elk test-4x`.

6. QA.org, "The list, and several at once": SG-3 joins its `:RECORDS:` line. Under the item on the list being slow, and under "Feedback: The "list conversations" view is spartan", a line each: "State: built, for you to try:", with what to look at: the bars, the one that asks, a long message in a narrow window. The first also says: "Most of what is left is ETAF run from source. Byte-compiled, it was measured to start in 0.34 s in place of 1.2, and to show a list of 20 in 95 ms in place of 217: M-x byte-recompile-directory on its folder does that, and has to be done again after each change of ETAF." The user's own words stay as they are.

7. Add to `docs/knowledge-base/etaf.org`, under "A view is drawn again to the width its window has", in place of "Not tried: two windows of different widths.": the result above, with the two widths; and under a new heading, "Text cut by pixels before ETAF has it": the first two points above.

8. Try it with keys, in a throwaway Emacs, in a terminal and in a graphical frame, with a light and a dark background: a Conversation of each status, a fork, a message in Japanese with emoji; the window split and made whole; the list left with q and shown again. Look at a picture of each (`docs/knowledge-base/emacs-text-views.org`, "A frame can be saved as a picture from within Emacs").

## Known, and left

- After a change of theme the bars keep their colour until the list is drawn again.
- Shown in a second frame that is narrower, the list is cut to that frame in both, and to the wider one again once the narrower is closed.
- One change of width draws the whole list anew: about 210 to 270 ms at 100 rows, in a graphical frame under Xvfb on 2026-12-28.
- Text copied from the list has the bar in it. **SG-3** and **UI-162** say nothing of that, unlike **UI-161: The view of one Conversation** for a view.
