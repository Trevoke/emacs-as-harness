---
carried-out: b1a309f, 2f7afb1, 781d8ad
---

The user asks for a table or a chart, and it opens beside the Conversation, drawn by the harness.

It comes first in the epic, and rests on epic-8-story-2-task-3.md and on the way a Buffer says which Conversation it shows, of epic-8-story-3-task-1.md. One task does it all: bars alone would leave out the "line" that **IO-130: Arguments and result of show_artifact** offers the model.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Tried on a copy of today's code with some 350 lines more, GNU Emacs 31.1, in a graphical frame and in a terminal of 80 by 24:

- `special-mode` gives the read-only Buffer and its keys, and `quit-window` closes it and puts back the window that was there.
- `display-buffer` with a list of actions finds the window: one that shows the Buffer; one with an earlier Artifact of the Conversation, our one action; `display-buffer-pop-up-window`; `display-buffer-use-some-window`; `display-buffer-no-window`. The last has to be there with `allow-no-window`: Emacs else ends by making a new frame, which hides everything in a terminal.
- A window whose Buffer is changed for another forgets that it was made for the first. With five Artifacts in one answer, q left the view in both windows. With the window's parameter `quit-restore` carried over, one q put back what was there: the view alone, or the user's own Buffer.
- `chart.el` and `vtable` were tried by the drafter of the records (`display/kb.org` in the scratchpad): the first has no lines, and glaring colours; the second cut a heading. The table is some 25 lines, with `(space :align-to …)` for the gaps, which keeps columns straight in a frame where a wide letter is not two columns wide.
- `char-displayable-p`, `string-width`, `truncate-string-to-width`, `string-pad`, `fill-region-as-paragraph`, `bidi-string-mark-left-to-right`, and our `emacs-as-harness-escape-unseen` do the rest.

What was seen:

| Where the user is | What came |
|---|---|
| the view alone in the frame, point in the field with a message begun | the Artifact in a new window; the selected window, point, and the message as they were, the end of the field in sight |
| the view and another window | the Artifact in that other window; q puts back what it had |
| another window, dedicated | the view's window is split |
| a frame of 60 by 8, too small for two | nothing opens; the line in the view stands, and RET on it opens it in the view's window |
| another Buffer, or the minibuffer | nothing opens |
| an earlier Artifact, reading it | one of another title: nothing opens; one of the same title takes its place |
| five Artifacts in one answer | the fifth is in the window, and each has its line |

| Table | Read | Drawn | Whole, with the transcript | At another width |
|---|---|---|---|---|
| 50 rows, 3 columns | 0.00 s | 0.03 s | 0.14 s | 0.02 s |
| 500 rows, 5 columns | 0.03 s | 0.12 s | 0.34 s | 0.06 s |
| 500 rows, 20 columns, 200 letters a cell, 1.9 MB | 0.13 s | 0.23 s | 1.21 s | 0.01 s |
| 500 rows, 20 columns, 20 letters "é" a cell | 0.09 s | 2.5 s | 3.1 s | 0.06 s |

All but the last were fast only once a cell of plain ASCII was not looked through for characters that cannot be seen (0.64 s before, for the second), and once only what stands above the table was drawn anew at another width (1.75 s before, for the third). The last is beyond what a model writes in an answer.

Of 942 tests, 940 passed with the copy. One of the two others, `emacs-as-harness-session-root-resolution`, failed in a copy without this change as well; the other is the list in step 8.

## Steps

1. The citations first, a commit of their own: UI-161 to UI-164, and IO-117 to IO-132, in every `.el` file, and in the `:RECORDS:` lines of QA.org. Four lines quote "Three kinds of line do not fold": "Four" now. `grep` finds neither of the two after it.

