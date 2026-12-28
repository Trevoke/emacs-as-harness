---
carried-out: 2c1d0c7, 2a17d86, d6333ca, dce5d53
---

The harness writes messages in the new form: a heading, a drawer, the text as it is, the thinking under it.

It comes right after epic-8-story-2-task-1.md, on which it rests, and goes to the copies in use together with it.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** `org-escape-code-in-string` does the commas; see task 1. A copy with this change gave the results on the hard texts there, and:

- An old transcript that got a message has what it had, byte for byte, with the message after it, STARTUP, and the page break.
- Emacs took no file-local variable from a message that ended in a list of them, with every such variable allowed. Without the page break it took it.
- 41 of the 341 tests on transcripts, resuming, forks, and answers fail with it. Those that were looked at fail on the old form's text in the test, or on a count of drawers, since thinking has one of its own now; one failed only while the machine was busy, and passed by itself.
- The harness as it is today, which does not know the new form, met such a transcript. It offers it as "unreadable", or by its text where an old message of the user is in it; chosen, it says "Cannot read ses_….org, line 3." or line 4, and writes nothing. This is **UI-79: The reply where a transcript cannot be read**.
- One case is not caught. Where an Emacs with the older harness has the Conversation open already, and it is gone on with in the newer one, a message the older one adds goes after the new form as a drawer. It stays in the file, but the newer harness reads it as the end of the text above it. **IO-127: Canonical transcript message encoding**, second example, has such a drawer as text, so the reader cannot tell. See the question.

## Steps

1. One message, written at point: the heading by its role, the drawer, the text where there is content, then `*** Thinking` with its drawer and text where there is thinking. Text and thinking go through `emacs-as-harness--unicode` as now, then `org-escape-code-in-string`, then a line break. An empty content is an empty line, and a null one none. (**IO-127**, Format, Each field: name, VISIBILITY, text, and cut_off.)
   - `emacs-as-harness--message-fields` goes, with its only users. `emacs-as-harness--escape-content` stays for Tool calls and Approvals (**IO-23: Canonical transcript Tool call encoding**; **IO-61: Canonical transcript Approval encoding**).
   - `org-escape-code-in-string` is loaded when first needed, by an `autoload`, so that starting the harness does not load it.

2. The three places that write one: a message, a response with the provider's name, and a fork's copy of them all. A fork has every message in the new form, old ones too. (**IO-127**, the paragraph on the writer; **IO-27: Canonical transcript fork encoding**.)

3. What stands around them. A new transcript gets STARTUP and the page break as it is made. An old one gets them in the same write as its next message, and only there: STARTUP goes in where TITLE, PROJECT, and perhaps PROVIDER are followed at once by `* Messages`, and nowhere else. A Tool result or an Approval alone brings neither. (**IO-126: Canonical Org transcript encoding**, Each section: STARTUP and page-break, and the paragraph on the writer.)
   - The end of the section Branches is before the page break, so a fork's drawer goes there. PROVIDER goes in before STARTUP, as it does by itself at line 3.
   - What is in the file is otherwise left as it is, and written in one write by a new file put in its place, as now. (**BR-50: A Conversation goes on only once its transcript is whole**, Rule.)

4. The tests that hold the old form as text are changed to the new, by a few shared functions of the tests that make a message's text, and not by hand in each. Those that check something else, such as what is read or sent, read it back through the reader. In `raw-api-resume-asks-before-another-machine-answers`, the test puts PROVIDER in before `* Messages`, and now has to put it before STARTUP. The old form's table from task 1, `start-test--whole`, stays old. `test/provider-end-to-end-test.el` looks for the old form in four places.

5. Write these tests, and no more, each seen failing first:
   - The two examples of **IO-127** that a writer can write, word for word, with the file around them by **IO-126**; in `test/emacs-as-harness-test.el`, in place of the four on `--append-message` there.
   - An old transcript, with PROVIDER and without, gets a message, then a second: what was there is there byte for byte, STARTUP and the page break once.
   - Texts that go through the writer, a read, and a second write by a fork: the table of task 1, used again, as content and as thinking.
   - A message that ends in a list of file-local variables, opened with `find-file-noselect` and all of them allowed: none is taken.

6. Cite the records over what reifies them: what is left of IO-102 goes to IO-126, and of IO-121 to IO-127. Then `grep` finds neither in a `.el` file. Run `elk test`, `elk test-4x`, and once `test/provider-end-to-end-test.el` with the real model.

7. Try it with keys, in a throwaway Emacs: resume an old transcript, send a message, quit, resume it again, fork it. Then the same file with the older commit: it says it cannot read it, and the file is the same.

## Known, and left

- An older harness that has no page break to expect puts nothing after it: only a fork writes to Branches, as it is made.
- Org is loaded in no part, but `org-src` is, once, at the first message written.
- What the user sees on opening such a file in Org is task 3.
- A heading of the user's own right under the drawer of a user's message, with no text between, is refused at the drawer's line, not at the heading's. **UI-79: The reply where a transcript cannot be read**, the line.
- A text with a form feed at a line's start, and after it a list of Local Variables with `coding`, makes Emacs open the file in the wrong coding; a text with a NUL opens it as raw bytes. The harness reads both back right.
- A diary expression in a text is run only for an agenda over the transcript.
- A message in the old form is left as it is (**IO-137: Canonical transcript message encoding**), and Org can run what is in it.
- `call_` with a name from the user's Library of Babel is run by an export, `org-babel-execute-buffer`, and C-c C-c, in a message's text and in a drawer after the first. No record covers it.

## Question, with a recommendation

1. The try-out copy and the repository use the same transcripts. A Conversation gone on with in the newer one can no longer be opened in the older one: it says so, and changes nothing. Recommended: both are brought to this version together, and every Emacs that runs the older harness is quit before a Conversation is gone on with in the newer. The last matters most, for the case above that nothing catches.
