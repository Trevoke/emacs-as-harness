---
carried-out: efa5eb9
---

The model's thinking is kept in the transcript, and shown folded in the view, still with whole responses. It comes after epic-7-story-2-task-1.md, and rests on `docs/knowledge-base/emacs-text-views.org`, headings "Folded lines in a view", "Replacing only what differs leaves places with their text" and "What a window can have in sight without all of it being there to read", and on `docs/knowledge-base/writing-tests.org`, headings "Seeing a test fail", "What is drawn, and which key ran a command" and "Fewer tests, by less code".

All of it was tried on a copy of 4501aa9: some 30 lines written in the core, one in the fork, and 54 in the views, before any citation. The 178 tests of the view passed there unchanged, and so did those of Conversations with a server, of transcripts, and of forks; of those of requests one failed, which step 12 names. The tests of commands, of Worktrees other than forks, and of the list were not run.

What the view looks like, in a terminal, with the lines opened by TAB:

    ▾ Thinking, 2 Tools used
    ▾ Thinking
    one
    two
    read_file a
    ▸ Thinking
    read_file b
    ▸ Thinking
    Assistant
    ok, done

Thinking of 0.9 MB, twice in one Conversation: 0.06 s to put it into the view, 0.02 s as the answer came, 0.002 s to open it. In one line of 0.9 MB, drawing took 0.13 s at most. A transcript with 5.5 MB of thinking in one message was read in 0.13 s.

## What was looked at first

(**ADR-15: Use what Emacs and its packages have before writing our own**, Decision.)

- The folds the view has: a line with a sign, an overlay that hides, and `isearch-open-invisible`. Thinking uses the same, with a line of its own over each text.
- `outline-minor-mode` and `hideshow` find what folds by a pattern in the text. Not taken: a model can write any pattern.

## Steps

### In the core

1. `emacs-as-harness--response-content` gives the message's thinking as well: `reasoning_content` where it is a string that is not empty, else `reasoning` where that is one, else none. Any other type counts as none, and the answer is read all the same. (**IO-114: OpenAI-style raw API interaction messages**, Each field: reasoning_content.)