2. The Tool, in `emacs-as-harness-tools.el`, declared before run_command, with the descriptions word for word. (**IO-130**, Format and Each field; **DD-11: Tool effect**, reads; **ADR-28: Draw an Artifact from data, not from a model's code**, Decision.)
   - One function takes the arguments and gives the title, the text, the names, the rows, the chart, and the columns drawn, or signals the first fault, in **IO-130**'s words, with rows counted from 1 without the names. The Tool gives the content from it; the Artifact is drawn from it, now and after a resume. So the two cannot differ. (**BR-49: A request to a Tool is checked whole before the user is asked**, Rule.)
   - A line is split at each "|" that has no "\" before it. An empty cell at either end, where the line begins or ends with "|", goes only while there are more cells than names: so "| a | b |", "a | b", and "a |" with an empty second cell are all read right. For the names, both go.
   - The columns drawn are the first four of those that hold a number and otherwise only numbers and empty cells. Where there is none, the fault names the first column after the first that holds a number somewhere, or else the second column.
   - Where a limit is passed, see the question.

3. What the core tells of an Artifact. (**IO-132: What an Extension can do with a Conversation**, Each field: shown, line, and tool-call-id; **UC-104: Have a Conversation show a table or a chart**, Extension 3b.)
   - From the messages alone: each request for show_artifact whose answer is a result, in order, by its id, the second of an id with "#2". So a resume and a fork have the same.
   - Such a request is `(:artifact ID :line LINE)` among what is shown, the line as any request's. One that failed is a line like any other. `emacs-as-harness-conversation` copies it: its last `pcase` clause but one would take it for a message.
   - One function gives the Artifact of a session_id and an id, or nil, by the function of step 2.

4. The line in the view: the words of case 15, an id as a text property, and RET there by a `:filter`, as TAB has on a fold. It is no line that folds, as `:change` is none; `emacs-as-harness-views--foldable-p` needs no change. (**UI-164: The view of one Conversation**, case 15 and "Four kinds of line do not fold".)

5. A new file, `emacs-as-harness-artifacts.el`, loaded by the views as the review and the fork are, with a mode of its own on `special-mode`. (**ADR-16: Build the harness's own features as Extensions**, Decision; **UI-166: The Artifact of a table or a chart**, its words and Example, in a terminal.)
   - The Buffer sets `emacs-as-harness--shows-session-id`, and not `emacs-as-harness-view-session-id`, which would keep the notice of an answer from a user who looks at a chart. So the model is told it as its Conversation's own. (**BR-93: The model is told the names of the open Buffers with each message**, Rule and Example 7.)
   - One Buffer for a Conversation and a title. The same title, or the line of an earlier one, draws it anew.
   - Its directory is the view's. `default-directory` is "/" while an event is told of, so it is set from the Conversation, as the view does.
   - The line at the top says 'Shown by the model   RET Conversation · q close   [first message]': C-x C-s comes with story 3. A "%" in the first message is doubled, since Emacs reads one there.
   - RET opens the view and goes to the end of its field; q is `quit-window` that kills the Buffer.
   - No undo is kept. The text runs left to right, lines are cut at the edge, and font-lock is off.

6. Drawing it. (**UI-166**, its words; **SG-4: Colours of an Artifact**, Recommended; **BR-92: Nothing in an Artifact is run**, Rule.)
   - Title and names bold; a column of numbers to the right; the line under the names, and the numbers in the chart, in shadow; four faces for the columns, with the colours of **SG-4**. With several columns, their names over the chart, each in its face.
   - Every title, name, and cell goes through `emacs-as-harness-escape-unseen` and `bidi-string-mark-left-to-right`, but where it is plain ASCII. The text keeps its line breaks, and long lines are filled to the window.
   - Bars: an eighth of a column by "▏" to "█", or "#" where the frame cannot show "█". Where a number is below 0, the bars have a common start, and those below go to its left. The label is at most 30 columns, or a third of the window. An empty cell has no bar and no number.
   - Lines: 12 lines high, "•" in each column of the window, the highest and the lowest number at its left, 0 always between them or one of them, the first and the last name under it. An empty cell breaks the line.
   - The width is that of the narrowest window that shows it. A Buffer-local `window-size-change-functions` draws what is above the table anew where it changed; point in each window stays in its row of the table, or in its line above.

7. Opening it. (**UC-104**, Main success scenario step 3 and Extensions 3a and 3b; **UI-166**, "As it is drawn, the harness opens it in another window".)
   - A function on `emacs-as-harness-event-functions`, after that of the views, so that its line is there. At `tool-requested` for show_artifact it keeps the id of the last Artifact; at `tool-returned`, where the last is another, that one was drawn. A request with a fault thus opens none, and a resume or a fork opens none.
   - Where the view is in the selected window, by the actions above, with `inhibit-same-window`. Otherwise nothing opens, but a Buffer of that title is drawn anew.
   - In the window of an earlier one, that one's Buffer is killed where no other window shows it, and `quit-restore` is carried over.
   - `emacs-as-harness-open-artifact`, which RET on the line calls, selects the window; its last action is the selected window. (**IO-132**, Format, open.)

8. Write these tests, and no more, each seen failing first:
   - A table for **IO-130**: its examples word for word; each fault; "\|", outer bars with and without empty cells, lines with nothing but "-" and "|"; numbers with a sign, a point, thousands, and "%", and what is none; five columns of numbers, of which four are drawn.
   - What is shown: a drawn one, one with a fault, two under one id; the same after a resume and in a fork, where nothing opens.
   - The view: the line, that it stays in sight among lines that fold, and RET on it, for the later and the earlier one of a title.
   - The Artifact, word for word: **UI-166**'s Example without "C-x C-s save", in a window as wide as gives its bars; numbers below 0; two columns; lines with an empty cell; a narrower window, with point kept in the table.
   - **BR-92**, its five Examples, with a right-to-left character, a tab, and "%b" in the first message besides.
   - The first table under "What was seen" but its dedicated window, with q after it, in a frame of the test's own size.
   - Drawing 500 rows of 5 columns ends in the test's own time; no time is checked.
   - In `test/provider-end-to-end-test.el`: the real model, asked for a chart of three given numbers, requests one that is drawn.
   - `views-use-of-the-core-what-an-extension-can` gets `emacs-as-harness-open-artifact` among what the views may use, and any test that counts the Tools one more.

9. The knowledge base: `plan-15/showing-data.org` in the scratchpad goes in as `docs/knowledge-base/showing-data.org`. It has what the drafter found, and the window that forgets.

10. QA.org: "all 16 of the harness" for the Tools. Under "Ask for a picture or a panel", before what is there, with `UC-104 UI-166 IO-130 BR-92` in its `:RECORDS:`:
   - "- [ ] ★ In a view, ask "Show me the longest files here as a chart" → the chart opens in another window, with the table under it, and you can go on writing. Is it what you wanted to see? Is it good to look at?"
   - "- [ ] Ask for the same with another number of files → it takes the first one's place, where the model keeps the title. RET on the line of the first shows the first again."
   - "- [ ] In the chart, RET → you are in the field of the Conversation. q in the chart → the window is as it was."
   - "- [ ] Ask for something over time, such as the commits of each week, as a line. Make the window narrower → the chart is as wide as the window."
   - "- [ ] Close the chart, start the copy again, and resume that Conversation → nothing opens until RET on its line."
   - "- [ ] Give it numbers below 0, and a name in another script → the table is straight."

11. Run `elk test`, `elk test-4x`, and once `test/provider-end-to-end-test.el` with the real model. Try the words of QA.org with keys, in a graphical frame and in a terminal, each a throwaway Emacs with a throwaway HOME.

## Known, and left

- A table of 500 rows of 20 columns with 200 characters a cell takes 0.1 s to write in ASCII, and about 0.9 s in accented Latin letters or Japanese; in Hebrew, emoji, or combining marks, whose characters are looked at one by one, about 6 s. Measured in batch, not compiled.
- Until task 2, the chart is made of characters in a graphical frame too.
- The commands that stop, fork, and review do not know an Artifact yet, and it cannot be saved: stories 2 and 3.
- A table wider than the window is cut at its edge, and scrolled sideways by Emacs's own keys.
- With two other windows, Emacs chooses the one used longest ago, which can be one with a question of another Conversation. That question still waits, and its view is there again after q.
- The view and the Artifact each have a header line. Emacs itself ends where a terminal with such a split is made 6 rows high (knowledge base, "Emacs aborts where a split window with a header line meets a terminal of 6 rows").
- A row of nothing but "-" is no row (**IO-130**, Each field: row), also where the model meant "nothing here" in each cell.
- A user who has set `emacs-as-harness-enabled-tools` themselves has to add show_artifact.
- Not run: the real model with this Tool as built; a screen that draws letters in several widths; two frames.

## Question, with a recommendation

1. What the model reads where a limit is passed. **IO-130** has "[argument] is too long: [count], and at most [limit]". For the rows, the columns, and a cell, the argument is the table each time: "table is too long: 80, and at most 50" does not say 80 of what, nor that a line may have 500, nor where the long cell is, though **UC-104**, Extension 2a, has the model told "what is wrong and in which row". Recommended, as a change of the record: "table has 501 rows, and at most 500", "table has 21 columns, and at most 20", "bars take at most 50 rows, and the table has 80", "row 3 of Notes has 240 characters, and at most 200"; title and text stay as they are. Until it is decided, the words of the record as they stand, in one place in the code.
