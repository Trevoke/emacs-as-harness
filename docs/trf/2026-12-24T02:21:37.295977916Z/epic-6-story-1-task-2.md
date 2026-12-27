---
carried-out: d8b406a, 38b3325
---

In the view of a Conversation, each message, the question, and the field is a block: a bar at its left, a name, and a background, in faces the user can customize. The word over the field is followed by what is to be done there.

It comes after epic-6-story-1-task-1.md, and changes nothing that task guards. It rests on `docs/knowledge-base/emacs-text-views.org`, headings "Replacing only what differs leaves places with their text", "A field below the messages is text after a marker, and undo in it needs care", "What of the display settings reaches a question, and what keeps it out", and "A paragraph command takes the line above the field for part of the draft"; and on `docs/knowledge-base/writing-tests.org`, headings "Text as the user would copy it" and "Fewer tests, by less code".

Steps 1 to 5 were tried on a copy of the code of task 1: about 90 lines without comments, 40 of them the faces. Of the 141 tests of the views, all passed but two, once 'user' and 'assistant' were 'You' and 'Assistant' in their expected lines; step 6 names the two. By eye it was tried in a graphical frame, light, and dark by a theme loaded later, and in terminals of 256, 8, and no colours. The bar stood at every line, also wrapped ones, also with `visual-line-mode`, and also at the question's first line with point at its start.

What was looked at first (**ADR-15: Use what Emacs and its packages have before writing our own**, Decision):
- The text properties `line-prefix`, `wrap-prefix`, and `face`, with `:extend`, give bar and background, and are no text. `defface` chooses by the background and by the number of colours, and Emacs chooses anew as a theme changes the background.
- `filter-buffer-substring-function` is what Emacs's own commands copy through.
- An overlay with an `after-string` shows words that are not in the Buffer. So the text above the field stays "Message", and `emacs-as-harness-views--field`, `paragraph-start`, the draft, and its undo need no change.

## Steps

1. Eight faces, in the group emacs-as-harness, with the names and colours of the record. (**SG-1: Colours of the view of a Conversation**.)
   - The four of names inherit `bold`, and have their colour on light and on dark wherever there are colours.
   - The four of backgrounds have `:extend`, and their colour only from 256 colours on: a terminal with fewer would take the nearest of its few, which can make the text hard to read. There the bar and the name tell the blocks apart.

2. A bar, given for a kind of block: a space in the name's face with `:inverse-video`, then a space in the background's face. (**SG-1**, "a bar at its left and a name in one face, and a background in another".)
   - The first space has the `display` property `(when (display-graphic-p) . (space :width 0.5))`: half a column in a graphical frame, a whole one in a terminal, where half a column is drawn as nothing.
   - It has no letter of its own, so it needs no look at what a font or a terminal can show, and no display table changes it. Without colours it is drawn inverse.

3. Looks by item, in `emacs-as-harness-views--put`, after the properties of the new text are set. (**UI-147: The view of one Conversation**, "Each message, the question the Conversation asks, and the field is a block"; **SG-1**, the blocks and the line of a Tool request.)
   - One function gives the text of an item, with the line break after it, its background as `face`, and its bar as `line-prefix` and `wrap-prefix`. It adds to what is there, and leaves the properties of the change and of read-only text.
   - The first line of a message and of the question also has the face of the name. The question and its last line, two items, are one block; the last line has no name.
   - The line break after an item is put in with the item after it. So the break after the last item that is kept gets that item's looks again. Nothing else above the new text is touched: `views-put-in-only-what-is-new` and `views-take-a-reply-away-once-a-message-follows` guard that, and failed as the trial dressed the whole kept item.
   - Every other line, of a Tool request or of a change, has the face `shadow`, and two spaces as its prefixes, the first as wide as the bar, so that it begins where the messages do.
   - `emacs-as-harness-views--insert` puts in 'You' and 'Assistant' for the roles. The items keep the roles as they are. What names the Buffer reads those.

4. The field, as the view is made. (**UI-147**, "and the field is a block"; **SG-1**, the field.)
   - One overlay from the word "Message" to the Buffer's end, which takes in what is typed at its end, with the field's background and bar. What the user types has no property of its own.
   - The variables `line-prefix` and `wrap-prefix`, local to the Buffer, hold the field's bar too: Emacs draws no overlay's prefix on an empty line at the Buffer's end, and there the field begins.
   - No string is put after the draft to draw its background to the window's edge. It was tried: Emacs then took point for being at the edge.