2. The agent loop puts it into the message it adds, as a field `thinking`, both where the message requests Tools and where it is the answer, whose Snapshot is saved first. A message without thinking has no such field. (**IO-114**; **IO-115: Canonical transcript message encoding**, Each field: thinking.) The text stays as it came, also with the key in it. (**BR-88: A provider's key goes to that provider alone**, Example 5.)

3. `emacs-as-harness--sent-message` leaves it out, as it does the Snapshot. It is the one place through which messages go to a provider, so a resume and a fork need nothing more. (**IO-114**, "It is kept and shown, and never sent".)

4. The writer puts `:thinking:` after `:role:` and before `:content:`, escaped as content is. Give the functions that write a message the thinking as a last, optional argument: many tests call them. (**IO-115**, Format.)

5. The reader takes it in that place alone, unescaped as content is. Out of its form, twice, after the content, or in a message of the system's or the user's, the transcript is at fault in that line. (**IO-115**, Format and Each field: thinking; **UI-79: The reply where a transcript cannot be read**, case 1; **UC-95: Resume a conversation**, Extension 2a.) A transcript without the field is read as now.

6. `emacs-as-harness-fork--write` hands it on with the other fields. (**IO-115**, "a fork's transcript takes the thinking over with the messages".)

7. `emacs-as-harness--shown-messages` gives `(:thinking TEXT)` before the message and its Tool requests, also where the message has no text and is not shown itself. `emacs-as-harness-conversation` copies it, as it does a line not done, and its docstring names it. (**IO-117: What an Extension can do with a Conversation**, Each field: thinking and shown.)
   - The clause for a role and a content would take it for a message: put the new one before it, here and in the view.

### In the view

8. Each thinking has a line of its own over it, '▸ Thinking', closed at first, and '▾ Thinking' where it is opened. It is put in with the text, and does not wait for the answer. (**UI-153: The view of one Conversation**, "folded into one line above the text or the Tool requests it led to", and case 10.)
   - The line is an item like the one that stands for Tool lines, and has the same text property, by which TAB knows it. The text has none: a "▾ Thinking" the model writes is text. (**BR-87: A model's message counts only once it is whole**, Example 4.)
   - Which are open is kept by their order, apart from the lines that stand for Tools: those come only with the answer, and would shift the count.
   - Let the item have its words, "Thinking" or "2 Tools used", in place of a number, so that one clause writes all of them.

9. Once the answer is there, and two or more Tool lines between two messages could fold, the thinking between the same messages folds with them: '▸ Thinking, [number] Tools used', and '▸ [number] Tools used' where there is none. The number is that of the Tool lines. (**UI-153**, "with the thinking between the same messages", and case 8.)
   - Between the same messages stands also the thinking that led to the answer.
   - The line stands before the first that folds, be it thinking or a Tool line.
   - Where only one Tool line could fold, nothing changes: each thinking keeps its own line.
   - Opened, it shows the Tool lines, and each thinking as it was, under its own line.
   - It is opened as it comes where point or selected text is in what would fold, the lines and texts of thinking included, or where the user has opened one of these. (**UI-153**, "or is thinking the user opened, as the answer comes, with those that would fold with it, until TAB closes them".)

10. Hiding: a closed thinking has an overlay over its text, and the closed line for Tools one over all it stands for, so that one can lie within the other. Each knows which line it belongs to, and the search opens that line. (**UI-153**, "a search finds what is folded, and opens it where the search ends there".)
    - On the copy, a search that ended in thinking within closed Tool lines stayed hidden as long as an overlay opened the last line above it, whatever that line stood for.
    - What no line has changed keeps its overlay, as now: a search passes over one made anew.

11. The line and the text are shadow, as the Tool lines are, and are no block with a name. (**SG-2: Colours of the view of a Conversation**, the model's thinking.) The docstring of `emacs-as-harness-views-open-or-close` names thinking.

### Tests

12. One that changes: `raw-api-request-reads-response-split-at-any-byte` gets one more nil.

13. Write these, and no more, each seen failing first:
    - A table of messages from a provider, and what is shown, written, and sent with the next request: `reasoning_content`; `reasoning` alone; both; null, empty, a number, an object; with text null and with text "" beside Tool requests; thinking with a quote, a backslash, line breaks, "* Tool calls", ":END:", "é", and the made-up key. The body of no request has a word of it. (**IO-114**; **IO-115**; **BR-88**, Example 5.)
    - The same Conversation resumed, and forked: the thinking is shown again, is in the fork's transcript, and is not in the body of the next request of either. (**IO-115**; **IO-114**.)
    - Rows in the table of `raw-api-start-reads-no-transcript-out-of-its-form`: thinking not escaped, with a line break in it, twice, after the content, of a user. `start-test--whole` stays without it, as a transcript from before. (**IO-115**, Format; **UI-79**, case 1.)
    - Rows in the table of `views-fold-the-lines-between-messages-once-the-answer-is-there`: thinking and an answer; thinking and one Tool line; two of each; with a change and a failed line between; a message between two groups. (**UI-153**, cases 8 and 10.)
    - TAB, by its key: opens and closes thinking alone, while the Conversation is running, and within the line for Tools, which keeps it open when closed and opened again. A second answer leaves the first one's lines as they are. (**UI-153**, case 10.)
    - Rows in `views-leave-open-the-lines-that-have-point-or-selected-text`: point and selected text on the line of thinking and in its text, and thinking the user opened, with point in the field. (**UI-153**, the third kind of line that does not fold.)
    - Rows in `views-open-what-a-search-ends-in`: a word in thinking alone, in thinking within closed Tool lines, and in a Tool line beside thinking; each left with C-g too, after which all is as before. (**UI-153**, on the search.)
    - A question under a change, with thinking above that has the words of the question and of its last line, and "▾ Thinking": opened, and point on each of its lines, C-c C-c approves nothing and moves to the question; TAB there opens and closes nothing; opened and closed, the thinking makes no part of the question count as seen. (**BR-87**, Example 4; **UI-152: The question before the running Emacs is changed**, "Point is on the question, and both have been in sight".)
    - A draft in the field, thinking opened and closed above it, and undo: undo takes back the draft alone. (**ADR-19: Show a Conversation as ordinary Emacs text, apart from the core**, Consequences.)
    - The faces of the line and of the text, in the table of `views-show-each-message-and-the-question-as-a-block`. (**SG-2**.)
    - No test for the time that long thinking takes.

14. Look at it in a terminal and in a graphical frame: a model that thinks, asks for Tools, and answers; open, close, search, select, and copy.

15. Add to `docs/knowledge-base/emacs-text-views.org`, under "Folded lines in a view", what a search does where one overlay lies within another, and the times above with the sizes.

16. Cite the records over what reifies them, and run `elk test` and `elk test-4x`.

## Known, and left

- Thinking that is only spaces or line breaks is shown as it is: a line that opens on nothing. **IO-114** has no thinking only where it is left out, null, or empty.
- Text copied across a closed line has what is hidden in it, as with Tool lines now.
- With point on thinking, the command that forks takes the last answer, as with point on a Tool line.
- A Tool that reads a Buffer can read the view, the thinking in it included, as it can read all else there.
- A harness from before this task does not read a transcript with thinking: it is at fault there.
- What a message cut off leaves of its thinking is task 3, and thinking that grows is task 8.
