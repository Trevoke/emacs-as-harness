---
carried-out: false
---

The harness reads a transcript in either form, the old one and the new, and one that holds both. It still writes the old one.

It is the first task of epic-8.md, story 2, and comes after the directories and the list (stories 4 and 5 there). **It goes to no copy in use without task 2.** With this task alone the harness could open a transcript in the new form and put a message in the old form after it, and that message would then be read as the end of the text before it. This was tried: nothing is lost from the file, but the message is no longer one.

## What was looked at first

**ADR-15: Use what Emacs and its packages have before writing our own.** Tried at f8ea7f7 on a copy, GNU Emacs 31.1 with Org 9.8.7, in batch.

- org-element and `org-entry-get`: they stay out, for what `docs/knowledge-base/emacs-org-element.org` has already, spaces lost and a long first drawer that is not parsed.
- `org-escape-code-in-string` does what **IO-127: Canonical transcript message encoding**, Each field: text, asks. In 200,000 made-up texts of stars, commas, blanks, tabs, `#+`, CR and form feeds, what it gave came back as it was, and no line of it began with a star. Task 2 uses it. It does not load Org, only `org-src`, in some 50 ms.
- `org-unescape-code-in-string` signals "Stack overflow in regexp matcher" at a line of some 266,700 commas, which the harness could itself have written, and which would then not open. So the commas are taken away by one `replace-regexp-in-string` of our own, which looks for the first comma in place of the last. It agreed with Org's in all 200,000, and read a line of 1,000,000 commas.

What the copy gave:

- Each transcript that 310 tests wrote or resumed was read by the reader of today and by the new one, 1,420 times: no difference.
- 34 hard texts, each as text of a system message, of a user, of an assistant, and as thinking: none at all, blanks, only line breaks, several at the end, the harness's own headings and drawers, `*** Thinking`, commas, keywords, CR, NUL, form feeds, a list of file-local variables, 300,000 commas, a line of 2,000,000 characters. All came back as they were, and the offer to resume had the right first message.
- A transcript cut off at each of its 365 characters: refused at every one but two, right before and right after the line break of `* Branches`, where every message had been read and all of them were.
- 1,000 messages of 1 MB: 32 to 70 ms in the old form, 27 to 48 ms in the new; the machine was busy. The offer took 1 to 2 ms, as today.

## Steps

1. The text of a message. From point to the next line that begins with `*`, without its last line break, and with one comma taken away where **IO-127**, Each field: text, has one put in. No line there is no text, which is not an empty one. A byte that is no character of UTF-8 is at fault, at its line; the old form refuses it already. (**IO-127**, Format and Each field: text.)

2. A message. Where a line begins with `** `, its drawer comes next, then its text, then `*** Thinking` with its drawer and text; where `:PROPERTIES:` begins it, it is an old one, read as now. The two may come in any order. Both give the same fields to the rest of the harness, and the same checks hold for both: the role, thinking and Tool requests of an assistant alone, `cut_off`. (**IO-127**, Format, Each field, and its third example.)
   - What the heading says besides `** ` is not looked at: a tag or a TODO word the user gave it does no harm. (**IO-127**, Each field: name, "the harness goes by role".)
   - The fields of the new drawer are `role`, `VISIBILITY`, `tool_calls`, `snapshot`, and `cut_off`, in this order. `VISIBILITY` is "folded" or left out. `buffers` comes with story 3, task 1, which writes it; until then a drawer with it is refused, not read without it.
   - `:END:` must not be taken for a field, now that a field may have capitals. The offer searches with `case-fold-search`, and there it was: the reader of a message has to turn that off itself. Both went wrong in the trial.

3. What is at fault, and where. A heading with no drawer right under it is at fault itself: this is what a heading of the user's own gives, a blank line put in, or the CLOSED line Org writes. A drawer that is realigned or indented, or has a property more, such as Org's ID, is at fault at that line. A line that begins with `*` and is none of the form's is at fault itself. The file is not written. (**UI-79: The reply where a transcript cannot be read**, its words; **UC-103: Resume a conversation**, Extension 2a and Minimal guarantee; **IO-127**, Example, refused.)

4. Around the messages: `#+STARTUP: showall` after PROJECT and PROVIDER, and one form feed with its line break as the last thing in the file, each of which may be missing. (**IO-126: Canonical Org transcript encoding**, Format, STARTUP, and page-break.)

5. The offer to resume. It no longer searches the whole file for `:role: user`, which a text may hold: it goes to `* Messages` and reads messages one by one, by step 2, up to the first of the user, and no further. Where one before it is out of form, the offer is "unreadable" as now. (**UI-159: The words that ask which Conversation to resume**, "Where the first message cannot be read"; **IO-127**, Each field: text, "Whatever else it holds".)
   - The other places need nothing: PROJECT is looked for in the first 4096 bytes and stands before every text, and the sections are found by a heading no text can hold.

6. Write these tests, and no more, each seen failing first, in `test/raw-api-start-test.el`:
   - One transcript with an old message and then new ones, written out in the test: system, user, an assistant with a Tool request and its thinking, one cut off. What is read, field by field.
   - Texts, in one table: none, empty, only line breaks, several at the end, the form's own headings and drawers, commas, CR and a form feed, a last line of 300,000 commas. Each is read as it was; the test puts the commas in by `org-escape-code-in-string`.
   - `raw-api-start-reads-no-transcript-out-of-its-form` gets a second table for the new form, made of one that has no fault: a heading without a drawer, a blank line after it, a drawer indented, a field more, no role, thinking of a user, `VISIBILITY` of another value, a heading of the user's own in a text, a byte that is no UTF-8, something after the page break. The old table stays as it is.
   - The offer, where the text of AGENTS.md holds a drawer of a user with another text: the user's own first message is offered.

7. Cite the records over what reifies them. IO-121 to IO-127, and IO-102 to IO-126, over the reader, the offer, and what is done with a message once read: in `emacs-as-harness.el` those on Each field role, content, snapshot, thinking, and cut_off from `--sent-message` on, but for the writer's; in the tests, those that read or resume. Where the field is `content`, IO-127 has it for an old message alone, and `text` for the others: cite the one that is meant. The writer keeps IO-121 until task 2. Run `elk test` and `elk test-4x`.

8. Add to `docs/knowledge-base/emacs-org-element.org`, under a new heading "Org's own commas in a text": what the first two points on `org-escape-code-in-string` and its reverse above say, with the two lines that show the overflow.

## Known, and left

- A blank line the user puts before a heading, or after a drawer, becomes part of the text; nothing tells it from one that was there. **IO-127**, Each field: text, "line for line as it is".
- A file saved with CRLF is read, as now, and written with LF at the next message. One saved as Latin-1 is refused at the first line that has such a character; one with a byte order mark, at line 1.
- A message in the old form that an older harness puts after one in the new form is read as text: see task 2.