5. What is to be done there. (**UI-147**, "over the field", and case 7.)
   - A second overlay, on the word "Message" alone, has the face of the name, and as `after-string` '   C-c C-c send · RET new line', or '   answer the question first' while the Conversation is asking, in `shadow` over the field's background.
   - `emacs-as-harness-views--show-status` sets it, since it knows the status. `emacs-as-harness-views--open` calls that once the field is there.
   - It is no text of the Buffer: point cannot go into it, and it cannot be copied, searched, or sent.
   - What is copied in the view has no properties: `substring-no-properties` as `:filter-return` on the Buffer's own `filter-buffer-substring-function`. (**UI-147**, "these are no part of its text, and are not copied with it".)

6. The tests. (**UI-147**; **SG-1**.)
   - 'You' and 'Assistant' in the lines expected of a view. Only there: transcripts, requests, and `:shown` keep the roles.
   - `views-show-the-status-and-what-is-shown` has the two names in an example of its own. `views-use-of-the-core-what-an-extension-can` takes the eight faces for names of the core: leave out what the views themselves define with `defface`.
   - All tests of a question stay as they are, those of what is in sight and of how it is drawn among them. If one of them fails, stop and report it.

7. Write these tests, and no more, each seen failing first.
   - A table over a view with both messages, a Tool line, a change, a question, and a draft: for the first and a later character of each, and for the line break after it, the face and whether there is a bar. The same once an answer has come after the last kept item. (**UI-147**, blocks; **SG-1**.)
   - The field: a character typed at the end of an empty field, and one after a line break, has the field's looks, and the draft has no property of its own; the empty field has a bar. (**UI-147**, "and the field is a block".)
   - The words after "Message", while the Conversation waits, asks, and once the question is answered, with a draft: the draft, point, and undo stay. The words are neither in the Buffer's text nor in the message sent. (**UI-147**, case 7 and "over the field".)
   - `kill-ring-save` over the whole view gives the Buffer's text, with no property. (**UI-147**, "are not copied with it".)

8. Add to `docs/knowledge-base/emacs-text-views.org`, under "A bar at the left of a block", what steps 2 and 4 rest on. Source: GNU Emacs 31.1, local runs on 2026-12-27, in a terminal of tmux 3.8 and on Xvfb. Run each again first, and give the code. (**ADR-15**, Decision.)
   - `(space :width 0.5)` in a `line-prefix` draws nothing in a terminal; `(when (display-graphic-p) . (space :width 0.5))` draws a whole column there, and half a one in a graphical frame.
   - A `line-prefix` of an overlay that ends at the Buffer's end is not drawn on an empty last line; that of the variable is, and in the empty rows down to the window's foot.
   - In a window with a display table of its own, `posn-at-point` gives column 0 for the first character of a line with a prefix, though the prefix is drawn. So look at the screen, not at that function.
   - With a string as wide as the window after the text, by an `after-string` at the Buffer's end, `posn-at-point` gives the string's end for point.

9. Look at it once in a graphical frame on Xvfb and in a terminal, light and dark, with an Emacs and a HOME of its own under the scratchpad and what is shown put in by the check itself: both messages, Tool lines, a question with point on it and off it, and a field that is empty, with one line, and with a wrapped one. Then a question longer than the window, gone through with C-c C-c. Say in the report what was seen, and keep the pictures for the record keeper.

10. Cite the records over the functions and tests that reify them, and run `elk test` and `elk test-4x`.

## Inferences

- The words after "Message" are drawn beside it, and are not in the Buffer's text.
- A terminal of fewer than 256 colours has bars and names, and no backgrounds.
- The bar stands at the right of a paragraph Emacs draws from right to left. While a question is asked, every paragraph is drawn from left to right, as now.
- A status such as 'trying [Extension]' has the words of a Conversation that is not asking.
- The question in the Buffer of `emacs-as-harness-load-extension` stays plain: it is not in a Conversation's view.

## Known, and left

- The background of the draft's last line ends with its text, and the field's bar goes on to the window's foot.
- The blocks stand tight, though the mock-ups have a narrow gap. Tried in a graphical frame of GNU Emacs 31.1: `line-spacing` and `line-height` on the line break that ends a block do make room, but it has the block's background, and the bar runs through it. Without the block's face on that line break, the block's last line loses its background after its text. A gap in the default background came only with an extra empty line, drawn by a `display` property.
- The background of the draft's last line is with the record keeper as a question, and holds up nothing.
- Commands that copy from Buffer to Buffer without the filter, such as `append-to-buffer`, take the looks along.
- `global-visual-wrap-prefix-mode` gives wrapped lines a prefix of its own. It was not tried with the bar.

## For task 3

Folding needs no other shape. Each Tool line is an item of its own, its text and the line break after it are dressed as one, and its prefix is not the block's. So a fold can hide items whole, from the start of one to after its line break, and the line that stands for them can be an item with the looks of step 3.
